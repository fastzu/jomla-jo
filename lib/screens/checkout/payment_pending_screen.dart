import 'dart:async';
import '../../widgets/jomla_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/order.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import 'order_confirmation_screen.dart';

/// Strict payment verification gate for PayTabs Jordan (MEPS) card orders.
/// The order is NEVER confirmed and the cart is NEVER cleared until the backend
/// webhook updates `orders.payment_status` to `'paid'`.
class PaymentPendingScreen extends StatefulWidget {
  final MasterOrderModel order;
  final String paymentUrl;

  const PaymentPendingScreen({
    super.key,
    required this.order,
    required this.paymentUrl,
  });

  @override
  State<PaymentPendingScreen> createState() => _PaymentPendingScreenState();
}

class _PaymentPendingScreenState extends State<PaymentPendingScreen> {
  Timer? _pollTimer;
  bool _checking = false;
  bool _cancelling = false;
  String _paymentStatus = 'pending';

  @override
  void initState() {
    super.initState();
    _paymentStatus = widget.order.paymentStatus;
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _checkPaymentStatus(silent: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _openPaymentGateway() async {
    final uri = Uri.tryParse(widget.paymentUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _checkPaymentStatus({bool silent = false}) async {
    if (_checking || !mounted) return;
    setState(() => _checking = true);
    try {
      final state = context.read<AppState>();
      final fresh = await state.refreshOrderById(widget.order.id);
      if (!mounted) return;

      if (fresh != null) {
        setState(() => _paymentStatus = fresh.paymentStatus);

        if (fresh.paymentStatus == 'paid') {
          _pollTimer?.cancel();
          state.markCardOrderPaidAndClearCart(fresh);
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => OrderConfirmationScreen(order: fresh),
            ),
          );
          return;
        }

        if (fresh.paymentStatus == 'failed' || fresh.status == 'cancelled') {
          _pollTimer?.cancel();
          if (!silent) {
            JomlaToast.show(context, 'لم يكتمل الدفع أو تم رفض العملية من البنك.', type: JomlaToastType.error);
          }
          return;
        }
      }

      if (!silent) {
        JomlaToast.show(context, 'لم يتم تأكيد الدفع بعد. أكمل الدفع في صفحة PayTabs MEPS ثم أعد الفحص.', type: JomlaToastType.warning);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _cancelAndReturn() async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    _pollTimer?.cancel();
    try {
      await context.read<AppState>().cancelUnpaidOrder(widget.order.id);
      if (!mounted) return;
      JomlaToast.show(context, 'تم إلغاء محاولة الدفع غير المكتملة والاحتفاظ بمنتجات السلة.', type: JomlaToastType.info);
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFailed = _paymentStatus == 'failed';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _cancelAndReturn();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('بانتظار تأكيد الدفع الإلكتروني'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'إلغاء الطلب غير المدفوع',
            onPressed: _cancelling ? null : _cancelAndReturn,
          ),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: FadeSlideIn(
                child: JomlaCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            color: isFailed
                                ? JomlaColors.dangerSoft
                                : JomlaColors.warningSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isFailed
                                ? Icons.cancel_rounded
                                : Icons.hourglass_top_rounded,
                            color: isFailed
                                ? JomlaColors.danger
                                : JomlaColors.warning,
                            size: 46,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isFailed
                            ? 'لم يكتمل الدفع الإلكتروني!'
                            : 'بانتظار إتمام وتأكيد الدفع عبر PayTabs MEPS',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isFailed
                            ? 'تم رفض أو إلغاء عملية الدفع من بوابة البنك، ولم يتم تأكيد الطلب. يمكنك العودة للسلة والمحاولة مجدداً.'
                            : 'لن يتم تأكيد طلبك أو إرساله للمستودعات إلا بعد استلام تأكيد الدفع الرسمي من PayTabs MEPS. أكمل الدفع في الصفحة المفتوحة وسيتم نقلك تلقائياً.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: JomlaColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: JomlaColors.background,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            _row('رقم الطلب المعلّق', widget.order.orderNumber),
                            _row(
                              'المبلغ المطلوب',
                              JodFormatter.format(widget.order.totalAmount),
                              bold: true,
                            ),
                            _row(
                              'حالة الدفع الحالية',
                              isFailed
                                  ? 'فشل الدفع / غير مؤكد'
                                  : 'بانتظار الدفع (جاري الفحص التلقائي...)',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (!isFailed) ...[
                        ElevatedButton.icon(
                          onPressed: _openPaymentGateway,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: JomlaColors.oceanBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('فتح صفحة الدفع الآمنة (PayTabs MEPS)'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed:
                              _checking ? null : () => _checkPaymentStatus(),
                          icon: _checking
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded),
                          label: const Text('تحقق من حالة الدفع الآن'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextButton.icon(
                        onPressed: _cancelling ? null : _cancelAndReturn,
                        style: TextButton.styleFrom(
                          foregroundColor: JomlaColors.danger,
                        ),
                        icon: _cancelling
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: JomlaColors.danger,
                                ),
                              )
                            : const Icon(Icons.arrow_back_rounded),
                        label: Text(
                          isFailed
                              ? 'العودة للسلة والمحاولة مجدداً'
                              : 'إلغاء الطلب غير المدفوع والعودة للسلة',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: JomlaColors.textSecondary,
              fontSize: 13,
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                fontSize: bold ? 15.5 : 13,
                color: bold ? JomlaColors.oceanBlue : JomlaColors.navyDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
