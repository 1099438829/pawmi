import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

/// 3D 宠物视图（GLB + model-viewer）。
///
/// 启用方式：assets/models/{species}.glb 已由 tools/generate_pet_models.py
/// 程序化生成（8 物种，含与 [PetAnim] 同名的动画剪辑），默认启用；
/// 低端机可传 --dart-define=USE_3D=false 回退海报。
/// 未启用或 GLB 不存在时，海报兜底由父级 PetBackdrop 承担（详情见 docs/01 第 6 节）。
const bool use3d = bool.fromEnvironment('USE_3D', defaultValue: true);

/// 宠物动画剪辑名（与 GLB 内的 animation.name 一一对应；切物种时需同名剪辑齐备）。
/// 交付清单 docs/01 第 6 节：idle_breath / idle_tail / interact_nuzzle / interact_wag /
/// interact_tilt / interact_roll / sleep / happy_jump / gift_present / eat_cake /
/// wave_hello / happy_dance / play_pounce / stretch。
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

// ---------------------------------------------------------------------------
// 统一相机与穿戴锚点
//
// 宠物本体与每个饰品都是独立的 ModelViewer 实例，靠「同相机参数 + 屏幕偏移」对齐：
// 显式距离/FOV 使世界尺寸→屏幕像素的比例在所有实例间一致，target 为注视点；
// 饰品模型原点通过 Transform 平移到宠物身上对应部位的锚点（见 _slotAnchor）。
// ---------------------------------------------------------------------------

const String _kCameraOrbit = '0deg 80deg 3.0m';
const String _kFieldOfView = '32';
const double _kDistance = 3.0;
const double _kFovRad = 32 * math.pi / 180;

/// 距离 3.0m、FOV 32° 时目标平面处可视高度（世界单位）≈1.72。
final double _visibleHeight = 2 * _kDistance * math.tan(_kFovRad / 2);

/// 宠物注视点高度（世界坐标）。兔子长耳更高，单独抬高避免出框。
double _targetYFor(String speciesCode) => speciesCode == 'rabbit' ? 0.55 : 0.45;

String _cameraTargetFor(String speciesCode) =>
    '0m ${_targetYFor(speciesCode).toStringAsFixed(2)}m 0m';

/// 各穿戴部位在宠物模型中的锚点（x, y 世界坐标，z 恒为正面）。
const Map<String, Offset> _slotAnchor = {
  'headwear': Offset(0, 0.90),
  'collar': Offset(0, 0.58),
  'outfit': Offset(0, 0.34),
  'prop': Offset(0, 0.20),
};

/// 个别道具的专属锚点（气球举在手边、向日葵高一点等）。
const Map<String, Offset> _codeAnchorOverride = {
  'balloon': Offset(0.32, 0.30),
  'sunflower': Offset(0, 0.28),
  'daisy': Offset(0, 0.24),
  'mini_cake': Offset(0, 0.22),
};

/// 模型资源路径：Web 端平台视图按 URL 原样请求，Flutter 产物位于 assets/assets/ 下，
/// 故 Web 需补一层前缀；移动端走 rootBundle 按资源键加载，保持原路径。
String _modelSrc(String assetPath) => kIsWeb ? 'assets/$assetPath' : assetPath;

/// 有 3D 模型文件的饰品编码（assets/models/accessories/{code}.glb）。
/// 与 tools/generate_pet_models.py 的 ACCESSORIES 一一对应；不在表内时只显示 emoji 兜底。
const Set<String> kAccessory3DCodes = {
  'bow_pink',
  'strawberry_clip',
  'xmas_hat',
  'sweater_cream',
  'qipao_red',
  'bell_collar',
  'star_necklace',
  'mini_cake',
  'daisy',
  'bear_ears',
  'star_clip',
  'sunflower',
  'crown',
  'sailor',
  'berry_dress',
  'star_cape',
  'bow_tie',
  'pearl_necklace',
  'bubble_tea',
  'fish_cookie',
  'balloon',
  'bamboo_snack',
  'carrot',
  'seed_pouch',
};

/// 饰品叠加顺序：外衣在下、项圈/头饰居中、道具在最上层。
const List<String> _slotLayerOrder = ['outfit', 'collar', 'headwear', 'prop'];

class Pet3DView extends StatefulWidget {
  final String speciesCode;

  /// 动画剪辑名（传 [PetAnim.clip]，如 PetAnim.nuzzle.clip）。
  final String? animationName;

  /// 剪辑切换计数：值变化时强制重新加载 ModelViewer 实例，
  /// 使 animationName 的变更在 Flutter 侧真正触发 webview 重建并播放新剪辑。
  final int animationKey;

  /// 动画播完回调（一次性互动动画播完后通常回到 idle）。
  final VoidCallback? onAnimationEnd;

  /// 当前穿戴：slot -> 商品编码（如 {'headwear': 'bow_pink'}）。
  /// 命中的饰品以独立 3D 子模型叠加在宠物身上；无穿戴时为空。
  final Map<String, String> accessories;

  /// 是否接收手势（拖动旋转）。Web 端平台视图会吞点击，故主页/通话这类
  /// 需要把点击交给 Flutter GestureDetector 的场景传 false（CSS 穿透）。
  final bool interactive;

  const Pet3DView({
    super.key,
    required this.speciesCode,
    this.animationName,
    this.animationKey = 0,
    this.onAnimationEnd,
    this.accessories = const {},
    this.interactive = true,
  });

  @override
  State<Pet3DView> createState() => _Pet3DViewState();
}

class _Pet3DViewState extends State<Pet3DView> {
  /// 本次要渲染的饰品层：(slot, code)，按叠加顺序排序，过滤无模型/背景类。
  List<MapEntry<String, String>> get _layers {
    final list = widget.accessories.entries
        .where(
          (e) =>
              e.key != 'background' &&
              _slotAnchor.containsKey(e.key) &&
              kAccessory3DCodes.contains(e.value),
        )
        .toList()
      ..sort(
        (a, b) => _slotLayerOrder
            .indexOf(a.key)
            .compareTo(_slotLayerOrder.indexOf(b.key)),
      );
    return list;
  }

  @override
  Widget build(BuildContext context) {
    if (!use3d) {
      // 海报兜底由父级 PetBackdrop 承担，这里只占位渲染透明层
      return const SizedBox.shrink();
    }
    final layers = _layers;
    final hasAccessories = layers.isNotEmpty;
    final targetY = _targetYFor(widget.speciesCode);
    final accKey = layers.map((e) => '${e.key}:${e.value}').join(',');

    return Stack(
      fit: StackFit.expand,
      children: [
        ModelViewer(
          // ValueKey 让新一轮剪辑切换生成全新 webview 实例，避免同名剪辑/同实例不重播的问题；
          // 穿戴变化时一并重建，使自动旋转/旋转范围限制即时生效。
          key: ValueKey(
            '${widget.speciesCode}_${widget.animationName}_${widget.animationKey}_$accKey',
          ),
          src: _modelSrc('assets/models/${widget.speciesCode}.glb'),
          alt: 'Pawmi 3D 虚拟宠物',
          // 有饰品时关闭自动旋转并限制拖动范围，避免饰品层与本体错位；
          // 无饰品时保持自动旋转展示。
          autoRotate: !hasAccessories,
          cameraControls: true,
          cameraOrbit: _kCameraOrbit,
          cameraTarget: _cameraTargetFor(widget.speciesCode),
          fieldOfView: _kFieldOfView,
          minCameraOrbit: hasAccessories ? '-35deg 55deg auto' : null,
          maxCameraOrbit: hasAccessories ? '35deg 95deg auto' : null,
          backgroundColor: const Color(0x00000000),
          // 非交互模式：指针事件穿透到 Flutter 层（点宠物互动/睡眠在 Web 上才能收到）
          relatedCss: widget.interactive
              ? null
              : 'model-viewer { pointer-events: none !important; }',
          animationName: widget.animationName ?? PetAnim.idle.clip,
          autoPlay: true,
        ),
        // 饰品子模型层：与本体同相机参数，靠平移落到锚点；不拦截手势（拖动归本体）。
        for (final layer in layers)
          LayoutBuilder(
            key: ValueKey('acc_${layer.key}_${layer.value}'),
            builder: (context, constraints) {
              final anchor = _codeAnchorOverride[layer.value] ??
                  _slotAnchor[layer.key] ??
                  Offset.zero;
              // 像素/世界单位 = 可视高度像素 / 可视高度世界单位
              final s = constraints.maxHeight / _visibleHeight;
              return IgnorePointer(
                child: Transform.translate(
                  offset: Offset(anchor.dx * s, -(anchor.dy - targetY) * s),
                  child: ModelViewer(
                    src: _modelSrc(
                        'assets/models/accessories/${layer.value}.glb'),
                    alt: '宠物饰品',
                    autoRotate: false,
                    cameraControls: false,
                    cameraOrbit: _kCameraOrbit,
                    cameraTarget: _cameraTargetFor(widget.speciesCode),
                    fieldOfView: _kFieldOfView,
                    backgroundColor: const Color(0x00000000),
                  ),
                ),
              );
            },
          ),
      ],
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
