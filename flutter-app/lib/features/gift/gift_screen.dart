import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';

/// 节日惊喜礼物页（docs/04）：礼物特效 + 按人设生成的祝福台词。
/// 数据来源 GET /gifts/today；无后端时按当前人设模板兜底演示一条生日祝福。
class GiftScreen extends ConsumerWidget {
  const GiftScreen({super.key});

  String _blessing(String personaCode) {
    switch (personaCode) {
      case 'cat_cool':
        return '生日快乐。我特意留了一块蛋糕，草莓的。……以后，也让我在吧。';
      case 'dog_lively':
        return '主人主人！生日快乐！！蛋糕蛋糕！这是我摇着尾巴跑去给你拿的，最甜的那一块归你！以后每年都要陪你过哦！';
      case 'rabbit_calm':
        return '生日快乐呀……这块蛋糕和这朵小花，都是我慢慢为你准备的。愿你今天心里暖暖的，我会一直在这里陪着你。';
      case 'hamster_foodie':
        return '唔……生日快乐！这块蛋糕我看了好久，是草莓味的，特别认真地给你拿来啦！主人尝一口好不好吃？';
      default:
        return '主人！生日快乐呀！蛋糕是我特意给你留的，草莓味的哦——以后每个生日，我都会在你身边，好不好？';
    }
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
            colors: [Color(0xFFFFE9D6), Color(0xFFF6C9D4), Color(0xFFC9A8D8)],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0.32,
                child: Image.asset(
                  state.species.asset,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.3),
                ),
              ),
            ),
            // 简易五彩纸屑（正式版由 Lottie/序列帧特效替换，asset_code 由后端下发）
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(14, (i) {
                  const colors = [
                    Color(0xFFE86A92),
                    Color(0xFFD98A2B),
                    Color(0xFF3D63DD),
                    Color(0xFF7FB069),
                  ];
                  return Transform.rotate(
                    angle: (i % 5) * 0.4,
                    child: Container(
                      width: 9,
                      height: 14,
                      decoration: BoxDecoration(
                        color: colors[i % 4],
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  );
                }),
              ),
            ),
            SafeArea(
              child: Column(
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: PawmiColors.cream,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            '🎂 生日惊喜 · 已消耗 300 积分',
                            style: TextStyle(
                              color: PawmiColors.ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 44),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  const Text('🎂', style: TextStyle(fontSize: 104)),
                  const SizedBox(height: 8),
                  Text(
                    '生日快乐，${state.ownerNickname}！',
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      color: PawmiColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '12月25日 · ${state.petName} 为你准备的',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF8A5A6B),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(24, 22, 24, 0),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 18,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _blessing(state.personaCode),
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.75,
                            color: Color(0xFF4A3B47),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '—— ${state.petName}（${state.persona.name}）',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFB08968),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              ref.read(appProvider.notifier).addPoints(1);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('谢谢 ${state.petName}！+1 互动积分'),
                                ),
                              );
                              context.go('/home');
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: PawmiColors.ink,
                              foregroundColor: PawmiColors.cream,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            child: Text(
                              '谢谢 ${state.petName} 🐾',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.go('/profile'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: PawmiColors.paper,
                              foregroundColor: PawmiColors.ink,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            child: const Text(
                              '收入礼物盒',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 24),
                    child: Text(
                      '积分特典 · 生日 300 / 纪念日 200 / 节假日 150（档案页一键开启）',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8A5A6B)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
