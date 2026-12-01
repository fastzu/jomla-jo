import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../services/pdf_service.dart';

class InvoicePreviewScreen extends StatelessWidget {
  final MasterOrderModel order;

  const InvoicePreviewScreen({super.key, required this.order});

  Future<void> _printPdf(BuildContext context) async {
    await Printing.layoutPdf(
      name: 'Jomla_Invoice_${order.orderNumber}.pdf',
      onLayout: (_) => PdfService.buildRetailerInvoicePdf(order),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('yyyy/MM/dd — HH:mm').format(order.createdAt);

    return Scaffold(
      appBar: AppBar(
        title: Text('فاتورة الطلب ${order.orderNumber}'),
        actions: [
          IconButton(
            tooltip: 'إرسال نسخة عبر واتساب',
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
            icon: const Icon(Icons.chat_rounded, color: JomlaColors.whatsapp),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ElevatedButton.icon(
              onPressed: () => _printPdf(context),
              icon: const Icon(Icons.print_rounded, size: 18),
              label: const Text('طباعة / PDF'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 760),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black87, width: 1.3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Crisp A4 Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Image.asset('assets/logo/logo_open.png',
                                  width: 38),
                              const SizedBox(width: 8),
                              Image.asset('assets/logo/wordmark.png',
                                  width: 105),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'فاتورة طلب جملة رسمية — Jomla.jo',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text('رقم الطلب: ${order.orderNumber}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text('التاريخ: $dateStr',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  color: JomlaColors.textSecondary)),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        QrImageView(
                          data: 'https://jomla.jo/orders/${order.orderNumber}',
                          version: QrVersions.auto,
                          size: 78,
                        ),
                        const Text(
                          'QR لتتبع الطلب',
                          style: TextStyle(fontSize: 10.5),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(color: Colors.black87, height: 24, thickness: 1.2),

                // Retailer & Shipping info
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.black54),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    children: [
                      _metaItem('المحل', order.retailerBusinessName),
                      _metaItem('المسؤول', order.retailerName),
                      _metaItem('الهاتف', order.retailerPhone),
                      _metaItem('المحافظة', order.shippingCity ?? 'عمّان'),
                      _metaItem('الاستلام', order.deliveryLabelAr),
                      _metaItem('الدفع', order.paymentLabelAr),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Grouped by merchant
                ...order.subOrders.map(
                  (sub) => Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black54),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          color: Colors.grey.shade200,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'التاجر: ${sub.wholesalerName} (${sub.shortCode})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                              Text(
                                JodFormatter.format(sub.subtotal),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                        ...sub.items.map(
                          (item) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(color: Colors.grey.shade300),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    item.productTitle,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    item.unitType,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    '×${item.quantity}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    JodFormatter.format(item.lineTotal),
                                    textAlign: TextAlign.left,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Grand Totals
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 280,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black87, width: 1.4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _totalRow('مجموع البضاعة',
                            JodFormatter.format(order.goodsSubtotal)),
                        _totalRow('أجرة التوصيل',
                            JodFormatter.format(order.shippingFee)),
                        const Divider(color: Colors.black87),
                        _totalRow(
                          'الإجمالي الكلي',
                          JodFormatter.format(order.totalAmount),
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaItem(String label, String value) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String val, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
              fontSize: bold ? 15 : 13,
            ),
          ),
          Text(
            val,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              fontSize: bold ? 16 : 13.5,
            ),
          ),
        ],
      ),
    );
  }
}
