import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/app_state.dart';
import '../../shared/widgets/pawmi_widgets.dart';
import '../../shared/widgets/pet_3d_view.dart';

/// AR 预览（入口：主页附件菜单「AR 里看看它」）。
///
/// 当前实现：相机视口占位层 + 宠物锚定预览（3D 视图或海报）+ 大小/旋转/重放/拍照控制，
/// 交互链路完整可走查。
/// 正式 AR 接入（接口保持不变）：
/// - 把「视口占位层」替换为 SceneView/ARCore 的 ARView 实时相机流；
/// - 将 assets/models/{species}.glb 作为 ARNode 锚定到检测到的平面；
/// - 平面命中测试（onTap 下发）、缩放/旋转手势、拍照合成接口均已预留位，见 _place/_shutter。
class ArScreen extends ConsumerStatefulWidget {
  const ArScreen({super.key});
  @override
  ConsumerState<ArScreen> createState() => _ArScreenState();
}

class _ArScreenState extends ConsumerState<ArScreen> {
  double _scale = 1.0;
  double _turns = 0.0;
  bool _placed = false;
  bool _torch = false;
  bool _flash = false;
  bool _guides = true;

  void _place() {
    // 正式版：此处触发 AR 平面命中测试并把宠物节点锚定到命中点
    setState(() => _placed = true);
  }

  void _shutter() {
    // 正式版：合成相机帧 + 宠物节点后存入相册
    setState(() => _flash = true);
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _flash = false);
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已保存到相册（AR 演示）')));
  }

  Widget _corner({required bool left, required bool top}) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: Colors.white.withOpacity(left ? 0.9 : 0.0),
            width: 3,
          ),
          right: BorderSide(
            color: Colors.white.withOpacity(left ? 0.0 : 0.9),
            width: 3,
          ),
          top: BorderSide(
            color: Colors.white.withOpacity(top ? 0.9 : 0.0),
            width: 3,
          ),
          bottom: BorderSide(
            color: Colors.white.withOpacity(top ? 0.0 : 0.9),
            width: 3,
          ),
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(left && top ? 14 : 0),
          topRight: Radius.circular(!left && top ? 14 : 0),
          bottomLeft: Radius.circular(left && !top ? 14 : 0),
          bottomRight: Radius.circular(!left && !top ? 14 : 0),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final petView = use3d
        ? Pet3DView(
            speciesCode: state.speciesCode,
            accessories: state.outfitCodes,
          )
        : Image.asset(
            state.species.asset,
            height: 320,
            fit: BoxFit.contain,
            alignment: Alignment.center,
          );
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 相机视口占位层（正式版替换为 ARView 实时相机流）
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF2E3B33),
                  Color(0xFF46543F),
                  Color(0xFF75805F),
                ],
              ),
            ),
          ),
          if (_torch) const ColoredBox(color: Color(0x22FFF6D8)),
          // 点击任意位置放置宠物（正式版为平面命中测试）
          GestureDetector(
            onTap: _place,
            child: Container(color: Colors.transparent),
          ),
          if (_placed)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 90),
                child: Transform.scale(
                  scale: _scale,
                  child: Transform.rotate(
                    angle: _turns * 6.28318,
                    child: petView,
                  ),
                ),
              ),
            ),
          if (_guides) ...[
            Positioned(
              top: 110,
              left: 26,
              child: _corner(left: true, top: true),
            ),
            Positioned(
              top: 110,
              right: 26,
              child: _corner(left: false, top: true),
            ),
            Positioned(
              bottom: 210,
              left: 26,
              child: _corner(left: true, top: false),
            ),
            Positioned(
              bottom: 210,
              right: 26,
              child: _corner(left: false, top: false),
            ),
          ],
          if (!_placed)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 140),
                child: Text(
                  '点击任意位置\n把它放在平面上',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                  ),
                ),
              ),
            ),
          // 顶部栏
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GlassCircleButton(
                      icon: Icons.arrow_back_ios_new,
                      onTap: () => context.pop(),
                    ),
                    const Text(
                      'AR 预览',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                      ),
                    ),
                    GlassCircleButton(
                      icon: _torch ? Icons.flashlight_on : Icons.flashlight_off,
                      onTap: () => setState(() => _torch = !_torch),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 底部控制卡
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 22),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.45),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withOpacity(0.25)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 44,
                        child: Text(
                          '大小',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: Colors.white,
                            thumbColor: Colors.white,
                            inactiveTrackColor: Colors.white24,
                          ),
                          child: Slider(
                            value: _scale,
                            min: 0.6,
                            max: 1.4,
                            onChanged: (v) => setState(() => _scale = v),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const SizedBox(
                        width: 44,
                        child: Text(
                          '旋转',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: Colors.white,
                            thumbColor: Colors.white,
                            inactiveTrackColor: Colors.white24,
                          ),
                          child: Slider(
                            value: _turns,
                            min: -0.5,
                            max: 0.5,
                            onChanged: (v) => setState(() => _turns = v),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _guides = !_guides),
                        child: Icon(
                          _guides ? Icons.crop_free : Icons.crop_free_outlined,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            _placed = false;
                            _scale = 1.0;
                            _turns = 0.0;
                          }),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withOpacity(0.5),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text('重新放置'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _shutter,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFFF7EE),
                            foregroundColor: const Color(0xFF232A4D),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text(
                            '📸 拍照存档',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_flash)
            const Positioned.fill(
              child: IgnorePointer(child: ColoredBox(color: Colors.white70)),
            ),
        ],
      ),
    );
  }
}
