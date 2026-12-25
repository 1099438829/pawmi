import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/models.dart' show shopCatalog;

/// 2D 海报动画宠物视图（video 分支）。
///
/// 与 main 分支的 3D 视图 API 一致（[PetAnim] 剪辑名、[PetAnimController]），
/// 但渲染方式完全不同：直接使用生成海报图（`assets/pets/{species}.jpg`，
/// 与生成图风格一模一样），通过形变动画模拟各剪辑——呼吸/摇摆/歪头/打滚/
/// 跳跃/扑玩等，外加互动时的爱心飘出效果。触摸由父级 GestureDetector
/// 处理（2D 层不吞点击）。
///
/// 剪辑名与时长和 main 分支 GLB 动画一一对应，技能系统/台词零改动。
enum PetAnim {
  idle('idle_breath'),
  idleAlt('idle_tail'),
  nuzzle('interact_nuzzle'),
  wag('interact_wag'),
  tilt('interact_tilt'),
  roll('interact_roll'),
  sleep('sleep'),
  happy('happy_jump'),
  gift('gift_present'),
  eatCake('eat_cake'),
  wave('wave_hello'),
  dance('happy_dance'),
  pounce('play_pounce'),
  stretch('stretch');

  const PetAnim(this.clip);
  final String clip;
}

/// 按剪辑名反查 PetAnim（技能系统以字符串配置剪辑名时用）；无匹配返回 null。
PetAnim? petAnimByClip(String clip) {
  for (final a in PetAnim.values) {
    if (a.clip == clip) return a;
  }
  return null;
}

class _ClipSpec {
  final Duration duration;
  final bool loop;
  const _ClipSpec(this.duration, {this.loop = false});
}

_ClipSpec _specFor(String clip) => switch (clip) {
      'idle_breath' => const _ClipSpec(Duration(seconds: 3), loop: true),
      'idle_tail' => const _ClipSpec(Duration(seconds: 2), loop: true),
      'sleep' => const _ClipSpec(Duration(seconds: 4), loop: true),
      'interact_nuzzle' => const _ClipSpec(Duration(milliseconds: 1400)),
      'interact_wag' => const _ClipSpec(Duration(milliseconds: 1200)),
      'interact_tilt' => const _ClipSpec(Duration(milliseconds: 1800)),
      'interact_roll' => const _ClipSpec(Duration(milliseconds: 1500)),
      'happy_jump' => const _ClipSpec(Duration(seconds: 1)),
      'gift_present' => const _ClipSpec(Duration(milliseconds: 2200)),
      'eat_cake' => const _ClipSpec(Duration(milliseconds: 2400)),
      'wave_hello' => const _ClipSpec(Duration(seconds: 2)),
      'happy_dance' => const _ClipSpec(Duration(milliseconds: 2800)),
      'play_pounce' => const _ClipSpec(Duration(milliseconds: 1400)),
      'stretch' => const _ClipSpec(Duration(milliseconds: 2200)),
      _ => const _ClipSpec(Duration(seconds: 3), loop: true),
    };

/// 互动类剪辑（触发爱心飘出）。
const _heartClips = <String>{
  'interact_nuzzle',
  'interact_wag',
  'interact_tilt',
  'interact_roll',
  'happy_jump',
  'gift_present',
  'eat_cake',
  'wave_hello',
  'happy_dance',
  'play_pounce',
};

/// 由剪辑名与进度 t（0..1）计算形变矩阵。dy/dx 用容器宽高比例表示。
Matrix4 _transformFor(String clip, double t, double w, double h) {
  var dx = 0.0, dy = 0.0, rz = 0.0, rx = 0.0, sx = 1.0, sy = 1.0;
  final e = math.sin(math.pi * t); // 一次性剪辑包络
  final s2 = math.sin(2 * math.pi * t);
  switch (clip) {
    case 'idle_breath':
      sy = 1 + 0.028 * s2;
      dy = -0.005 * s2;
      rz = 0.012 * s2;
    case 'idle_tail':
      rz = 0.05 * s2;
      dx = 0.008 * s2;
    case 'sleep':
      rx = 0.32;
      dy = 0.035 + 0.007 * s2;
      sy = 1 + 0.022 * s2;
      rz = 0.035;
    case 'interact_nuzzle':
      rz = 0.11 * e;
      dx = -0.035 * e;
      dy = 0.02 * e;
      sy = 1 + 0.02 * e;
    case 'interact_wag':
      rz = 0.075 * math.sin(8 * math.pi * t) * (0.3 + 0.7 * e);
      dy = -0.012 * e.abs();
    case 'interact_tilt':
      rz = 0.19 * s2;
      dx = 0.02 * s2;
    case 'interact_roll':
      rz = 2 * math.pi * t;
      dy = -0.055 * e;
    case 'happy_jump':
      dy = -0.115 * e;
      sy = 1 + 0.055 * e;
      sx = 1 - 0.035 * e;
    case 'gift_present':
      sy = 1 + 0.07 * e * (0.65 + 0.35 * math.sin(4 * math.pi * t));
      dy = -0.035 * e;
      rz = 0.055 * math.sin(4 * math.pi * t) * e;
    case 'eat_cake':
      rx = 0.24 * math.sin(4 * math.pi * t) * e;
      dy = 0.018 * math.sin(4 * math.pi * t) * e;
    case 'wave_hello':
      rz = 0.095 * math.sin(4 * math.pi * t);
      dx = 0.012 * math.sin(4 * math.pi * t);
      sy = 1 + 0.02 * e;
    case 'happy_dance':
      dy = -0.05 * math.sin(3 * math.pi * t).abs() * (0.4 + 0.6 * e);
      rz = 0.13 * math.sin(3 * math.pi * t);
      dx = 0.03 * math.sin(3 * math.pi * t);
    case 'play_pounce':
      dy = -0.095 * e;
      dx = 0.045 * e;
      sx = 1 + 0.15 * e;
      sy = 1 + 0.15 * e;
      rz = -0.07 * e;
    case 'stretch':
      sy = 1 + 0.105 * e;
      sx = 1 - 0.06 * e;
      rx = -0.2 * e;
      dy = -0.025 * e;
  }
  const base = 1.05; // 海报轻微推近，让宠物占画面主体
  return Matrix4.identity()
    ..translate(dx * w, dy * h)
    ..rotateZ(rz)
    ..rotateX(rx)
    ..scale(sx * base, sy * base, 1.0);
}

/// 穿戴槽位在宠物画面中的大致位置（画面宽高比例坐标）。
const _slotPos = <String, Offset>{
  'headwear': Offset(0.60, 0.15),
  'collar': Offset(0.50, 0.50),
  'outfit': Offset(0.50, 0.65),
  'prop': Offset(0.69, 0.71),
};

String? _emojiFor(String code) {
  for (final it in shopCatalog) {
    if (it.code == code) return it.emoji;
  }
  return null;
}

class PetAnimatedView extends StatefulWidget {
  final String speciesCode;
  final String? animationName;
  final int animationKey;
  final VoidCallback? onAnimationEnd;
  final Map<String, String> accessories;

  /// 兼容 3D 分支 API：2D 层不吞点击，此参数不再影响渲染，仅保留签名。
  final bool interactive;

  const PetAnimatedView({
    super.key,
    required this.speciesCode,
    this.animationName,
    this.animationKey = 0,
    this.onAnimationEnd,
    this.accessories = const {},
    this.interactive = true,
  });

  @override
  State<PetAnimatedView> createState() => _PetAnimatedViewState();
}

class _PetAnimatedViewState extends State<PetAnimatedView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: _spec.duration);

  String get _clip => widget.animationName ?? PetAnim.idle.clip;
  _ClipSpec get _spec => _specFor(_clip);

  @override
  void initState() {
    super.initState();
    _ctrl.addStatusListener(_onStatus);
    _play();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_spec.loop) {
      widget.onAnimationEnd?.call();
    }
  }

  void _play() {
    _ctrl.duration = _spec.duration;
    if (_spec.loop) {
      _ctrl.repeat();
    } else {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(PetAnimatedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animationName != oldWidget.animationName ||
        widget.animationKey != oldWidget.animationKey ||
        widget.speciesCode != oldWidget.speciesCode) {
      _play();
    }
  }

  @override
  void dispose() {
    _ctrl.removeStatusListener(_onStatus);
    _ctrl.dispose();
    super.dispose();
  }

  Widget _accessoryLayer(double w, double h) {
    final size = (h * 0.085).clamp(18.0, 42.0);
    final children = <Widget>[];
    for (final entry in widget.accessories.entries) {
      if (entry.key == 'background') continue;
      final pos = _slotPos[entry.key];
      final emoji = _emojiFor(entry.value);
      if (pos == null || emoji == null) continue;
      children.add(
        Positioned(
          left: w * pos.dx - size / 2,
          top: h * pos.dy - size / 2,
          child: Text(
            emoji,
            style: TextStyle(fontSize: size, height: 1.0),
          ),
        ),
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Stack(children: children);
  }

  Widget _hearts(double t, double w, double h) {
    if (_spec.loop || !_heartClips.contains(_clip)) {
      return const SizedBox.shrink();
    }
    const offsets = [
      Offset(-0.36, 0.0),
      Offset(0.0, -0.05),
      Offset(0.38, 0.02)
    ];
    const sizes = [22.0, 30.0, 24.0];
    final children = <Widget>[];
    for (var i = 0; i < 3; i++) {
      final p = (t * 1.5 - i * 0.22).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final opacity = (1 - p) * math.sin(math.pi * t.clamp(0.0, 1.0));
      if (opacity <= 0.02) continue;
      final cx = w * 0.5 + offsets[i].dx * w * 0.4;
      final cy = h * 0.36 + offsets[i].dy * h - p * h * 0.16;
      children.add(
        Positioned(
          left: cx - sizes[i] / 2,
          top: cy - sizes[i] / 2,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Text(
              '♥',
              style: TextStyle(
                fontSize: sizes[i],
                height: 1.0,
                color: const Color(0xFFF06292),
                shadows: const [
                  Shadow(color: Colors.white70, blurRadius: 4),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Stack(children: children);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        return AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value;
            return Stack(
              fit: StackFit.expand,
              children: [
                Transform(
                  transform: _transformFor(_clip, t, w, h),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/pets/${widget.speciesCode}.jpg',
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.12),
                        errorBuilder: (context, error, stackTrace) =>
                            const ColoredBox(
                          color: Color(0xFFFFE9D2),
                          child: Center(
                            child: Text('🐾', style: TextStyle(fontSize: 64)),
                          ),
                        ),
                      ),
                      _accessoryLayer(w, h),
                    ],
                  ),
                ),
                _hearts(t, w, h),
              ],
            );
          },
        );
      },
    );
  }
}

/// 动画状态控制器：与 main 分支共用语义（idle 待机 / 一次性互动播完回 idle）。
class PetAnimController {
  String clip = PetAnim.idle.clip;
  bool sleeping = false;
  int seq = 0;

  void play(PetAnim anim) {
    clip = anim.clip;
    seq++;
    sleeping = anim == PetAnim.sleep;
  }

  void playClip(String clipName) {
    clip = clipName;
    seq++;
    sleeping = clipName == PetAnim.sleep.clip;
  }

  void playIdle() {
    clip = sleeping ? PetAnim.sleep.clip : PetAnim.idle.clip;
    seq++;
  }

  void toggleSleep() {
    sleeping = !sleeping;
    clip = sleeping ? PetAnim.sleep.clip : PetAnim.idle.clip;
    seq++;
  }
}
