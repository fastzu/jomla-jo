import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/jod_formatter.dart';
import '../models/order.dart';

/// Dynamic-Island-inspired live order progress tracker shown at the top of Home
/// whenever the customer has one or more active orders (`pending` -> `processing` -> `shipped`).
class ActiveOrderTrackerBanner extends StatefulWidget {
  final List<MasterOrderModel> orders;
  final VoidCallback? onOpenOrders;

  const ActiveOrderTrackerBanner({
    super.key,
    required this.orders,
    this.onOpenOrders,
  });

  @override
  State<ActiveOrderTrackerBanner> createState() =>
      _ActiveOrderTrackerBannerState();
}

class _ActiveOrderTrackerBannerState extends State<ActiveOrderTrackerBanner> {
  int _selectedIdx = 0;

  static const _steps = [
    (label: 'تم الاستلام', icon: Icons.receipt_long_rounded),
    (label: 'قيد التجهيز', icon: Icons.inventory_2_rounded),
    (label: 'تم الشحن', icon: Icons.local_shipping_rounded),
    (label: 'تم التسليم', icon: Icons.check_circle_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    if (widget.orders.isEmpty) return const SizedBox.shrink();

    final safeIdx = _selectedIdx.clamp(0, widget.orders.length - 1);
    final order = widget.orders[safeIdx];
    final stepIdx = order.progressStepIndex;
    final pct = order.progressPercent;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0A1628), JomlaColors.navyDark],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: JomlaColors.skyBlue.withValues(alpha: 0.38),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: JomlaColors.navyDark.withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dynamic Island compact status pill header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: JomlaColors.oceanBlue.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: JomlaColors.skyBlue.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.sensors_rounded,
                        size: 14,
                        color: JomlaColors.skyBlue,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'تتبع مباشر • $pct%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'طلب #${order.orderNumber} — ${order.statusLabelAr}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                if (widget.onOpenOrders != null)
                  TextButton(
                    onPressed: widget.onOpenOrders,
                    style: TextButton.styleFrom(
                      foregroundColor: JomlaColors.skyBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text(
                      'التفاصيل',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 10),

            // Animated linear progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: pct / 100.0),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (_, val, _) => LinearProgressIndicator(
                  value: val,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    JomlaColors.skyBlue,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // 4-Stage Milestone Stepper
            Row(
              children: List.generate(_steps.length, (i) {
                final done = i <= stepIdx;
                final current = i == stepIdx;
                final step = _steps[i];
                return Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done
                              ? (current
                                  ? JomlaColors.skyBlue
                                  : JomlaColors.success)
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                        child: Icon(
                          step.icon,
                          size: 14,
                          color: done
                              ? (current ? JomlaColors.navyDark : Colors.white)
                              : Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              current ? FontWeight.w900 : FontWeight.w600,
                          color: done
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),

            const SizedBox(height: 8),

            // Compact meta line (payment / cheque status + total + multi-order switcher)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${order.paymentStatusLabelAr} • الإجمالي: ${JodFormatter.format(order.totalAmount)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (widget.orders.length > 1) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => setState(() {
                      _selectedIdx = (safeIdx + 1) % widget.orders.length;
                    }),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'طلب ${safeIdx + 1} من ${widget.orders.length} ⇄',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
