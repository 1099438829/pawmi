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
              ref.read(appProvider.notifier).requestPhoto();
              _scrollToBottomDelayed();
            }),
            _attachTile('🎁', '节日惊喜预告', '生日、纪念日、节假日的蛋糕和祝福', () {
              Navigator.of(sheetCtx).pop();
              context.go('/gift');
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
    // 3D 模式：随机播放一次性互动剪辑（无 3D 时仅状态变化、无副作用）
    _anim.play(
      const [PetAnim.nuzzle, PetAnim.wag, PetAnim.tilt, PetAnim.roll][_rng
          .nextInt(4)],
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
              // 宠物可点击区域（3D 视图层叠在海报之上；USE_3D=true 时替换为 GLB）
              Expanded(
                flex: 5,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _tapPet,
                  onLongPress: _toggleSleep,
                  child: Stack(
                    children: [
                      Pet3DView(
                        speciesCode: state.speciesCode,
                        animationName: _anim.clip,
                        animationKey: _anim.seq,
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

/// 通话界面（对标截图1/2 右下通话钮）：全屏宠物 + 计时 + 实时字幕。
/// 当前形态为文字陪聊的通话浮层（字幕轮播宠物台词），真人语音为二期能力。
class _CallView extends StatefulWidget {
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
  State<_CallView> createState() => _CallViewState();
}

class _CallViewState extends State<_CallView> {
  Timer? _timer;
  Timer? _captionTimer;
  int _seconds = 0;
  int _captionIdx = 0;
  bool _muted = false;

  List<String> get _captions => [
    greetingFor(widget.speciesCode, widget.personaCode, widget.petName),
    interactLineFor(widget.personaCode),
    '主人，今天也辛苦啦，靠着我休息一下吧。',
    '……嗯，我在认真听，你慢慢说。',
    '嘿嘿，有什么开心的事也要第一时间告诉我哦！',
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
    _captionTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) setState(() => _captionIdx++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _captionTimer?.cancel();
    super.dispose();
  }

  String get _clock {
    final m = _seconds ~/ 60;
    final s = _seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final captions = _captions;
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
              const Spacer(),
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
                    captions[_captionIdx % captions.length],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF333333),
                      fontSize: 15.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _EqBars(),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _CallCtrl(
                    icon: _muted ? Icons.mic_off : Icons.mic,
                    label: _muted ? '已静音' : '静音',
                    onTap: () => setState(() => _muted = !_muted),
                  ),
                  const SizedBox(width: 26),
                  _CallCtrl(
                    icon: Icons.call_end,
                    label: '挂断',
                    danger: true,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 26),
                  _CallCtrl(
                    icon: Icons.keyboard,
                    label: '写字条',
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
  const _EqBars();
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
          final phase = (_c.value + i * 0.18) % 1.0;
          final h = 10 + (phase < 0.5 ? phase * 2 : (1 - phase) * 2) * 16;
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
