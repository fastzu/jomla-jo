import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../models/profile.dart';
import '../state/app_state.dart';
import 'jomla_toast.dart';

/// Dialog allowing Admin or Wholesaler to select a registered Delivery Driver
/// and send them a live delivery invitation (which the driver can Accept or Reject).
class AssignDriverInvitationDialog extends StatefulWidget {
  final String orderId;
  final String orderNumber;
  final String shippingCity;
  final String? subOrderId;

  const AssignDriverInvitationDialog({
    super.key,
    required this.orderId,
    required this.orderNumber,
    required this.shippingCity,
    this.subOrderId,
  });

  static Future<void> show(
    BuildContext context, {
    required String orderId,
    required String orderNumber,
    required String shippingCity,
    String? subOrderId,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AssignDriverInvitationDialog(
        orderId: orderId,
        orderNumber: orderNumber,
        shippingCity: shippingCity,
        subOrderId: subOrderId,
      ),
    );
  }

  @override
  State<AssignDriverInvitationDialog> createState() =>
      _AssignDriverInvitationDialogState();
}

class _AssignDriverInvitationDialogState
    extends State<AssignDriverInvitationDialog> {
  String? _selectedDriverId;
  final _noteCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendInvitation() async {
    if (_selectedDriverId == null) {
      JomlaToast.warning(context, 'يرجى اختيار سائق الشاحنة أولاً.');
      return;
    }
    setState(() => _sending = true);
    final err = await context.read<AppState>().inviteDriverToOrder(
          orderId: widget.orderId,
          driverId: _selectedDriverId!,
          note: _noteCtrl.text.trim(),
          subOrderId: widget.subOrderId,
        );
    if (!mounted) return;
    setState(() => _sending = false);
    if (err == null) {
      Navigator.of(context).pop();
      JomlaToast.success(
        context,
        'تم إرسال دعوة التوصيل للسائق بنجاح — بانتظار قبوله أو رفضه ✓',
      );
    } else {
      JomlaToast.error(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final List<UserProfile> drivers = state.availableDrivers;
    final existingInvites = state.invitationsForOrder(widget.orderId);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.local_shipping_rounded,
              color: JomlaColors.oceanBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'تعيين سائق للطلب #${widget.orderNumber}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'سيتم إرسال دعوة (Invitation) مباشرة إلى السائق المختار لتوصيل الشحنة إلى ${widget.shippingCity}، ويمكنه قبولها أو رفضها من لوحة التوصيل.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: JomlaColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              if (existingInvites.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: JomlaColors.iceTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'الدعوات السابقة لهذا الطلب:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...existingInvites.take(4).map(
                            (inv) => Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                '• ${inv.driverName}: ${inv.statusLabelAr}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: inv.isAccepted
                                      ? JomlaColors.success
                                      : inv.isRejected
                                          ? JomlaColors.danger
                                          : JomlaColors.oceanBlue,
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (drivers.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: JomlaColors.warningSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'لا يوجد سائقون مسجّلون حالياً.\nيمكن لمدير المنصة تعيين أي حساب كـ "سائق شاحنة" من تبويب إدارة المستخدمين في لوحة الإدارة.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: JomlaColors.navyDark,
                      height: 1.45,
                    ),
                  ),
                )
              else ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedDriverId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'اختر سائق الشاحنة',
                    prefixIcon: Icon(Icons.person_pin_circle_rounded),
                  ),
                  items: drivers
                      .map(
                        (d) => DropdownMenuItem<String>(
                          value: d.id,
                          child: Text(
                            '${d.fullName} — ${d.city} (${d.phone})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedDriverId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظات للسائق (اختياري)',
                    hintText:
                        'مثال: يرجى الحضور للمستودع الساعة 2 ظهراً لتحميل الشحنة',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        if (drivers.isNotEmpty)
          ElevatedButton.icon(
            onPressed: _sending ? null : _sendInvitation,
            style: ElevatedButton.styleFrom(
              backgroundColor: JomlaColors.oceanBlue,
              foregroundColor: Colors.white,
            ),
            icon: _sending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 17),
            label: const Text('إرسال دعوة التوصيل'),
          ),
      ],
    );
  }
}
