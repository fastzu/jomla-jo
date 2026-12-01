import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../documents/invoice_preview_screen.dart';

class RetailerOrdersScreen extends StatelessWidget {
  const RetailerOrdersScreen({super.key});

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
                          color: JomlaColors.iceTint,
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
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.paymentLabelAr,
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
