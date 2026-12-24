import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';

/// 宠物档案 + 我的记忆 + 纪念日与节日惊喜开关。
/// 惊喜开关即 docs/04 的 festival_subscriptions：开启后到点自动扣积分生成礼物。
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _birthdayOn = true;
  bool _annivOn = true;
  bool _holidayOn = true;

  Widget _memRow(String text, {VoidCallback? onDelete}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEF9),
        border: Border.all(color: const Color(0xFFEFE4CC)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13.5, color: PawmiColors.ink),
            ),
          ),
          if (onDelete != null)
            GestureDetector(
              onTap: onDelete,
              child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFF6E3C8),
                ),
                child: const Center(
                  child: Text(
                    '×',
                    style: TextStyle(color: Color(0xFF8A7B63), fontSize: 15),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _switchRow(
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEF9),
        border: Border.all(color: const Color(0xFFEFE4CC)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: PawmiColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 12,
                    color: PawmiColors.muted,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: PawmiColors.ink,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final headwear = state.outfitName['headwear'] ?? '无';
    return Scaffold(
      body: Stack(
        children: [
          // 上半宠物背景，下半档案白卡（与原型一致）
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 330,
            child: Image.asset(
              state.species.asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.3),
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
                        icon: Icons.arrow_back_ios_new,
                        onTap: () => context.go('/home'),
                      ),
                      PointsPill(points: state.points),
                    ],
                  ),
                ),
                const Spacer(),
                Expanded(
                  flex: 2,
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: PawmiColors.paper,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(PawmiRadius.sheet),
                      ),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                      children: [
                        Row(
                          children: [
                            ClipOval(
                              child: Image.asset(
                                state.species.asset,
                                width: 66,
                                height: 66,
                                fit: BoxFit.cover,
                                alignment: const Alignment(0, -0.35),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${state.petName} · ${state.species.name}',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: PawmiColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${state.persona.name} · 已陪伴 128 天',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF8A7B63),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _stat('128', '陪伴天数'),
                            _stat('${state.interactCount}', '互动次数'),
                            _stat('${state.chatCount}', '聊天轮次'),
                            _stat(headwear, '当前穿搭'),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Row(
                          children: [
                            Expanded(
                              child: _actionBtn(
                                '👗 去换装',
                                PawmiColors.ink,
                                PawmiColors.cream,
                                () => context.go('/dressup'),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: _actionBtn(
                                '🛍️ 商店',
                                PawmiColors.cream,
                                PawmiColors.ink,
                                () => context.go('/shop'),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: _actionBtn(
                                '🎂 预览生日惊喜',
                                PawmiColors.gold,
                                Colors.white,
                                () => context.go('/gift'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          '📅 重要日子（到日子它会自动送惊喜）',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: PawmiColors.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _switchRow(
                          '🎂 我的生日',
                          '12月25日 · 惊喜包 300 积分',
                          _birthdayOn,
                          (v) => setState(() => _birthdayOn = v),
                        ),
                        _switchRow(
                          '🐾 领养纪念日',
                          '08月14日 · 惊喜包 200 积分',
                          _annivOn,
                          (v) => setState(() => _annivOn = v),
                        ),
                        _switchRow(
                          '🎐 法定节假日',
                          '春节/元旦/圣诞等 · 每包 150 积分',
                          _holidayOn,
                          (v) => setState(() => _holidayOn = v),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '🧠 它记住的关于你（点 × 可删除）',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: PawmiColors.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...state.memories.map(
                          (m) => _memRow(
                            m.text,
                            onDelete: () {
                              ref.read(appProvider.notifier).deleteMemory(m.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('已忘记这条记忆，它不会再提起啦'),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '⭐ 积分流水',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: PawmiColors.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _memRow('聊天互动 +2'),
                        _memRow('每日登录 +20'),
                        _memRow('兑换装扮 −150'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFBF3E4),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: PawmiColors.ink,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Color(0xFFA08C66)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionBtn(String text, Color bg, Color fg, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
          border: bg == PawmiColors.cream
              ? Border.all(color: PawmiColors.line)
              : null,
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
