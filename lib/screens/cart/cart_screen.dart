import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/cart_item.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/price_gate_badge.dart';
import '../auth/auth_screen.dart';
import '../checkout/checkout_screen.dart';

class CartScreen extends StatelessWidget {
  final VoidCallback onBrowseStore;

  const CartScreen({super.key, required this.onBrowseStore});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final groups = state.cartGroups;

    if (!state.canViewPrices) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/logo/logo_closed.png', width: 100),
                const SizedBox(height: 16),
                PriceGateBadge(
                  isLoggedIn: state.isLoggedIn,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          AuthScreen(initialRegister: !state.isLoggedIn),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (groups.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/logo/logo_open.png', width: 110),
              const SizedBox(height: 14),
              const Text(
                'سلة الجملة فارغة حالياً',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: JomlaColors.navyDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'تصفح المستودعات وأضف البضائع وسنقوم بتقسيم السلة تلقائياً لكل تاجر جملة.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: JomlaColors.textSecondary,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: onBrowseStore,
                icon: const Icon(Icons.storefront_rounded),
                label: const Text('تصفح مستودعات الجملة'),
              ),
            ],
          ),
        ),
      );
    }

    final blockedCount = groups.where((g) => !g.meetsMinimumOrder).length;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'السلة الذكية المقسّمة (${groups.length} مستودع)',
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'إجمالي الوحدات: ${state.cartItemCount} وحدة تعبئة',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: JomlaColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: state.clearCart,
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: JomlaColors.danger, size: 18),
                            label: const Text(
                              'إفراغ السلة',
                              style: TextStyle(color: JomlaColors.danger),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ...groups.map(
                        (group) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _WholesalerGroupCard(group: group),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Sticky Checkout Bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          decoration: BoxDecoration(
            color: JomlaColors.surface,
            border: const Border(top: BorderSide(color: JomlaColors.border)),
            boxShadow: [
              BoxShadow(
                color: JomlaColors.navyDark.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (blockedCount > 0)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: JomlaColors.warningSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: JomlaColors.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded,
                              color: Color(0xFFB45309), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'يجب استيفاء الحد الأدنى للطلب لدى جميع التجار ($blockedCount تاجر لم يكتمل الحد الأدنى له بعد) قبل إتمام الطلب.',
                              style: const TextStyle(
                                color: Color(0xFF92400E),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'المجموع الفرعي للبضاعة',
                              style: TextStyle(
                                fontSize: 12,
                                color: JomlaColors.textSecondary,
                              ),
                            ),
                            Text(
                              JodFormatter.format(state.cartSubtotal),
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: state.canProceedToCheckout
                              ? () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const CheckoutScreen(),
                                    ),
                                  );
                                }
                              : null,
                          icon: const Icon(Icons.shopping_bag_outlined),
                          label: const Text('متابعة لإتمام الطلب'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WholesalerGroupCard extends StatelessWidget {
  final WholesalerCartGroup group;

  const _WholesalerGroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final met = group.meetsMinimumOrder;

    return JomlaCard(
      padding: const EdgeInsets.all(16),
      border: Border.all(
        color: met
            ? JomlaColors.success.withValues(alpha: 0.45)
            : JomlaColors.warning.withValues(alpha: 0.55),
        width: 1.4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Merchant Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: JomlaColors.iceTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.warehouse_rounded,
                    color: JomlaColors.oceanBlue, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.wholesalerName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${group.wholesalerCity} • الحد الأدنى: ${JodFormatter.format(group.minOrderAmount)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: JomlaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    JodFormatter.format(group.subtotal),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: JomlaColors.oceanBlue,
                    ),
                  ),
                  StatusPill(
                    text: met ? 'مستوفٍ للحد الأدنى ✓' : 'أقل من الحد الأدنى',
                    color: met ? JomlaColors.success : JomlaColors.warning,
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Minimum Order Threshold Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: group.progressRatio),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: JomlaColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    met ? JomlaColors.success : JomlaColors.warning,
                  ),
                );
              },
            ),
          ),

          if (!met) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: JomlaColors.warningSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFB45309), size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'أضف بضاعة بقيمة ${JodFormatter.format(group.remainingForMinOrder)} إضافية من هذا التاجر لإتمام الطلب منه',
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 22),

          // Items inside this merchant group
          ...group.items.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  NetworkProductImage(
                    url: item.product.images.isNotEmpty
                        ? item.product.images.first
                        : null,
                    width: 60,
                    height: 60,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.product.unitType} • ${JodFormatter.format(item.product.pricePerUnit)} (الخطوة: ${item.product.moq})',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: JomlaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        JodFormatter.format(item.lineTotal),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                state.decrementCartItem(item.product.id),
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 20, color: JomlaColors.oceanBlue),
                          ),
                          Text(
                            '${item.quantity}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                state.incrementCartItem(item.product.id),
                            icon: const Icon(Icons.add_circle_outline,
                                size: 20, color: JomlaColors.oceanBlue),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
