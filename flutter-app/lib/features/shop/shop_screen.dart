import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';

/// 宠物商店：积分兑换服饰/头饰/项圈/背景/小道具 + 节日限定（上架窗口由后端控制）。
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});
  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  String _cat = 'all';
  static const _cats = <String, String>{
    'all': '全部',
    'outfit': '服装',
    'headwear': '头饰',
    'background': '背景',
    'limited': '🎁节日限定',
  };

  void _buy(ShopItemData item) {
    final ok = ref.read(appProvider.notifier).buyItem(item);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '兑换成功：「${item.name}」已加入背包，去换装间穿上吧'
              : '积分还差 ${item.price - ref.read(appProvider).points} 分，先去聊聊天或做任务赚积分吧',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    if (ok) {
      ref.read(appProvider.notifier).wearItem(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final items = shopCatalog
        .where(
          (i) =>
              _cat == 'all' ||
              i.category == _cat ||
              (_cat == 'limited' && i.limited),
        )
        .toList();
    return Scaffold(
      backgroundColor: const Color(0xFFFBF3E4),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: PawmiColors.line),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                      onPressed: () => context.go('/home'),
                    ),
                  ),
                  const Text(
                    '宠物商店',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: PawmiColors.ink,
                    ),
                  ),
                  PointsPill(points: state.points),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [PawmiColors.blueHour, Color(0xFF7A4FD0)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '🎄 圣诞限定 · 圣诞帽',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          '12月26日下架 · 800 积分（后台定时上下架）',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                    ElevatedButton(
                      onPressed: state.ownedIds.contains(3)
                          ? null
                          : () => _buy(shopCatalog[2]),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PawmiColors.cream,
                        foregroundColor: PawmiColors.ink,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      child: Text(
                        state.ownedIds.contains(3) ? '已拥有' : '兑换',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 4,
                ),
                children: _cats.entries.map((e) {
                  final on = _cat == e.key;
                  return GestureDetector(
                    onTap: () => setState(() => _cat = e.key),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: on ? PawmiColors.ink : Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: on ? PawmiColors.ink : PawmiColors.line,
                        ),
                      ),
                      child: Text(
                        e.value,
                        style: TextStyle(
                          color: on
                              ? PawmiColors.cream
                              : const Color(0xFF8A7B63),
                          fontSize: 13.5,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.82,
                ),
                itemCount: items.length,
                itemBuilder: (_, idx) {
                  final item = items[idx];
                  final owned = state.ownedIds.contains(item.id);
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFEF9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFEFE4CC)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          height: 76,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFFDF0DA), Color(0xFFF6E3C8)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Center(
                            child: Text(
                              item.emoji,
                              style: const TextStyle(fontSize: 44),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: PawmiColors.ink,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.limited ? '🎄 节日限定' : item.category} · ⭐ ${item.price} 积分',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFFA08C66),
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: owned ? null : () => _buy(item),
                            style: FilledButton.styleFrom(
                              backgroundColor: owned
                                  ? const Color(0xFFF0E4C8)
                                  : PawmiColors.ink,
                              foregroundColor: owned
                                  ? const Color(0xFF8A7B63)
                                  : PawmiColors.cream,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: Text(
                              owned ? '已拥有' : '兑换',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, 16),
              child: Text(
                '积分怎么赚？每日登录 +20 · 聊天每轮 +2 · 点宠物互动 +1 · 今日心情 +10。做任务或多陪它聊聊，就能攒下装扮与生日惊喜包。',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFFA08C66),
                  height: 1.6,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
