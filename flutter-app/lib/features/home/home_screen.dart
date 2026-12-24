import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';
import '../../shared/widgets/pet_3d_view.dart';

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(appProvider.notifier).ensureSession();
      ref.read(appProvider.notifier).greetIfNeeded();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    _bubbleTimer?.cancel();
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

  void _toggleSleep() {
    _anim.toggleSleep();
    setState(() => _bubble = _anim.sleeping ? '💤 它睡着啦，晚安（再点一下叫醒它）' : '☀️ 它醒啦');
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  void _tapPet() {
    final now = DateTime.now();
    final cooled =
        _lastInteract == null || now.difference(_lastInteract!).inSeconds >= 30;
    final line = ref.read(appProvider.notifier).interact();
    // 3D 模式：随机播放一个一次性互动剪辑（无 3D 时仅部件重建、无副作用）
    _anim.play(const [PetAnim.nuzzle, PetAnim.wag, PetAnim.tilt, PetAnim.roll][_rng.nextInt(4)]);
    setState(() {
      _bubble = line;
      _wiggling = true;
      if (cooled) _lastInteract = now;
    });
    // 入场动画结束后复位
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _wiggling = false);
    });
    // 互动剪辑播完回 idle 待机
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
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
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
              // 宠物可点击区域（3D 视图层叠在海报之上；USE_3D=true 时替换为 GLB）
              Expanded(
                flex: 5,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _tapPet,
                  onLongPress: _toggleSleep,
                  child: Stack(
                    children: [
                      Pet3DView(speciesCode: state.speciesCode, animationName: _anim.clip, animationKey: _anim.seq),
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
                                horizontal: 16,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: PawmiColors.paper,
                                borderRadius: BorderRadius.circular(18),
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
                                  fontSize: 14,
                                  color: Color(0xFF333333),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 10,
                        right: 14,
                        child: PointsPill(points: state.points),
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withOpacity(0.45)),
                ),
                child: Text(
                  _todayLabel(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(30, 6, 30, 0),
                child: Text(
                  'Pawmi 是 AI 宠物，不能提供医疗建议。如遇危机，请寻求专业帮助。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    height: 1.5,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 52,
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
                            const Icon(
                              Icons.attach_file,
                              color: Colors.white,
                              size: 20,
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
                                  hintText:
                                      'Your message · 给${state.petName}留言',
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
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('语音陪伴即将上线（第二阶段）'),
                          duration: Duration(seconds: 1),
                        ),
                      ),
                      child: Container(
                        width: 52,
                        height: 52,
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
