import 'package:material_ui/material_ui.dart';
import '../../widgets/jomla_toast.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../services/pdf_service.dart';

/// Warehouse Packing Slip (بوليصة تجهيز المستودع) — strictly excludes financial commission details.
class PackingSlipPreviewScreen extends StatefulWidget {
  final SubOrderModel subOrder;

  const PackingSlipPreviewScreen({super.key, required this.subOrder});

  @override
  State<PackingSlipPreviewScreen> createState() =>
      _PackingSlipPreviewScreenState();
}

class _PackingSlipPreviewScreenState extends State<PackingSlipPreviewScreen> {
  final Set<String> _checkedItems = {};

  Future<void> _printPdf() async {
    await Printing.layoutPdf(
      name: 'Jomla_PackingSlip_${widget.subOrder.shortCode}.pdf',
      onLayout: (_) => PdfService.buildWarehousePackingSlipPdf(widget.subOrder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = widget.subOrder;
    final isPickup = sub.deliveryMethod == 'pickup';

    return Scaffold(
      appBar: AppBar(
        title: Text('بوليصة التجهيز ${sub.shortCode}'),
        actions: [
          IconButton(
            tooltip: 'إشعار الزبون بالتجهيز عبر واتساب',
            onPressed: () async {
              if (sub.retailerPhone.trim().isEmpty) {
                JomlaToast.show(context, 'رقم هاتف الزبون غير مسجّل على هذا الطلب.', type: JomlaToastType.warning);
                return;
              }
              await WhatsAppHelper.sendSubOrderStatusNotification(
                phone: sub.retailerPhone,
                subOrderId: sub.id,
                wholesalerName: sub.wholesalerName,
                statusLabel: sub.statusLabelAr,
                deliveryMethod: sub.deliveryMethod,
                city: sub.shippingCity,
                retailerName: sub.retailerName,
                parentOrderNumber: sub.parentOrderNumber,
              );
            },
            icon: const Icon(Icons.chat_rounded, color: JomlaColors.whatsapp),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ElevatedButton.icon(
              onPressed: _printPdf,
              icon: const Icon(Icons.print_rounded, size: 18),
              label: const Text('طباعة بوليصة A4'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 740),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'بوليصة تجهيز المستودع — Jomla.jo',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'رقم الطلب الفرعي: ${sub.shortCode}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text('الطلب الرئيسي: ${sub.parentOrderNumber}'),
                          Text('المستودع: ${sub.wholesalerName}'),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        QrImageView(
                          data: 'JOMLA-PACK-${sub.id}',
                          version: QrVersions.auto,
                          size: 76,
                        ),
                        const Text(
                          'مسح عند التسليم',
                          style: TextStyle(fontSize: 10.5),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    border: Border.all(color: Colors.black, width: 1.4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'المحافظة الوجهة: ${sub.shippingCity}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isPickup
                              ? 'استلام مباشر من المستودع (PICKUP)'
                              : 'توصيل مجمّع (DELIVERY)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'قائمة الأصناف للتجهيز (بدون تفاصيل مالية أو عمولات):',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                const SizedBox(height: 8),

                // Items checklist with large checkboxes
                ...sub.items.map((item) {
                  final checked = _checkedItems.contains(item.id);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black87, width: 1.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: CheckboxListTile(
                      value: checked,
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _checkedItems.add(item.id);
                          } else {
                            _checkedItems.remove(item.id);
                          }
                        });
                      },
                      title: Text(
                        item.productTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        'SKU: ${item.skuCode} • وحدة التعبئة: ${item.unitType}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      secondary: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.black, width: 1.4),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '× ${item.quantity}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 18),
                const Text(
                  'توقيع مسؤول التجهيز: ___________________    توقيع المستلم: ___________________',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
