import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../widgets/animated_containers.dart';
import '../documents/invoice_preview_screen.dart';

class OrderConfirmationScreen extends StatelessWidget {
  final MasterOrderModel order;

  const OrderConfirmationScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final isCliqPending =
        order.paymentMethod == 'cliq' && order.paymentStatus != 'paid';
    final isChequePending = order.paymentMethod == 'cheque' &&
        order.chequeStatus != 'agreed' &&
        order.chequeStatus != 'cleared';
    final isPendingBanner = isCliqPending || isChequePending;
    final isCardPaid =
        order.paymentMethod == 'card' && order.paymentStatus == 'paid';
    final mapsUrl = order.effectiveGoogleMapsUrl;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isChequePending
              ? 'بانتظار موافقة التاجر على الشيك'
              : isCliqPending
                  ? 'بانتظار مراجعة إيصال كليك'
                  : 'تم تأكيد الطلب بنجاح',
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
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
                          color: isPendingBanner
                              ? JomlaColors.warningSoft
                              : JomlaColors.successSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isPendingBanner
                              ? Icons.hourglass_top_rounded
                              : Icons.check_circle_rounded,
                          color: isPendingBanner
                              ? JomlaColors.warning
                              : JomlaColors.success,
                          size: 50,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isChequePending
                          ? 'تم إرسال عرض الشيك — بانتظار موافقة التاجر'
                          : isCliqPending
                              ? 'تم إرسال الطلب — بانتظار تأكيد إيصال كليك (CliQ)'
                              : isCardPaid
                                  ? 'تم تأكيد الدفع الإلكتروني وتأكيد طلب الجملة بنجاح!'
                                  : 'تم استلام طلب الجملة وتقسيمه للمستودعات!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: JomlaColors.navyDark,
                      ),
                    ),
                    if (isPendingBanner) ...[
                      const SizedBox(height: 6),
                      Text(
                        isChequePending
                            ? 'سيقوم التاجر بمراجعة تفاصيل الشيك وتاريخ استحقاقه والموافقة أو اقتراح تاريخ بديل؛ وسيصلك إشعار فوري على هاتفك.'
                            : 'سيتم تأكيد الطلب نهائياً وبدء التجهيز فور مراجعة إيصال التحويل البنكي من الإدارة.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: JomlaColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'رقم الطلب المرجعي: ${order.orderNumber}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: JomlaColors.oceanBlue,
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
                          _infoRow('المحل', order.retailerBusinessName),
                          _infoRow('طريقة الاستلام', order.deliveryLabelAr),
                          _infoRow('المحافظة', order.shippingCity ?? 'عمّان'),
                          _infoRow('طريقة الدفع', order.paymentLabelAr),
                          _infoRow('حالة الدفع', order.paymentStatusLabelAr),
                          _infoRow('عدد الطلبات الفرعية',
                              '${order.subOrders.length} مستودع'),
                          const Divider(),
                          _infoRow(
                            'الإجمالي الكلي',
                            JodFormatter.format(order.totalAmount),
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                    if (mapsUrl != null) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => launchUrl(
                          Uri.parse(mapsUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.map_rounded, size: 18),
                        label: const Text('فتح موقع المحل على خرائط Google'),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Sub-orders summary
                    const Text(
                      'الطلبات الفرعية المُرسلة للتجار:',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...order.subOrders.map(
                      (sub) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: JomlaColors.iceTint.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warehouse_rounded,
                                color: JomlaColors.oceanBlue, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sub.wholesalerName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    '${sub.shortCode} • ${sub.items.length} أصناف',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: JomlaColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              JodFormatter.format(sub.subtotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Phase 4: Invoice PDF & WhatsApp Copy Actions
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => InvoicePreviewScreen(order: order),
                          ),
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_rounded),
                      label: const Text('عرض / طباعة الفاتورة الرسمية (PDF)'),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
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
                      style: ElevatedButton.styleFrom(
                        backgroundColor: JomlaColors.whatsapp,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.chat_rounded),
                      label: const Text('إرسال نسخة الطلب عبر واتساب'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('العودة للرئيسية'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String k, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            k,
            style: const TextStyle(
              color: JomlaColors.textSecondary,
              fontSize: 13,
            ),
          ),
          Text(
            v,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              fontSize: bold ? 16 : 13,
              color: bold ? JomlaColors.oceanBlue : JomlaColors.navyDark,
            ),
          ),
        ],
      ),
    );
  }
}
