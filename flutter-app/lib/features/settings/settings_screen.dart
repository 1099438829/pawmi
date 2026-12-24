import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/app_state.dart';
import '../../shared/widgets/pawmi_widgets.dart';

/// 设置页 —— 对标截图6：Blue hour 蓝紫渐变、Get closer 推广卡、Background 四主题圆点、ACCOUNT/RESOURCES 分组。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _bgs = <String, String>{
    'bluehour': '蓝调时刻 Blue hour',
    'peach': '蜜桃午后 Peach',
    'sage': '森系晨雾 Sage',
    'night': '星夜暖灯 Night',
  };

  static const _dotColors = <String, List<Color>>{
    'bluehour': [Color(0xFF9DB8FF), Color(0xFF3D63DD), Color(0xFF1D2F7A)],
    'peach': [Color(0xFFFFC9B0), Color(0xFFE88CA0), Color(0xFFB85C7A)],
    'sage': [Color(0xFFC2D4B2), Color(0xFF7FA07A), Color(0xFF44624A)],
    'night': [Color(0xFF8A6BC9), Color(0xFF4A3226), Color(0xFF241A2E)],
  };

  Widget _row(String title, String? sub, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    sub,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
            const Text(
              '›',
              style: TextStyle(color: Colors.white60, fontSize: 22),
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
                letterSpacing: 4,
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
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GlassCircleButton(
                      icon: Icons.close,
                      onTap: () => context.go('/home'),
                    ),
                    const Text(
                      'Settings 设置',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
              // Get closer 卡（截图6）→ 本产品：积分特典入口
              Container(
                margin: const EdgeInsets.fromLTRB(18, 18, 18, 4),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '和 ${state.petName} 更亲近',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '开启积分特典：生日、纪念日、节假日，它都会端着蛋糕来给你惊喜。',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () => context.go('/profile'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFFF3E2),
                              foregroundColor: const Color(0xFF232A4D),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            child: const Text(
                              '看看惊喜包',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        state.species.asset,
                        width: 96,
                        height: 96,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.3),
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
                          'Background 背景',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _bgs[state.background] ?? '蓝调时刻 Blue hour',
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
              _row('Your Privacy Choices', '广告与分析（默认关闭聊天上报）', null),
              _row('记忆与纪念日', '它记住的事、重要日子与惊喜开关', () => context.go('/profile')),
              _section('RESOURCES'),
              _row('Help center', null, null),
              _row('Terms of service', null, null),
              _row('Privacy policy', null, null),
              _row('Cookie policy', null, null),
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
