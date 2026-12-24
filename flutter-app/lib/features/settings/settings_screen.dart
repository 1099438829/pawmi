import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';

/// 设置页 —— 对标截图6：Blue hour 蓝紫渐变、Get closer 推广卡、Background 四主题圆点、ACCOUNT/RESOURCES 分组。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _bgs = <String, String>{
    'bluehour': 'Blue hour',
    'peach': 'Peach afternoon',
    'sage': 'Sage morning',
    'night': 'Warm night lights',
  };

  static const _dotColors = <String, List<Color>>{
    'bluehour': [Color(0xFF9DB8FF), Color(0xFF3D63DD), Color(0xFF1D2F7A)],
    'peach': [Color(0xFFFFC9B0), Color(0xFFE88CA0), Color(0xFFB85C7A)],
    'sage': [Color(0xFFC2D4B2), Color(0xFF7FA07A), Color(0xFF44624A)],
    'night': [Color(0xFF8A6BC9), Color(0xFF4A3226), Color(0xFF241A2E)],
  };

  Widget _row(
    String title,
    String? sub,
    VoidCallback? onTap, {
    bool external = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      sub,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.10),
                border: Border.all(color: Colors.white.withOpacity(0.25)),
              ),
              child: Icon(
                external ? Icons.arrow_outward : Icons.arrow_forward_ios,
                color: Colors.white70,
                size: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 6),
      child: Row(
        children: [
          const Expanded(child: Divider(color: Colors.white24, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                letterSpacing: 3,
              ),
            ),
          ),
          const Expanded(child: Divider(color: Colors.white24, height: 1)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4A74E8), Color(0xFF2B4BC4), Color(0xFF1D2F7A)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GlassCircleButton(
                      icon: Icons.close,
                      onTap: () => context.go('/home'),
                    ),
                    const Text(
                      'Settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
              // Get closer 卡（截图6）→ 本产品：积分特典入口（照片右上倾斜叠放）
              Container(
                margin: const EdgeInsets.fromLTRB(18, 24, 18, 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.32)),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 122, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '和 ${state.petName} 更亲近',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            '开启积分特典：生日、纪念日、节假日，它都会端着蛋糕来给你惊喜。',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              height: 1.55,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton(
                            onPressed: () => context.go('/plans'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PawmiColors.cream,
                              foregroundColor: PawmiColors.ink,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            child: const Text(
                              '看会员套餐',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 16,
                      top: -14,
                      child: Transform.rotate(
                        angle: -0.08,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.5),
                              width: 1.5,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black38,
                                blurRadius: 16,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(17),
                            child: Image.asset(
                              state.species.asset,
                              width: 102,
                              height: 114,
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -0.3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Background（截图6）
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Background',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _bgs[state.background] ?? 'Blue hour',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: _bgs.keys.map((code) {
                        final on = state.background == code;
                        final c = _dotColors[code]!;
                        return GestureDetector(
                          onTap: () => ref
                              .read(appProvider.notifier)
                              .setBackground(code),
                          child: Container(
                            margin: const EdgeInsets.only(left: 10),
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: c,
                                center: const Alignment(-0.4, -0.4),
                              ),
                              border: Border.all(
                                color: on ? Colors.white : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              _section('ACCOUNT'),
              _row('My Pawmi account', null, () => context.go('/profile')),
              _row('会员套餐', '积分特典、专属装扮与 AR 滤镜', () => context.go('/plans')),
              _row('Your Privacy Choices', '广告与分析（默认关闭聊天上报）', null),
              _row('记忆与纪念日', '它记住的事、重要日子与惊喜开关', () => context.go('/profile')),
              _section('RESOURCES'),
              _row('Help center', null, null, external: true),
              _row('Terms of service', null, null, external: true),
              _row('Privacy policy', null, null, external: true),
              _row('Cookie policy', null, null, external: true),
              const SizedBox(height: 40),
              const Center(
                child: Text(
                  'Pawmi 帕米 v1.0 · SoloDev MVP',
                  style: TextStyle(color: Colors.white38, fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
