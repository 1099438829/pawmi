import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../network/api_client.dart';
import '../services/ai_services.dart';

/// 全局状态（Riverpod StateNotifier，PRD 指定方案）。
/// 后端不可达时自动降级为本地演示逻辑（mockReply + 本地积分），
/// 保证领养→聊天→换装→商店→节日全流程离线可走查；接上 Go 后端后走真实 SSE/账本。
class AppState {
  final String speciesCode;
  final String personaCode;
  final String petName;
  final String ownerNickname;
  final String birthdayMonthDay; // MM-DD
  final int points;
  final List<ChatMessage> messages;
  final Set<int> ownedIds;
  final Map<String, String> outfitEmoji; // slot -> emoji
  final Map<String, String> outfitName; // slot -> 商品名
  final Map<String, String>
      outfitCodes; // slot -> 商品编码（3D 饰品模型 accessories/{code}.glb）
  final String background; // bluehour/peach/sage/night
  final int chatCount;
  final int interactCount;
  final bool greeted;
  final List<MemoryItem> memories;
  final String memberTier; // free/silver/star（订阅档位）

  const AppState({
    this.speciesCode = 'cat',
    this.personaCode = 'cat_clingy',
    this.petName = '团团',
    this.ownerNickname = '小主人',
    this.birthdayMonthDay = '12-25',
    this.points = 1280,
    this.messages = const [],
    this.ownedIds = const {1, 4, 6},
    this.outfitEmoji = const {'headwear': '🎀'},
    this.outfitName = const {'headwear': '粉色蝴蝶结'},
    this.outfitCodes = const {'headwear': 'bow_pink'},
    this.background = 'bluehour',
    this.chatCount = 96,
    this.interactCount = 342,
    this.greeted = false,
    this.memories = seedMemories,
    this.memberTier = 'free',
  });

  SpeciesData get species => speciesByCode(speciesCode);
  PersonaData get persona => personaByCode(personaCode);

  AppState copyWith({
    String? speciesCode,
    String? personaCode,
    String? petName,
    String? ownerNickname,
    String? birthdayMonthDay,
    int? points,
    List<ChatMessage>? messages,
    Set<int>? ownedIds,
    Map<String, String>? outfitEmoji,
    Map<String, String>? outfitName,
    Map<String, String>? outfitCodes,
    String? background,
    int? chatCount,
    int? interactCount,
    bool? greeted,
    List<MemoryItem>? memories,
    String? memberTier,
  }) {
    return AppState(
      speciesCode: speciesCode ?? this.speciesCode,
      personaCode: personaCode ?? this.personaCode,
      petName: petName ?? this.petName,
      ownerNickname: ownerNickname ?? this.ownerNickname,
      birthdayMonthDay: birthdayMonthDay ?? this.birthdayMonthDay,
      points: points ?? this.points,
      messages: messages ?? this.messages,
      ownedIds: ownedIds ?? this.ownedIds,
      outfitEmoji: outfitEmoji ?? this.outfitEmoji,
      outfitName: outfitName ?? this.outfitName,
      outfitCodes: outfitCodes ?? this.outfitCodes,
      background: background ?? this.background,
      chatCount: chatCount ?? this.chatCount,
      interactCount: interactCount ?? this.interactCount,
      greeted: greeted ?? this.greeted,
      memories: memories ?? this.memories,
      memberTier: memberTier ?? this.memberTier,
    );
  }
}

class AppController extends StateNotifier<AppState> {
  AppController(this._api) : super(const AppState());

  final PawmiApi _api;
  late final PhotoService _photoService = HttpPhotoService(_api);
  bool _adopted = false;
  bool _sessionTried = false;
  int _msgSeq = 0;

  /// 登录（演示手机号；正式版接短信/Apple 登录页）。失败则保持离线演示模式。
  Future<void> ensureSession() async {
    if (_sessionTried) return;
    _sessionTried = true;
    try {
      final res = await _api.login('13800000000');
      final user = res['user'] as Map<String, dynamic>?;
      final pts = (user?['points'] as num?)?.toInt();
      if (pts != null) state = state.copyWith(points: pts);
    } catch (_) {
      // 离线演示：保持本地积分与 mock 回复
    }
  }

  void setSpecies(String code) {
    final def = personaList.firstWhere(
      (p) => p.species == code && p.isDefault,
      orElse: () => personaList.first,
    );
    state = state.copyWith(speciesCode: code, personaCode: def.code);
  }

  void setPersona(String code) => state = state.copyWith(personaCode: code);

  void setIdentity({
    required String petName,
    required String owner,
    required String birthdayMd,
  }) {
    state = state.copyWith(
      petName: petName,
      ownerNickname: owner,
      birthdayMonthDay: birthdayMd,
    );
  }

  /// 领养落库（best-effort；离线时标记本地已领养，接口恢复后可重走）
  Future<void> adopt() async {
    if (_adopted) return;
    _adopted = true;
    try {
      await _api.adopt(
        species: state.speciesCode,
        personaCode: state.personaCode,
        petName: state.petName,
        ownerNickname: state.ownerNickname,
        birthday: state.birthdayMonthDay,
        anniversaries: [
          {'name': '和它的相识日', 'month_day': '03-14'},
        ],
      );
    } catch (_) {
      // 离线演示模式：聊天走本地 mock
    }
  }

  void greetIfNeeded() {
    if (state.greeted) return;
    _push(
      ChatMessage(
        id: ++_msgSeq,
        isMe: false,
        text: greetingFor(state.speciesCode, state.personaCode, state.petName),
      ),
    );
    state = state.copyWith(greeted: true);
  }

  void _push(ChatMessage m) =>
      state = state.copyWith(messages: [...state.messages, m]);

  void _replaceLast(String text, {bool typing = false}) {
    if (state.messages.isEmpty) return;
    final list = [...state.messages];
    list[list.length - 1] = list.last.copyWith(text: text, typing: typing);
    state = state.copyWith(messages: list);
  }

  /// 发送聊天：优先 Go SSE 流式；失败/无服务时用本地 mock 并计分（与服务端规则一致的演示路径）。
  Future<void> sendMessage(String text) async {
    _push(ChatMessage(id: ++_msgSeq, isMe: true, text: text));
    _push(ChatMessage(id: ++_msgSeq, isMe: false, text: '', typing: true));
    var streamed = '';
    var serverDone = false;
    try {
      await _api.chatStream(
        text,
        (delta) {
          streamed += delta;
          _replaceLast(streamed, typing: true);
        },
        (earned) {
          serverDone = true;
          _replaceLast(streamed, typing: false);
          _maybeSendPhoto(text);
          state = state.copyWith(
            points: state.points + earned,
            chatCount: state.chatCount + 1,
          );
        },
      );
    } catch (_) {
      // 落入本地演示
    }
    if (!serverDone) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      _replaceLast(mockReply(text, state.personaCode), typing: false);
      _maybeSendPhoto(text);
      state = state.copyWith(
        points: state.points + 2,
        chatCount: state.chatCount + 1,
      );
    }
  }

  /// 宠物照片消息：表达想看照片时，在回复后补发一张宠物照片（对标 Replika 发照片互动）
  void _maybeSendPhoto(String text) {
    if (!wantsPhoto(text)) return;
    unawaited(_deliverPhoto('daily'));
  }

  /// 生成并投递一张宠物照片（仅图片；配文已由回复文本承担）
  Future<void> _deliverPhoto(String scene) async {
    final photo = await _photoService.generate(
      speciesCode: state.speciesCode,
      personaCode: state.personaCode,
      scene: scene,
    );
    _push(
      ChatMessage(
        id: ++_msgSeq,
        isMe: false,
        text: '',
        imageUrl: photo.url,
        imageAsset: photo.asset,
      ),
    );
  }

  /// 附件菜单「让它发张照片」：先打字配文，再发图（AI 生图，未配置时回退海报图）
  Future<void> requestPhoto({String scene = 'daily'}) async {
    _push(ChatMessage(id: ++_msgSeq, isMe: false, text: '', typing: true));
    final photo = await _photoService.generate(
      speciesCode: state.speciesCode,
      personaCode: state.personaCode,
      scene: scene,
    );
    _replaceLast(photoCaptionFor(state.personaCode));
    _push(
      ChatMessage(
        id: ++_msgSeq,
        isMe: false,
        text: '',
        imageUrl: photo.url,
        imageAsset: photo.asset,
      ),
    );
  }

  /// 通话界面用的一问一答（非流式）：返回宠物回复全文（供语音播报/字幕）
  Future<String> voiceAsk(String text) async {
    _push(ChatMessage(id: ++_msgSeq, isMe: true, text: text));
    try {
      final res = await _api.chatOnce(text);
      final reply = (res['content'] as String?)?.trim() ?? '';
      final earned = (res['points_earned'] as num?)?.toInt() ?? 2;
      if (reply.isNotEmpty) {
        _push(ChatMessage(id: ++_msgSeq, isMe: false, text: reply));
        state = state.copyWith(
          points: state.points + earned,
          chatCount: state.chatCount + 1,
        );
        _maybeSendPhoto(text);
        return reply;
      }
    } catch (_) {
      // 落入本地演示
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final reply = mockReply(text, state.personaCode);
    _push(ChatMessage(id: ++_msgSeq, isMe: false, text: reply));
    state = state.copyWith(
      points: state.points + 2,
      chatCount: state.chatCount + 1,
    );
    _maybeSendPhoto(text);
    return reply;
  }

  /// 开通会员（mock 收银台成功后调用）：写入档位并到账积分赠送
  void buyMembership(PlanTier plan) {
    state = state.copyWith(
      memberTier: plan.code,
      points: state.points + plan.pointsBonus,
    );
    unawaited(
      _api
          .createMembershipOrder(plan.code)
          .catchError((_) => <String, dynamic>{}),
    );
  }

  /// 点击宠物互动：返回台词并计 +1（30s 冷却由 UI 层提示、服务端时间桶防刷）。
  String interact() {
    state = state.copyWith(
      interactCount: state.interactCount + 1,
      points: state.points + 1,
    );
    unawaited(_api.interact().catchError((_) => <String, dynamic>{}));
    return interactLineFor(state.personaCode);
  }

  void wearItem(ShopItemData item) {
    state = state.copyWith(
      outfitEmoji: {...state.outfitEmoji, item.slot: item.emoji},
      outfitName: {...state.outfitName, item.slot: item.name},
      outfitCodes: {...state.outfitCodes, item.slot: item.code},
      ownedIds: {...state.ownedIds, item.id},
      background: item.slot == 'background'
          ? backgroundForItem(item.code)
          : state.background,
    );
    unawaited(
      _api
          .patchOutfit(item.slot, item.id)
          .catchError((_) => <String, dynamic>{}),
    );
  }

  String backgroundForItem(String code) {
    if (code.contains('peach')) return 'peach';
    if (code.contains('sage')) return 'sage';
    if (code.contains('night')) return 'night';
    return 'bluehour';
  }

  /// 商店兑换：余额不足返回 false（UI 提示去赚积分，不弹充值墙）。
  bool buyItem(ShopItemData item) {
    if (state.ownedIds.contains(item.id)) return true;
    if (state.points < item.price) return false;
    state = state.copyWith(
      points: state.points - item.price,
      ownedIds: {...state.ownedIds, item.id},
    );
    unawaited(_api.buyItem(item.id).catchError((_) => <String, dynamic>{}));
    return true;
  }

  void setBackground(String bg) {
    state = state.copyWith(background: bg);
    unawaited(_api.patchBackground(bg).catchError((_) => <String, dynamic>{}));
  }

  void deleteMemory(int id) {
    state = state.copyWith(
      memories: state.memories.where((m) => m.id != id).toList(),
    );
  }

  void addPoints(int n) => state = state.copyWith(points: state.points + n);
}

final pawmiApiProvider = Provider<PawmiApi>((ref) => PawmiApi());

final appProvider = StateNotifierProvider<AppController, AppState>(
  (ref) => AppController(ref.watch(pawmiApiProvider)),
);
