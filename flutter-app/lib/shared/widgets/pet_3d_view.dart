import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

/// 3D 宠物视图（GLB + model-viewer）。
///
/// 启用方式：
///   1. 将美术交付的单只 GLB（需含下述动画剪辑，命名与 [PetAnim] 一致）放入 assets/models/，
///      如 assets/models/cat.glb，并在 pubspec.yaml 的 flutter.assets 中登记；
///   2. 运行 flutter run --dart-define=USE_3D=true
/// 未启用或 GLB 不存在时，海报兜底由父级 PetBackdrop 承担（详情见 docs/01 第 6 节）。
const bool use3d = bool.fromEnvironment('USE_3D');

/// 宠物动画剪辑名（与 GLB 内的 animation.name 一一对应；切物种时需同名剪辑齐备）。
/// 交付清单 docs/01 第 6 节：idle_breath / idle_tail / interact_nuzzle / interact_wag /
/// interact_tilt / interact_roll / sleep / happy_jump / gift_present / eat_cake。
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
  eatCake('eat_cake');

  const PetAnim(this.clip);
  final String clip;
}

class Pet3DView extends StatefulWidget {
  final String speciesCode;

  /// 动画剪辑名（传 [PetAnim.clip]，如 PetAnim.nuzzle.clip）。
  final String? animationName;

  /// 剪辑切换计数：值变化时强制重新加载 ModelViewer 实例，
  /// 使 animationName 的变更在 Flutter 侧真正触发 webview 重建并播放新剪辑。
  final int animationKey;

  /// 动画播完回调（一次性互动动画播完后通常回到 idle）。
  final VoidCallback? onAnimationEnd;

  const Pet3DView({
    super.key,
    required this.speciesCode,
    this.animationName,
    this.animationKey = 0,
    this.onAnimationEnd,
  });

  @override
  State<Pet3DView> createState() => _Pet3DViewState();
}

class _Pet3DViewState extends State<Pet3DView> {
  @override
  Widget build(BuildContext context) {
    if (!use3d) {
      // 海报兜底由父级 PetBackdrop 承担，这里只占位渲染透明层
      return const SizedBox.shrink();
    }
    return ModelViewer(
      // ValueKey 让新一轮剪辑切换生成全新 webview 实例，避免同名剪辑/同实例不重播的问题
      key: ValueKey(
        '${widget.speciesCode}_${widget.animationName}_${widget.animationKey}',
      ),
      src: 'assets/models/${widget.speciesCode}.glb',
      alt: 'Pawmi 3D 虚拟宠物',
      autoRotate: true,
      cameraControls: true,
      backgroundColor: const Color(0x00000000),
      animationName: widget.animationName ?? PetAnim.idle.clip,
      autoPlay: true,
    );
  }
}

/// 动画状态控制器：主页共用（idle 待机 / 一次性互动播完回 idle / sleep 切换）。
/// 调用方 setState 后把 [clip]/[seq] 传给 Pet3DView 触发剪辑切换。
class PetAnimController {
  String clip = PetAnim.idle.clip;
  bool sleeping = false;
  int seq = 0;

  void play(PetAnim anim) {
    clip = anim.clip;
    seq++;
    sleeping = anim == PetAnim.sleep;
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
