import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../models/profile.dart';
import '../state/app_state.dart';
import 'jomla_toast.dart';

/// Dialog allowing ANY Wholesaler (or Admin) to invite their own private company drivers
/// by email or phone number. Once the driver accepts, they automatically join the company's fleet!
class ManageCompanyDriversDialog extends StatefulWidget {
  const ManageCompanyDriversDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const ManageCompanyDriversDialog(),
    );
  }

  @override
  State<ManageCompanyDriversDialog> createState() =>
      _ManageCompanyDriversDialogState();
}

class _ManageCompanyDriversDialogState
    extends State<ManageCompanyDriversDialog> {
  final _identifierCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCompanyInvite() async {
    final val = _identifierCtrl.text.trim();
    if (val.length < 4) {
      JomlaToast.warning(
          context, 'أدخل البريد الإلكتروني أو رقم هاتف السائق.');
      return;
    }
    setState(() => _sending = true);
    final err =
        await context.read<AppState>().wholesalerInviteCompanyDriver(val);
    if (!mounted) return;
    setState(() => _sending = false);
    if (err == null) {
      _identifierCtrl.clear();
      JomlaToast.success(
        context,
        'تم إرسال دعوة الانضمام للسائق بنجاح! بمجرد قبوله سيظهر ضمن مناديب شركتك ✓',
      );
    } else {
      JomlaToast.error(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final links = state.myCompanyDrivers;

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.groups_rounded, color: JomlaColors.oceanBlue),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'إدارة سائقين ومناديب الشركة',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'أرسل دعوة لأي سائق شاحنة/مندوب خاص بشركتك (عبر بريده الإلكتروني أو رقم هاتفه المسجّل في جُملة). بمجرد قبول السائق للدعوة ينضم تلقائياً لفريق شركتك وتستطيع تعيينه على أي طلب لمتابعة موقعه على الخريطة والبروجرس.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: JomlaColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _identifierCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'إيميل أو رقم هاتف السائق',
                        hintText: 'driver@company.com أو 079xxxxxxx',
                        prefixIcon: Icon(Icons.person_add_alt_1_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _sending ? null : _sendCompanyInvite,
                    child: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('إرسال دعوة'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'مناديب وسائقو الشركة (${links.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: JomlaColors.navyDark,
                ),
              ),
              const SizedBox(height: 8),
              if (links.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'لم تتم دعوة أي سائق خاص بشركتك بعد.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: JomlaColors.textSecondary,
                    ),
                  ),
                )
              else
                ...links.map(
                  (l) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: l.isAccepted
                          ? JomlaColors.successSoft.withValues(alpha: 0.6)
                          : l.isRejected
                              ? JomlaColors.dangerSoft.withValues(alpha: 0.6)
                              : JomlaColors.iceTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 16,
                          backgroundColor: JomlaColors.navyDark,
                          child: Icon(
                            Icons.local_shipping_rounded,
                            size: 16,
                            color: JomlaColors.skyBlue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.driverName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${l.driverPhone} • ${l.statusLabelAr}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: JomlaColors.textSecondary,
                                ),
                              ),
                            ],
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
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    );
  }
}

/// Dialog allowing Admin or Wholesaler to select a registered Delivery Driver
/// (prioritizing the Wholesaler's own private company fleet!) and send them a live delivery invitation.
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
    final myFleetIds = state.myAcceptedCompanyDriverIds;
    final List<UserProfile> drivers = List<UserProfile>.from(state.availableDrivers)
      ..sort((a, b) {
        final aMine = myFleetIds.contains(a.id) ? 0 : 1;
        final bMine = myFleetIds.contains(b.id) ? 0 : 1;
        return aMine.compareTo(bMine);
      });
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
        width: 450,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'سيتم إرسال دعوة (Invitation) مباشرة إلى السائق لتوصيل الشحنة إلى ${widget.shippingCity}. فور قبول السائق سيظهر اسمه وموقع شاحنته على البروجرس واللوحة.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: JomlaColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => ManageCompanyDriversDialog.show(context),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: const Text('دعوة سائق جديد للانضمام لشركتك (بالإيميل/الهاتف)'),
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
                    'لا يوجد سائقون متاحون حالياً.\nاضغط على زر "دعوة سائق جديد للانضمام لشركتك" أعلاه لإضافة مناديب شركتك بالبريد الإلكتروني أو رقم الهاتف.',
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
                            '${myFleetIds.contains(d.id) ? "★ سائق شركتك: " : ""}${d.fullName} — ${d.city} (${d.phone})',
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
