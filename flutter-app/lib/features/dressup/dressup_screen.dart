import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';
import '../../shared/widgets/pet_3d_view.dart';

/// 换装间 —— 对标截图4：底部横向卡片轨道，选中白框高亮，点按实时预览。
/// 槽位（headwear/outfit/collar/prop/background）与 Go shop_items.slot、GLB manifest 锚点一一对应。
class DressUpScreen extends ConsumerStatefulWidget {
  const DressUpScreen({super.key});
  @override
  ConsumerState<DressUpScreen> createState() => _DressUpScreenState();
}

class _DressUpScreenState extends ConsumerState<DressUpScreen> {
  String _slot = 'headwear';
  static const _slots = <String, String>{
    'headwear': '头饰',
    'outfit': '服装',
    'collar': '项圈',
    'prop': '小道具',
    'background': '背景',
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final items = shopCatalog
        .where((i) => i.slot == _slot || (i.limited && _slot == 'headwear'))
        .toList();
    final wornEmoji = state.outfitEmoji[_slot];

    return Scaffold(
      body: PetBackdrop(
        speciesCode: state.speciesCode,
        background: state.background,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        Pet3DView(speciesCode: state.speciesCode),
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
              const Padding(
                padding: EdgeInsets.fromLTRB(26, 16, 26, 0),
                child: Text(
                  '换装间',
                  style: TextStyle(
                    color: PawmiColors.paper,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 10)],
                  ),
                ),
              ),
              // 当前穿戴的单品以大号 emoji 浮层示意（正式版为 GLB 子模型显隐）
              Expanded(
                child: Stack(
                  children: [
                    if (wornEmoji != null)
                      Positioned(
                        top: _slot == 'headwear' ? 30 : 80,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Text(
                            wornEmoji,
                            style: const TextStyle(fontSize: 54),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: _slots.entries.map((e) {
                    final on = _slot == e.key;
                    return GestureDetector(
                      onTap: () => setState(() => _slot = e.key),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: on
                              ? PawmiColors.cream
                              : Colors.black.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.35),
                          ),
                        ),
                        child: Text(
                          e.value,
                          style: TextStyle(
                            color: on ? PawmiColors.ink : Colors.white,
                            fontWeight: on ? FontWeight.w800 : FontWeight.w400,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              SizedBox(
                height: 148,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                  itemCount: items.length,
                  itemBuilder: (_, idx) {
                    final item = items[idx];
                    final owned = state.ownedIds.contains(item.id);
                    final worn = state.outfitName[item.slot] == item.name;
                    return GestureDetector(
                      onTap: () {
                        if (!owned) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '先去商店用 ${item.price} 积分兑换「${item.name}」',
                              ),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                          context.go('/shop');
                          return;
                        }
                        ref.read(appProvider.notifier).wearItem(item);
                      },
                      child: Container(
                        width: 118,
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 8,
                        ),
                        decoration: BoxDecoration(
                          color: PawmiColors.paper,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: worn
                                ? PawmiColors.cream
                                : (owned
                                      ? const Color(0xFFFFD98A)
                                      : Colors.transparent),
                            width: 3,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 10,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              item.emoji,
                              style: const TextStyle(fontSize: 40),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: PawmiColors.ink,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              owned ? '已拥有' : '⭐ ${item.price}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: owned
                                    ? PawmiColors.muted
                                    : PawmiColors.gold,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 2, 22, 24),
                child: PawmiCta(
                  text: '穿好了，回主页  >',
                  onPressed: () => context.go('/home'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
