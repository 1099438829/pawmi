import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/services/ai_services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';

/// 付费订阅套餐页（入口：设置页推广卡 / 会员套餐行）。
///
/// 套餐目录与后端 billing.Plans 一一对应（GET /membership/plans 可拉取，离线用本地目录兜底）；
/// 收银台经 PaymentService 抽象：默认 MockPaymentService（演示收银台）；
/// 正式上线把 paymentServiceProvider 换成调后端 CreateOrder 的实现并轮询订单状态，
/// 支付成功回调（微信/支付宝/Stripe webhook）由后端验签后开通档位。
class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    final current = planByCode(state.memberTier);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF232A4D), Color(0xFF161B33)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GlassCircleButton(
                    icon: Icons.arrow_back_ios_new,
                    onTap: () => context.pop(),
                  ),
                  const Text(
                    '会员套餐',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 46),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.28)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.workspace_premium,
                      color: PawmiColors.gold,
                      size: 34,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '当前：${current.name}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            current.code == 'free'
                                ? '升级解锁积分特典、专属装扮与 AR 滤镜'
                                : '你的会员权益已生效，积分赠送已到账',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ...planTiers.map(
                (plan) => _PlanCard(
                  plan: plan,
                  isCurrent: state.memberTier == plan.code,
                  onUpgrade: () => _showCheckout(context, ref, plan),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '演示收银台：正式版将接入微信支付/支付宝/Stripe（后端 billing.PaymentProvider），支付成功后由服务端回调开通档位。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 11.5,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCheckout(BuildContext context, WidgetRef ref, PlanTier plan) {
    if (plan.priceYuan == 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('免费套餐无需开通')));
      return;
    }
    var method = '微信支付';
    var paying = false;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: PawmiColors.paper,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '开通 ${plan.name}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PawmiColors.ink,
                    ),
                  ),
                  Text(
                    '¥${plan.priceYuan}/月',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PawmiColors.gold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '开通后立即到账 ${plan.pointsBonus} 积分',
                style: const TextStyle(fontSize: 13, color: PawmiColors.muted),
              ),
              const SizedBox(height: 16),
              ...['微信支付', '支付宝', 'Apple Pay'].map(
                (m) => GestureDetector(
                  onTap: () => setSheetState(() => method = m),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: method == m ? PawmiColors.cream : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: method == m
                            ? PawmiColors.gold
                            : PawmiColors.line,
                        width: method == m ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          m == '微信支付' ? '💚' : (m == '支付宝' ? '💙' : '🍎'),
                          style: const TextStyle(fontSize: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            m,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: PawmiColors.ink,
                            ),
                          ),
                        ),
                        Icon(
                          method == m
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: method == m
                              ? PawmiColors.gold
                              : PawmiColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              PawmiCta(
                text: paying ? '支付处理中…' : '确认支付 ¥${plan.priceYuan}',
                onPressed: paying
                    ? null
                    : () async {
                        setSheetState(() => paying = true);
                        final res = await ref
                            .read(paymentServiceProvider)
                            .checkout(plan, method);
                        if (!ctx.mounted) return;
                        if (res.success) {
                          ref.read(appProvider.notifier).buyMembership(plan);
                          Navigator.of(ctx).pop();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${plan.name} 已开通，${plan.pointsBonus} 积分已到账 ⭐',
                                ),
                              ),
                            );
                          }
                        } else {
                          setSheetState(() => paying = false);
                        }
                      },
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final PlanTier plan;
  final bool isCurrent;
  final VoidCallback onUpgrade;
  const _PlanCard({
    required this.plan,
    required this.isCurrent,
    required this.onUpgrade,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: PawmiColors.paper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: plan.highlight ? PawmiColors.gold : Colors.transparent,
          width: plan.highlight ? 2.5 : 0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: PawmiColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      plan.tagline,
                      style: const TextStyle(
                        fontSize: 13,
                        color: PawmiColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (plan.highlight)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: PawmiColors.gold,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    '最受欢迎',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              Text(
                plan.priceYuan == 0 ? '免费' : '¥${plan.priceYuan}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: PawmiColors.ink,
                ),
              ),
              if (plan.priceYuan > 0)
                const Text(
                  '/月',
                  style: TextStyle(fontSize: 12, color: PawmiColors.muted),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...plan.perks.map(
            (perk) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: PawmiColors.gold,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      perk,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF4A4234),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isCurrent ? null : onUpgrade,
              style: FilledButton.styleFrom(
                backgroundColor: isCurrent
                    ? PawmiColors.line
                    : (plan.highlight ? PawmiColors.gold : PawmiColors.ink),
                foregroundColor: isCurrent ? PawmiColors.muted : Colors.white,
                disabledBackgroundColor: PawmiColors.line,
                disabledForegroundColor: PawmiColors.muted,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              child: Text(
                isCurrent ? '当前套餐' : (plan.priceYuan == 0 ? '免费使用中' : '立即开通'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
