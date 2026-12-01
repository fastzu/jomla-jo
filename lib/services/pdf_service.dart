import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/utils/jod_formatter.dart';
import '../models/order.dart';

class PdfService {
  static Future<pw.ThemeData> _arabicTheme() async {
    final regular = await PdfGoogleFonts.cairoRegular();
    final bold = await PdfGoogleFonts.cairoBold();
    return pw.ThemeData.withFont(base: regular, bold: bold);
  }

  /// Generates A4 Arabic RTL Retailer Tax / Order Invoice PDF.
  static Future<Uint8List> buildRetailerInvoicePdf(
      MasterOrderModel order) async {
    final theme = await _arabicTheme();
    final doc = pw.Document(theme: theme);
    final dateStr = DateFormat('yyyy/MM/dd HH:mm').format(order.createdAt);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header with Jomla.jo branding & QR code
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'جُملة — Jomla.jo',
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'فاتورة طلب جملة رسمية (B2B Wholesale Invoice)',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text('رقم الطلب: ${order.orderNumber}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                  pw.Text('التاريخ: $dateStr'),
                ],
              ),
              pw.Column(
                children: [
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: 'https://jomla.jo/orders/${order.orderNumber}',
                    width: 68,
                    height: 68,
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text('تتبع الطلب', style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Divider(thickness: 1.4, color: PdfColors.black),
          pw.SizedBox(height: 10),

          // Retailer & Delivery Details Box
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 0.9),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('بيانات المشتري (صاحب المحل):',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.Text('المحل: ${order.retailerBusinessName}'),
                      pw.Text('الاسم: ${order.retailerName}'),
                      pw.Text('الهاتف: ${order.retailerPhone}'),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('الشحن والدفع:',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.Text('الاستلام: ${order.deliveryLabelAr}'),
                      pw.Text(
                          'العنوان: ${order.shippingCity ?? "عمّان"} — ${order.shippingAddress ?? ""}'),
                      pw.Text('الدفع: ${order.paymentLabelAr}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Itemized Products Grouped by Merchant
          ...order.subOrders.expand((sub) => [
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8, vertical: 5),
                  color: PdfColors.grey200,
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'المستودع: ${sub.wholesalerName} (${sub.shortCode})',
                        style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold, fontSize: 11),
                      ),
                      pw.Text(
                        'المجموع الفرعي: ${JodFormatter.format(sub.subtotal)}',
                        style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                pw.TableHelper.fromTextArray(
                  context: context,
                  border: pw.TableBorder.all(
                      color: PdfColors.black, width: 0.6),
                  headerStyle: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold, fontSize: 10),
                  cellStyle: const pw.TextStyle(fontSize: 9.5),
                  cellAlignment: pw.Alignment.centerRight,
                  headerAlignment: pw.Alignment.centerRight,
                  headers: [
                    'الإجمالي (د.أ)',
                    'سعر الوحدة',
                    'الكمية',
                    'وحدة التعبئة',
                    'الصنف',
                  ],
                  data: sub.items
                      .map((item) => [
                            JodFormatter.formatNumber(item.lineTotal),
                            JodFormatter.formatNumber(item.unitPrice),
                            '${item.quantity}',
                            item.unitType,
                            item.productTitle,
                          ])
                      .toList(),
                ),
                pw.SizedBox(height: 12),
              ]),

          // Grand Totals Summary
          pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Container(
              width: 240,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 1.2),
              ),
              child: pw.Column(
                children: [
                  _pdfSummaryRow('مجموع البضاعة:',
                      JodFormatter.format(order.goodsSubtotal)),
                  _pdfSummaryRow(
                      'أجرة الشحن:', JodFormatter.format(order.shippingFee)),
                  pw.Divider(color: PdfColors.black),
                  _pdfSummaryRow(
                    'الإجمالي الكلي:',
                    JodFormatter.format(order.totalAmount),
                    bold: true,
                  ),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Center(
            child: pw.Text(
              'شكراً لتعاملكم مع منصة جُملة (Jomla.jo) — سوق الجملة الأردني',
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Generates A4 Arabic RTL Warehouse Packing Slip PDF (STRICTLY NO COMMISSION / FINANCIAL DETAILS).
  static Future<Uint8List> buildWarehousePackingSlipPdf(
      SubOrderModel subOrder) async {
    final theme = await _arabicTheme();
    final doc = pw.Document(theme: theme);
    final dateStr = DateFormat('yyyy/MM/dd HH:mm').format(subOrder.createdAt);
    final deliveryBadge = subOrder.deliveryMethod == 'pickup'
        ? 'استلام مباشر من المستودع (PICKUP)'
        : 'توصيل مجمّع — ${subOrder.shippingCity}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'بوليصة تجهيز المستودع — جُملة (Jomla.jo)',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text('رقم الطلب الفرعي: ${subOrder.shortCode}',
                      style: pw.TextStyle(
                          fontSize: 13, fontWeight: pw.FontWeight.bold)),
                  pw.Text('الطلب الرئيسي: ${subOrder.parentOrderNumber}'),
                  pw.Text('المستودع: ${subOrder.wholesalerName}'),
                  pw.Text('التاريخ: $dateStr'),
                ],
              ),
              pw.Column(
                children: [
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: 'JOMLA-PACK-${subOrder.id}',
                    width: 66,
                    height: 66,
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text('مسح عند التسليم',
                      style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 1.5),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'المحافظة الوجهة: ${subOrder.shippingCity}',
                  style: pw.TextStyle(
                      fontSize: 13, fontWeight: pw.FontWeight.bold),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.black, width: 1),
                  ),
                  child: pw.Text(
                    deliveryBadge,
                    style: pw.TextStyle(
                        fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Packing Checklist Table with large [ ] checkboxes
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.black, width: 0.9),
            columnWidths: const {
              0: pw.FixedColumnWidth(46),
              1: pw.FixedColumnWidth(65),
              2: pw.FixedColumnWidth(110),
              3: pw.FlexColumnWidth(3),
              4: pw.FixedColumnWidth(80),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  _pdfCell('تم', bold: true, center: true),
                  _pdfCell('الكمية', bold: true, center: true),
                  _pdfCell('وحدة التعبئة', bold: true),
                  _pdfCell('اسم المنتج', bold: true),
                  _pdfCell('SKU', bold: true),
                ],
              ),
              ...subOrder.items.map(
                (item) => pw.TableRow(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.all(8),
                      alignment: pw.Alignment.center,
                      child: pw.Container(
                        width: 18,
                        height: 18,
                        decoration: pw.BoxDecoration(
                          border:
                              pw.Border.all(color: PdfColors.black, width: 1.5),
                        ),
                      ),
                    ),
                    _pdfCell('${item.quantity}', bold: true, center: true),
                    _pdfCell(item.unitType),
                    _pdfCell(item.productTitle),
                    _pdfCell(item.skuCode),
                  ],
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 28),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('توقيع مسؤول التجهيز: ______________________'),
              pw.Text('توقيع مندوب الشحن / المستلم: ______________________'),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'ملاحظة: هذه الوثيقة مخصصة لطاقم تجهيز المستودع فقط ولا تحتوي على بيانات مالية أو عمولات.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _pdfCell(String text,
      {bool bold = false, bool center = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(7),
      child: pw.Text(
        text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.right,
        style: pw.TextStyle(
          fontSize: bold ? 10.5 : 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static pw.Widget _pdfSummaryRow(String label, String value,
      {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: pw.TextStyle(
                  fontWeight:
                      bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text(value,
              style: pw.TextStyle(
                  fontSize: bold ? 12 : 10.5,
                  fontWeight:
                      bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }
}
