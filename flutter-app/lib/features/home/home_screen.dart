import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';
import '../../shared/widgets/pet_animated_view.dart';
import '../../core/services/ai_services.dart';

/// 主页聊天 —— 对标截图1/2：全屏宠物背景、顶部胶囊、日期胶囊、免责声明、底部毛玻璃输入条。
/// 点击宠物区域触发互动动画（蹭蹭/摇尾巴等 clip 由后端按人设下发）+ 台词气泡。
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String? _bubble;
  Timer? _bubbleTimer;
  DateTime? _lastInteract;
  bool _wiggling = false;
  final _anim = PetAnimController();
  final _rng = math.Random();
  Timer? _greetTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(appProvider.notifier).ensureSession();
      ref.read(appProvider.notifier).greetIfNeeded();
      _scheduleWelcomeGreeting();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    _bubbleTimer?.cancel();
    _greetTimer?.cancel();
    super.dispose();
  }

  void _send() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    ref.read(appProvider.notifier).sendMessage(text);
    _scrollToBottomDelayed();
  }

  void _scrollToBottomDelayed() {
    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showAttachSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.92),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '发点什么给它？',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: PawmiColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            _attachTile('📸', '让它发张照片', '它会摆个姿势，拍一张给你看', () {
              Navigator.of(sheetCtx).pop();
              _showPhotoScenes();
              _scrollToBottomDelayed();
            }),
            _attachTile('🎁', '节日惊喜预告', '生日、纪念日、节假日的蛋糕和祝福', () {
              Navigator.of(sheetCtx).pop();
              context.go('/gift');
            }),
            _attachTile('🎥', 'AR 里看看它', '把宠物放到你房间里（AR 预览）', () {
              Navigator.of(sheetCtx).pop();
              context.push('/ar');
            }),
          ],
        ),
      ),
    );
  }

  Widget _attachTile(
    String emoji,
    String title,
    String sub,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: PawmiColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: PawmiColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: PawmiColors.muted,
            ),
          ],
        ),
      ),
    );
  }

  void _showPhotoScenes() {
    const scenes = <(String, String, String)>[
      ('daily', '🌿', '日常散步'),
      ('sleep', '💤', '睡午觉'),
      ('cake', '🍰', '端着蛋糕'),
      ('night', '🌙', '看星星'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.92),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '选个场景，让它拍一张',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: PawmiColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: scenes.map((scene) {
                final (code, emoji, label) = scene;
                return GestureDetector(
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    ref.read(appProvider.notifier).requestPhoto(scene: code);
                    _scrollToBottomDelayed();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: PawmiColors.cream,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: PawmiColors.line),
                    ),
                    child: Text(
                      '$emoji $label',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: PawmiColors.ink,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  void _toggleSleep() {
    _anim.toggleSleep();
    setState(() => _bubble = _anim.sleeping ? '💤 它睡着啦，晚安（再点一下叫醒它）' : '☀️ 它醒啦');
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  /// 主动打招呼：进入主页先挥手问好；之后每 45 秒若空闲（未睡、无气泡）再主动问候一次。
  void _scheduleWelcomeGreeting() {
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      _waveAndGreet();
    });
    _greetTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (!mounted || _anim.sleeping || _bubble != null) return;
      _waveAndGreet();
    });
  }

  void _waveAndGreet() {
    final species = ref.read(appProvider).speciesCode;
    _anim.play(PetAnim.wave);
    setState(() => _bubble = proactiveGreetingFor(species));
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _bubble = null);
    });
    Future<void>.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) {
        _anim.playIdle();
        setState(() {});
      }
    });
  }

  void _tapPet() {
    final now = DateTime.now();
    final cooled =
        _lastInteract == null || now.difference(_lastInteract!).inSeconds >= 30;
    final line = ref.read(appProvider.notifier).interact();
    // 3D 模式：随机播放一次性互动剪辑（无 3D 时仅状态变化、无副作用）
    _anim.play(
      const [
        PetAnim.nuzzle,
        PetAnim.wag,
        PetAnim.tilt,
        PetAnim.roll
      ][_rng.nextInt(4)],
    );
    setState(() {
      _bubble = line;
      _wiggling = true;
      if (cooled) _lastInteract = now;
    });
    // 入场动画结束后复位
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _wiggling = false);
    });
    // 一次性互动剪辑播完回 idle 待机
    Future<void>.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) {
        _anim.playIdle();
        setState(() {});
      }
    });
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 2000), () {
      if (mounted) setState(() => _bubble = null);
    });
    if (!cooled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('互动冷却中，明天再多陪陪它～'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  /// 播放技能：未解锁提示还差几次互动；已解锁按正常互动计分 + 播剪辑 + 气泡台词。
  void _playSkill(AppState state, PetSkill skill) {
    if (!skillUnlocked(skill, state.interactCount)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '「${skill.name}」再陪它玩 ${skill.unlockInteract - state.interactCount} 次互动就解锁啦',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    ref.read(appProvider.notifier).interact();
    final anim = petAnimByClip(skill.clip);
    if (anim != null) _anim.play(anim);
    setState(() => _bubble = skill.line);
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _bubble = null);
    });
    Future<void>.delayed(const Duration(milliseconds: 3000), () {
      if (mounted) {
        _anim.playIdle();
        setState(() {});
      }
    });
  }

  Widget _skillChip(AppState state, PetSkill skill) {
    final unlocked = skillUnlocked(skill, state.interactCount);
    return GestureDetector(
      onTap: () => _playSkill(state, skill),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: unlocked
              ? Colors.white.withOpacity(0.9)
              : Colors.white.withOpacity(0.35),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withOpacity(0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(skill.emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Text(
              skill.name,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: unlocked ? PawmiColors.ink : Colors.white70,
              ),
            ),
            if (!unlocked) ...[
              const SizedBox(width: 4),
              const Text('🔒', style: TextStyle(fontSize: 11)),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    // 流式回复期间自动跟随到底部
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToBottomDelayed(),
    );

    return Scaffold(
      body: PetBackdrop(
        speciesCode: state.speciesCode,
        background: state.background,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    PetNamePill(
                      petName: state.petName,
                      onTap: () => context.go('/profile'),
                    ),
                    GlassCircleButton(
                      icon: Icons.settings,
                      onTap: () => context.go('/settings'),
                    ),
                  ],
                ),
              ),
              // 宠物可点击区域（video 分支：2D 海报动画层，点触触发互动动画）
              Expanded(
                flex: 5,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _tapPet,
                  onLongPress: _toggleSleep,
                  child: Stack(
                    children: [
                      PetAnimatedView(
                        speciesCode: state.speciesCode,
                        animationName: _anim.clip,
                        animationKey: _anim.seq,
                        accessories: state.outfitCodes,
                        interactive: false,
                      ),
                      if (_wiggling)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.only(top: 40),
                            child: Icon(
                              Icons.pets,
                              color: Colors.white70,
                              size: 30,
                            ),
                          ),
                        ),
                      if (_bubble != null)
                        Positioned(
                          top: 26,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 17,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black38,
                                    blurRadius: 14,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Text(
                                _bubble!,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  color: Color(0xFF333333),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // 对话流
              Expanded(
                flex: 4,
                child: ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.only(bottom: 4),
                  itemCount: state.messages.length,
                  itemBuilder: (_, i) => ChatBubble(message: state.messages[i]),
                ),
              ),
              if (state.messages.length <= 1) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF37302E).withOpacity(0.45),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    _todayLabel(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(36, 7, 36, 0),
                  child: Text(
                    'Pawmi 是 AI 宠物，不能提供医疗建议。如遇危机，请寻求专业帮助。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
              // 玩耍技能栏：随互动次数解锁更多动作（挥手/跳舞/扑玩球等）
              SizedBox(
                height: 44,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: petSkills.length,
                  itemBuilder: (_, i) => _skillChip(state, petSkills[i]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 54,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.22),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: _showAttachSheet,
                              child: const Icon(
                                Icons.attach_file,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _ctrl,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                ),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Your message',
                                  hintStyle: const TextStyle(
                                    color: Colors.white70,
                                  ),
                                ),
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => _send(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => _CallView(
                            petName: state.petName,
                            speciesCode: state.speciesCode,
                            background: state.background,
                            personaCode: state.personaCode,
                          ),
                        ),
                      ),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.22),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.5),
                          ),
                        ),
                        child: const Icon(
                          Icons.call,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _todayLabel() {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final now = DateTime.now();
    return '${months[now.month - 1]} ${now.day}, ${now.year}';
  }
}

/// 通话界面（对标截图1/2 右下通话钮）：点大麦克风 → 引擎识别 → 宠物回复 → 播报。
/// 语音实现经 VoiceEngine 接口注入（core/services/ai_services.dart）：
/// Mock 引擎走演示流程；正式接入时换 record 录音 + 后端 /voice/transcribe、/voice/tts。
class _CallView extends ConsumerStatefulWidget {
  final String petName;
  final String speciesCode;
  final String background;
  final String personaCode;
  const _CallView({
    required this.petName,
    required this.speciesCode,
    required this.background,
    required this.personaCode,
  });
  @override
  ConsumerState<_CallView> createState() => _CallViewState();
}

class _CallViewState extends ConsumerState<_CallView> {
  Timer? _timer;
  int _seconds = 0;
  int _turnId = 0;
  bool _busy = false;
  bool _listening = false;
  bool _speaking = false;
  bool _muted = false;
  String _userText = '';
  String _petText = '';
  late final VoiceEngine _engine;
  final _callAnim = PetAnimController();

  @override
  void initState() {
    super.initState();
    _engine = ref.read(voiceEngineProvider);
    _callAnim.play(PetAnim.wave); // 接通先挥手打招呼
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _clock {
    final m = _seconds ~/ 60;
    final sec = _seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  String get _hint {
    if (_speaking) return '它在说话…点大按钮可打断';
    if (_listening) return '正在听你说话…';
    if (_busy) return '它在想想…';
    return '点一下，跟它说话';
  }

  Future<void> _turn() async {
    if (_muted) {
      setState(() => _petText = '（已静音）打开麦克风再和我说话吧');
      return;
    }
    final id = ++_turnId;
    bool alive() => mounted && id == _turnId;
    setState(() {
      _busy = true;
      _listening = true;
      _userText = '';
      _petText = '';
      _callAnim.play(PetAnim.tilt); // 聆听时歪头
    });
    final heard = await _engine.listenOnce();
    if (!alive()) return;
    setState(() {
      _listening = false;
      _userText = heard;
    });
    if (heard.trim().isEmpty) {
      setState(() {
        _petText = '嗯？我好像没听清……再说一次好不好？';
        _busy = false;
        _callAnim.playIdle();
      });
      return;
    }
    final reply = await ref.read(appProvider.notifier).voiceAsk(heard);
    if (!alive()) return;
    setState(() {
      _speaking = true;
      _petText = reply;
      _callAnim.play(PetAnim.wag); // 说话时摇尾巴
    });
    await _engine.speak(reply);
    if (!alive()) return;
    setState(() {
      _speaking = false;
      _busy = false;
      _callAnim.playIdle();
    });
  }

  void _interrupt() {
    _turnId++;
    setState(() {
      _busy = false;
      _listening = false;
      _speaking = false;
      _callAnim.playIdle();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PetBackdrop(
        speciesCode: widget.speciesCode,
        background: widget.background,
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 18),
              Text(
                widget.petName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 10)],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _clock,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 4),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.videocam, color: Colors.white70, size: 14),
                  SizedBox(width: 4),
                  Text(
                    '视频通话',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                ],
              ),
              // 视频画面：3D 宠物实时表情动作（开场挥手/聆听歪头/说话摇尾）
              Expanded(
                child: PetAnimatedView(
                  speciesCode: widget.speciesCode,
                  animationName: _callAnim.clip,
                  animationKey: _callAnim.seq,
                  accessories: ref.watch(appProvider).outfitCodes,
                  interactive: false,
                ),
              ),
              if (_userText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(60, 0, 16, 10),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 17,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: PawmiColors.ink,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        _userText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 34),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    _petText.isNotEmpty
                        ? _petText
                        : (_listening ? '· · ·' : '在吗？点下面的麦克风，跟我说话吧'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF333333),
                      fontSize: 15.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _EqBars(active: _listening || _speaking),
              const Spacer(),
              Text(
                _hint,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _CallCtrl(
                    icon: _muted ? Icons.mic_off : Icons.mic,
                    label: _muted ? '已静音' : '静音',
                    onTap: () => setState(() => _muted = !_muted),
                  ),
                  const SizedBox(width: 22),
                  GestureDetector(
                    onTap: _busy ? _interrupt : _turn,
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _listening
                            ? const Color(0xFFE05252)
                            : PawmiColors.cream,
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 14,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        _speaking ? Icons.stop : Icons.mic,
                        color: _listening ? Colors.white : PawmiColors.ink,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(width: 22),
                  _CallCtrl(
                    icon: Icons.call_end,
                    label: '挂断',
                    danger: true,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 34),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallCtrl extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool danger;
  final VoidCallback onTap;
  const _CallCtrl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: danger
                  ? const Color(0xFFE05252)
                  : Colors.white.withOpacity(0.22),
              border: Border.all(color: Colors.white.withOpacity(0.5)),
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
        ),
      ],
    );
  }
}

class _EqBars extends StatefulWidget {
  final bool active;
  const _EqBars({this.active = true});
  @override
  State<_EqBars> createState() => _EqBarsState();
}

class _EqBarsState extends State<_EqBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(5, (i) {
          final double h;
          if (widget.active) {
            final phase = (_c.value + i * 0.18) % 1.0;
            h = 10 + (phase < 0.5 ? phase * 2 : (1 - phase) * 2) * 16;
          } else {
            h = 8;
          }
          return Container(
            width: 5,
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(99),
            ),
          );
        }),
      ),
    );
  }
}
