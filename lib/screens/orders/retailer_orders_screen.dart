import '../../widgets/jomla_toast.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/cancel_countdown_button.dart';
import '../documents/invoice_preview_screen.dart';

class RetailerOrdersScreen extends StatefulWidget {
  const RetailerOrdersScreen({super.key});

  @override
  State<RetailerOrdersScreen> createState() => _RetailerOrdersScreenState();
}

class _RetailerOrdersScreenState extends State<RetailerOrdersScreen> {
  Color _statusColor(String status) {
    switch (status) {
      case 'delivered':
        return JomlaColors.success;
      case 'shipped':
      case 'processing':
        return JomlaColors.oceanBlue;
      case 'cancelled':
        return JomlaColors.danger;
      default:
        return JomlaColors.warning;
    }
  }

  Future<void> _confirmCancelOrder(MasterOrderModel order) async {
    final isPaidVisa =
        order.paymentMethod == 'card' && order.paymentStatus == 'paid';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'إلغاء الطلب (خلال أول 5 دقائق)',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          isPaidVisa
              ? 'هل أنت متأكد من إلغاء الطلب ${order.orderNumber}؟\n\nسيتم إرجاع الكميات للمستودعات واسترجاع مبلغ الفيزا (${JodFormatter.format(order.totalAmount)}) تلقائياً إلى بطاقتك / حسابك البنكي.'
              : 'هل أنت متأكد من إلغاء الطلب ${order.orderNumber}؟ سيتم إرجاع الكميات للمستودعات فوراً.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: JomlaColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، إلغاء الطلب'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final err =
        await context.read<AppState>().cancelOrderWithin5Min(order.id);
    if (!mounted) return;
    JomlaToast.show(
      context,
      err ??
          (isPaidVisa
              ? 'تم إلغاء الطلب ${order.orderNumber} وإصدار أمر استرجاع مبلغ الفيزا إلى حسابك ✓'
              : 'تم إلغاء الطلب ${order.orderNumber} بنجاح ✓'),
      type: err == null ? JomlaToastType.success : JomlaToastType.error,
    );
  }

  Future<void> _respondToReplacement(SubOrderModel sub, bool accept) async {
    final err = await context.read<AppState>().retailerRespondReplacement(
          subOrderId: sub.id,
          accept: accept,
        );
    if (!mounted) return;
    JomlaToast.show(context, err ??
              (accept
                  ? 'تم قبول المنتج البديل وإعادته للتجهيز ✓'
                  : 'تم رفض البديل وإلغاء الطلب الفرعي.'), type: JomlaToastType.info);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final orders = state.myRetailerOrders;

    if (!state.isLoggedIn) {
      return const Center(
        child: Text('يرجى تسجيل الدخول لعرض سجل الطلبات والفواتير.'),
      );
    }

    if (orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/logo/logo_closed.png', width: 96),
              const SizedBox(height: 12),
              const Text(
                'لا توجد طلبات مسجلة بعد',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'عند إتمام أول طلب جملة ستظهر فواتيرك وحالة كل مستودع هنا.',
                style: TextStyle(color: JomlaColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final order = orders[index];
        final dateStr = DateFormat('yyyy/MM/dd – HH:mm').format(order.createdAt);
        final canCancel = order.canCustomerCancel;
        final pendingReplacements = order.subOrders
            .where((s) => s.replacementStatus == 'pending')
            .toList();

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: JomlaCard(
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
                              order.orderNumber,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                            Text(
                              '$dateStr • ${order.deliveryLabelAr}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: JomlaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(
                        text: order.statusLabelAr,
                        color: _statusColor(order.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: order.subOrders.map((sub) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: sub.status == 'cancelled'
                              ? JomlaColors.dangerSoft
                              : sub.status == 'replacement_offered'
                                  ? JomlaColors.warningSoft
                                  : JomlaColors.iceTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${sub.wholesalerName}: ${sub.statusLabelAr} (${JodFormatter.format(sub.subtotal)})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: JomlaColors.navyDark,
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  // Post-Dated Cheque Status & Counter-Proposal Agreement Card
                  if (order.paymentMethod == 'cheque') ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: order.chequeStatus == 'agreed' ||
                                order.chequeStatus == 'cleared'
                            ? JomlaColors.successSoft
                            : JomlaColors.warningSoft.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: order.chequeStatus == 'agreed' ||
                                  order.chequeStatus == 'cleared'
                              ? JomlaColors.success
                              : JomlaColors.warning,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.fact_check_rounded,
                                  color: JomlaColors.navyDark, size: 19),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'اتفاق الشيك: ${order.chequeStatusLabelAr}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: JomlaColors.navyDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'البنك: ${order.chequeBankName ?? "-"}'
                            '${order.chequeDueDate != null ? " • تاريخ الاستحقاق: ${DateFormat('yyyy-MM-dd').format(order.chequeDueDate!)}" : ""}'
                            '${order.chequeNumber != null ? " • رقم الشيك: ${order.chequeNumber}" : ""}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          if (order.chequeStatus == 'counter_proposed' &&
                              order.chequeCounterDueDate != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              '📅 اقترح التاجر تعديل تاريخ استحقاق الشيك إلى: ${DateFormat('yyyy-MM-dd').format(order.chequeCounterDueDate!)}\n${order.chequeCounterNote ?? ""}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final err = await state
                                        .retailerRespondChequeCounter(
                                      orderId: order.id,
                                      accept: true,
                                    );
                                    if (!context.mounted) return;
                                    if (err == null) {
                                      JomlaToast.success(context,
                                          'تم الاتفاق على تاريخ الشيك الجديد وبدأ التجهيز ✓');
                                    } else {
                                      JomlaToast.error(context, err);
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: JomlaColors.success,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.check_rounded,
                                      size: 17),
                                  label: const Text('أوافق على التاريخ الجديد'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final err = await state
                                        .retailerRespondChequeCounter(
                                      orderId: order.id,
                                      accept: false,
                                    );
                                    if (!context.mounted) return;
                                    if (err == null) {
                                      JomlaToast.warning(context,
                                          'تم إلغاء الطلب لعدم الاتفاق على تاريخ الشيك.');
                                    } else {
                                      JomlaToast.error(context, err);
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: JomlaColors.danger,
                                  ),
                                  icon:
                                      const Icon(Icons.close_rounded, size: 17),
                                  label: const Text('رفض وإلغاء الطلب'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  // Replacement offers from wholesalers awaiting customer decision
                  for (final rep in pendingReplacements) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: JomlaColors.warningSoft.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: JomlaColors.warning),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.swap_horiz_rounded,
                                  color: JomlaColors.warning),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'عرض منتج بديل من ${rep.wholesalerName}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: JomlaColors.navyDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'البديل المقترح: ${rep.replacementProductTitle ?? "منتج بديل"}\n${rep.replacementNote ?? ""}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () =>
                                    _respondToReplacement(rep, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: JomlaColors.success,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.check_rounded, size: 17),
                                label: const Text('قبول المنتج البديل'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _respondToReplacement(rep, false),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: JomlaColors.danger,
                                ),
                                icon: const Icon(Icons.close_rounded, size: 17),
                                label: const Text('رفض وإلغاء الصنف'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Live Driver Tracking Info Banner (when driver picked up the shipment)
                  if (order.driverName != null &&
                      order.driverName!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: JomlaColors.iceTint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: JomlaColors.oceanBlue.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.local_shipping_rounded,
                              color: JomlaColors.oceanBlue, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'السائق: ${order.driverName}'
                              '${order.driverPhone != null && order.driverPhone!.isNotEmpty ? " (${order.driverPhone})" : ""}'
                              '${order.hasLiveDriverLocation ? " • يتم تحديث الموقع مباشرة" : ""}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                          ),
                          if (order.driverGoogleMapsUrl != null)
                            TextButton.icon(
                              onPressed: () => launchUrl(
                                Uri.parse(order.driverGoogleMapsUrl!),
                                mode: LaunchMode.externalApplication,
                              ),
                              icon: const Icon(Icons.my_location_rounded,
                                  size: 16),
                              label: const Text('موقع الشاحنة'),
                            ),
                        ],
                      ),
                    ),
                  ],

                  // 5-Minute Customer Cancellation Banner (self-ticking countdown, zero screen lag)
                  if (canCancel) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: JomlaColors.dangerSoft.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            order.paymentMethod == 'card' &&
                                    order.paymentStatus == 'paid'
                                ? 'إلغاء مجاني خلال أول 5 دقائق مع استرجاع فوري لمبلغ الفيزا'
                                : 'يمكنك إلغاء الطلب مجاناً خلال أول 5 دقائق فقط',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: JomlaColors.danger,
                            ),
                          ),
                          LiveCancelCountdownButton(
                            createdAt: order.createdAt,
                            isCancelAllowedStatus: order.status == 'pending',
                            onPressed: () => _confirmCancelOrder(order),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${order.paymentLabelAr} • ${order.paymentStatusLabelAr}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: JomlaColors.textSecondary,
                              ),
                            ),
                            Text(
                              'الإجمالي: ${JodFormatter.format(order.totalAmount)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: JomlaColors.oceanBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (order.effectiveGoogleMapsUrl != null) ...[
                        IconButton.outlined(
                          tooltip: 'موقع المحل على Google Maps',
                          onPressed: () => launchUrl(
                            Uri.parse(order.effectiveGoogleMapsUrl!),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.map_rounded, size: 18),
                        ),
                        const SizedBox(width: 6),
                      ],
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  InvoicePreviewScreen(order: order),
                            ),
                          );
                        },
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: const Text('الفاتورة PDF'),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: JomlaColors.whatsapp,
                          foregroundColor: Colors.white,
                        ),
                        tooltip: 'إرسال نسخة الطلب عبر واتساب',
                        onPressed: () {
                          WhatsAppHelper.sendRetailerOrderCopy(
                            phone: order.retailerPhone,
                            orderNumber: order.orderNumber,
                            businessName: order.retailerBusinessName,
                            totalAmount: order.totalAmount,
                            paymentMethodLabel: order.paymentLabelAr,
                            deliveryLabel: order.deliveryLabelAr,
                            merchantCount: order.subOrders.length,
                          );
                        },
                        icon: const Icon(Icons.chat_rounded, size: 19),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
