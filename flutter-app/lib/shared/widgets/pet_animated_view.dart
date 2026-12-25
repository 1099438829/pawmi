import 'package:flutter/material.dart';

import '../../core/models/models.dart' show shopCatalog;

/// 静态海报宠物视图（video 分支）。
///
/// 按需求回退为纯静态图片：宠物区域只显示生成海报图
/// （`assets/pets/{species}.jpg`），无形变动画；点触仅由父级
/// GestureDetector 弹台词气泡。穿戴品按槽位以商品 emoji 静态叠加。
///
/// API 与 3D/动画版保持一致（[PetAnim] 剪辑名、[PetAnimController]、
/// animationName/animationKey 参数保留但不再驱动画面），页面层零改动。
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

class PetAnimatedView extends StatelessWidget {
  final String speciesCode;
  final String? animationName;
  final int animationKey;
  final VoidCallback? onAnimationEnd;
  final Map<String, String> accessories;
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

  Widget _accessoryLayer(double w, double h) {
    final size = (h * 0.085).clamp(18.0, 42.0);
    final children = <Widget>[];
    for (final entry in accessories.entries) {
      if (entry.key == 'background') continue;
      final pos = _slotPos[entry.key];
      final emoji = _emojiFor(entry.value);
      if (pos == null || emoji == null) continue;
      children.add(
        Positioned(
          left: w * pos.dx - size / 2,
          top: h * pos.dy - size / 2,
          child: Text(emoji, style: TextStyle(fontSize: size, height: 1.0)),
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
        return Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/pets/$speciesCode.jpg',
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.12),
              errorBuilder: (context, error, stackTrace) => const ColoredBox(
                color: Color(0xFFFFE9D2),
                child:
                    Center(child: Text('🐾', style: TextStyle(fontSize: 64))),
              ),
            ),
            _accessoryLayer(w, h),
          ],
        );
      },
    );
  }
}

/// 动画状态控制器：与 main 分支共用语义；静态版仅维护状态与计数。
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
