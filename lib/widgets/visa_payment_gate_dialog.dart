import 'dart:async';
import '../widgets/jomla_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/jod_formatter.dart';

/// Reusable strict Visa / PayTabs MEPS verification gate for Commission Settlements
/// and Subscription Purchases. Never confirms until backend webhook sets `paid`.
class VisaPaymentGateDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final double amountJod;
  final String paymentUrl;
  final Future<String> Function() onPollStatus; // returns 'paid' | 'failed' | 'pending'
  final Future<void> Function() onCancelUnpaid;

  const VisaPaymentGateDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amountJod,
    required this.paymentUrl,
    required this.onPollStatus,
    required this.onCancelUnpaid,
  });

  @override
  State<VisaPaymentGateDialog> createState() => _VisaPaymentGateDialogState();
}

class _VisaPaymentGateDialogState extends State<VisaPaymentGateDialog> {
  Timer? _timer;
  bool _checking = false;
  bool _cancelling = false;
  String _status = 'pending';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _checkStatus(silent: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _openUrl() async {
    final uri = Uri.tryParse(widget.paymentUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _checkStatus({bool silent = false}) async {
    if (_checking || !mounted) return;
    setState(() => _checking = true);
    try {
      final res = await widget.onPollStatus();
      if (!mounted) return;
      setState(() => _status = res);

      if (res == 'paid') {
        _timer?.cancel();
        Navigator.of(context).pop(true);
        return;
      }
      if (res == 'failed') {
        _timer?.cancel();
        return;
      }
      if (!silent) {
        JomlaToast.show(context, 'لم يصل تأكيد الدفع من PayTabs MEPS بعد. أكمل الدفع في الصفحة المفتوحة ثم أعد الفحص.', type: JomlaToastType.warning);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _cancelAndClose() async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    _timer?.cancel();
    try {
      await widget.onCancelUnpaid();
    } finally {
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFailed = _status == 'failed';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancelAndClose();
      },
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Icon(
              isFailed ? Icons.cancel_rounded : Icons.hourglass_top_rounded,
              color: isFailed ? JomlaColors.danger : JomlaColors.warning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isFailed ? 'لم يكتمل الدفع الإلكتروني' : widget.title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isFailed
                    ? 'تم رفض أو إلغاء عملية الدفع من البنك، ولم يتم التأكيد.'
                    : widget.subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  color: JomlaColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: JomlaColors.iceTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'المبلغ المطلوب:',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      JodFormatter.format(widget.amountJod),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: JomlaColors.oceanBlue,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (!isFailed) ...[
                ElevatedButton.icon(
                  onPressed: _openUrl,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: JomlaColors.oceanBlue,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('فتح صفحة الدفع PayTabs MEPS'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _checking ? null : () => _checkStatus(),
                  icon: _checking
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('تحقق من تأكيد الدفع الآن'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _cancelling ? null : _cancelAndClose,
            style: TextButton.styleFrom(foregroundColor: JomlaColors.danger),
            child: Text(isFailed ? 'إغلاق' : 'إلغاء العملية غير المدفوعة'),
          ),
        ],
      ),
    );
  }
}
