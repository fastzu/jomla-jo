import 'package:flutter/services.dart';
import '../../widgets/jomla_toast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/wallet.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/visa_payment_gate_dialog.dart';
import '../auth/auth_screen.dart';

/// Financial Wallet & Transactions Screen:
/// - Wholesalers: View electronic (Visa/MEPS & CliQ) earnings held in company bank,
///   automatic COD 5% commission deduction/netting, Bank Withdrawal requests,
///   and Pay Commission option when COD commissions exceed electronic balance.
/// - Retailers: View payment summary and chronological order financial transactions.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _withdrawFormKey = GlobalKey<FormState>();
  late String _selectedBank;
  late TextEditingController _holderCtrl;
  late TextEditingController _ibanCtrl;
  late TextEditingController _cliqAliasCtrl;
  late TextEditingController _withdrawAmountCtrl;

  // Commission settlement (when COD commission due > 0)
  late TextEditingController _commAmountCtrl;
  String _commPayMethod = 'cliq'; // 'cliq' | 'card'
  Uint8List? _commReceiptBytes;
  String? _commReceiptName;
  bool _submittingWithdraw = false;
  bool _submittingComm = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final profile = state.currentProfile;
    final summary = state.myWalletSummary;

    final savedBank = profile?.bankName;
    _selectedBank = (savedBank != null &&
            SupabaseConfig.jordanBanks.contains(savedBank))
        ? savedBank
        : SupabaseConfig.jordanBanks.first;
    _holderCtrl = TextEditingController(
      text: profile?.bankAccountHolder ?? profile?.businessName ?? '',
    );
    _ibanCtrl = TextEditingController(text: profile?.bankIban ?? '');
    _cliqAliasCtrl = TextEditingController(text: profile?.bankCliqAlias ?? '');
    _withdrawAmountCtrl = TextEditingController(
      text: summary.withdrawableBalance > 0
          ? JodFormatter.formatNumber(summary.withdrawableBalance)
          : '',
    );
    _commAmountCtrl = TextEditingController(
      text: summary.commissionDue > 0
          ? JodFormatter.formatNumber(summary.commissionDue)
          : '',
    );
  }

  @override
  void dispose() {
    _holderCtrl.dispose();
    _ibanCtrl.dispose();
    _cliqAliasCtrl.dispose();
    _withdrawAmountCtrl.dispose();
    _commAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCommissionReceipt() async {
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _commReceiptBytes = bytes;
      _commReceiptName =
          file.name.isNotEmpty ? file.name : 'commission_receipt.jpg';
    });
  }

  Future<void> _submitWithdraw(WalletSummary summary) async {
    if (!_withdrawFormKey.currentState!.validate()) return;
    final amount = double.tryParse(
          _withdrawAmountCtrl.text.trim().replaceAll(',', '.'),
        ) ??
        0.0;
    if (amount <= 0 || amount > summary.withdrawableBalance + 0.0001) {
      JomlaToast.show(context, 'أدخل مبلغاً صالحاً بين 0.001 د.أ و ${JodFormatter.format(summary.withdrawableBalance)}.', type: JomlaToastType.error);
      return;
    }

    setState(() => _submittingWithdraw = true);
    final err = await context.read<AppState>().requestWholesalerPayout(
          amount: amount,
          bankName: _selectedBank,
          accountHolder: _holderCtrl.text.trim(),
          iban: _ibanCtrl.text.trim().toUpperCase(),
          cliqAlias: _cliqAliasCtrl.text.trim().isEmpty
              ? null
              : _cliqAliasCtrl.text.trim(),
        );
    if (!mounted) return;
    setState(() => _submittingWithdraw = false);

    if (err == null) {
      final refreshed = context.read<AppState>().myWalletSummary;
      _withdrawAmountCtrl.text = refreshed.withdrawableBalance > 0
          ? JodFormatter.formatNumber(refreshed.withdrawableBalance)
          : '';
      JomlaToast.show(context, 'تم إرسال طلب السحب البنكي بنجاح! سيصل الطلب لقسم المالية لتحويل صافي أرباحك من حساب الشركة إلى حسابك البنكي ✓', type: JomlaToastType.success);
    } else {
      JomlaToast.show(context, err, type: JomlaToastType.error);
    }
  }

  Future<void> _submitCommissionPayment(WalletSummary summary) async {
    final amount = double.tryParse(
          _commAmountCtrl.text.trim().replaceAll(',', '.'),
        ) ??
        summary.commissionDue;
    if (amount <= 0) {
      JomlaToast.show(context, 'أدخل مبلغ عمولة صحيحاً للسداد.', type: JomlaToastType.error);
      return;
    }

    final state = context.read<AppState>();

    // VISA / PayTabs MEPS: NEVER confirm until backend webhook confirms payment (`paid`)!
    if (_commPayMethod == 'card') {
      setState(() => _submittingComm = true);
      final res = await state.startVisaCommissionPayment(amount);
      if (!mounted) return;
      setState(() => _submittingComm = false);

      if (res.error != null || res.paymentId == null || res.paymentUrl == null) {
        JomlaToast.show(context, res.error ??
                  'تعذر فتح بوابة الدفع فيزا ولم يتم تأكيد سداد العمولة.', type: JomlaToastType.error, duration: const Duration(seconds: 6));
        return;
      }

      await launchUrl(
        Uri.parse(res.paymentUrl!),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;

      final paid = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => VisaPaymentGateDialog(
          title: 'بانتظار تأكيد دفع العمولة بالفيزا',
          subtitle:
              'لن يتم تأكيد سداد العمولة أو تصفير رصيدك إلا بعد استلام تأكيد الدفع الرسمي من PayTabs MEPS.',
          amountJod: amount,
          paymentUrl: res.paymentUrl!,
          onPollStatus: () => state.pollCommissionPaymentStatus(res.paymentId!),
          onCancelUnpaid: () =>
              state.cancelUnpaidCommissionPayment(res.paymentId!),
        ),
      );

      if (!mounted) return;
      if (paid == true) {
        JomlaToast.show(context, 'تم تأكيد دفع العمولة بالفيزا بنجاح وتحديث محفظتك ✓', type: JomlaToastType.success);
      } else {
        JomlaToast.show(context, 'لم يكتمل الدفع بالفيزا ولم يتم تأكيد سداد العمولة.', type: JomlaToastType.warning);
      }
      return;
    }

    if (_commReceiptBytes == null) {
      JomlaToast.show(context, 'يرجى رفع صورة إيصال التحويل عبر كليك (CliQ).', type: JomlaToastType.warning);
      return;
    }

    setState(() => _submittingComm = true);
    final err = await state.submitCommissionPayment(
      amount: amount,
      paymentMethod: 'cliq',
      receiptBytes: _commReceiptBytes,
      receiptFileName: _commReceiptName,
    );
    if (!mounted) return;
    setState(() => _submittingComm = false);

    if (err == null) {
      setState(() {
        _commReceiptBytes = null;
        _commReceiptName = null;
      });
      JomlaToast.show(context, 'تم إرسال إيصال كليك بنجاح! لن يتم تأكيد السداد إلا بعد مراجعة الإدارة للإيصال.', type: JomlaToastType.warning);
    } else {
      JomlaToast.show(context, err, type: JomlaToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final profile = state.currentProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المحفظة والمعاملات المالية'),
        actions: [
          IconButton(
            tooltip: 'تحديث الرصيد والمعاملات',
            onPressed: () => state.refreshWalletData(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: !state.isLoggedIn || profile == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: JomlaCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.account_balance_wallet_rounded,
                            size: 52, color: JomlaColors.oceanBlue),
                        const SizedBox(height: 12),
                        const Text(
                          'يرجى تسجيل الدخول لعرض محفظتك ومعاملاتك المالية',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AuthScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('تسجيل الدخول'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : (profile.isWholesaler || profile.isAdmin)
              ? _buildWholesalerWallet(context, state)
              : _buildRetailerWallet(context, state),
    );
  }

  Widget _buildWholesalerWallet(BuildContext context, AppState state) {
    final summary = state.myWalletSummary;
    final hasWithdrawable = summary.withdrawableBalance > 0;
    final hasCommissionDue = summary.commissionDue > 0;

    return RefreshIndicator(
      onRefresh: () => state.refreshWalletData(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Hero Net Balance Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [JomlaColors.navyDark, JomlaColors.oceanBlue],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.account_balance_wallet_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hasCommissionDue
                                        ? 'عمولة مستحقة للدفع للمنصة (طلبات الكاش)'
                                        : 'صافي الرصيد القابل للسحب إلى حسابك البنكي',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.85),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    hasCommissionDue
                                        ? '- ${JodFormatter.format(summary.commissionDue)}'
                                        : JodFormatter.format(
                                            summary.withdrawableBalance,
                                          ),
                                    style: TextStyle(
                                      color: hasCommissionDue
                                          ? const Color(0xFFFFB4AB)
                                          : const Color(0xFF9AF0C2),
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _heroStatChip(
                              'أرباح الفيزا/الإلكتروني بحساب الشركة',
                              JodFormatter.format(summary.electronicNetEarnings),
                              Icons.credit_card_rounded,
                            ),
                            _heroStatChip(
                              'عمولة الكاش والشيكات المستحقة',
                              JodFormatter.format(
                                JodFormatter.round3(
                                  summary.codCommissionOwed +
                                      summary.maturedChequeCommission,
                                ),
                              ),
                              Icons.money_rounded,
                            ),
                            if (summary.deferredChequeCommission > 0)
                              _heroStatChip(
                                'عمولات شيكات مؤجّلة (لم تستحق بعد)',
                                JodFormatter.format(
                                    summary.deferredChequeCommission),
                                Icons.event_note_rounded,
                              ),
                            _heroStatChip(
                              'مسحوبات بنكية (محوّلة/قيد التحويل)',
                              JodFormatter.format(
                                  summary.totalWithdrawnOrPending),
                              Icons.account_balance_rounded,
                            ),
                            if (summary.totalCommissionPaid > 0)
                              _heroStatChip(
                                'عمولات مسدّدة للمنصة',
                                JodFormatter.format(
                                    summary.totalCommissionPaid),
                                Icons.verified_rounded,
                              ),
                          ],
                        ),
                        if (summary.codCommissionAutoDeducted > 0) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.auto_fix_high_rounded,
                                    color: JomlaColors.lightSky, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'مقاصة تلقائية: تم اقتطاع ${JodFormatter.format(summary.codCommissionAutoDeducted)} من عمولة طلبات الكاش تلقائياً من أرباح طلبات الفيزا الموجودة في حساب الشركة البنكي.',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 2. Bank Withdrawal Card (when Visa/electronic balance > 0)
                  JomlaCard(
                    child: Form(
                      key: _withdrawFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.account_balance_rounded,
                                  color: JomlaColors.oceanBlue),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'سحب الأرباح إلى حسابك البنكي',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: JomlaColors.navyDark,
                                  ),
                                ),
                              ),
                              StatusPill(
                                text: hasWithdrawable
                                    ? 'متاح للسحب: ${JodFormatter.format(summary.withdrawableBalance)}'
                                    : 'لا يوجد رصيد قابل للسحب حالياً',
                                color: hasWithdrawable
                                    ? JomlaColors.success
                                    : JomlaColors.textMuted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'تنزل أرباح طلبات الفيزا والدفع الإلكتروني في الحساب البنكي للشركة. عند الضغط على «سحب» يصل الطلب لقسم التحويلات البنكية لتحويل صافي مستحقاتك إلى بنكك بعد اقتطاع عمولة المنصة (5%) وعمولات طلبات الكاش تلقائياً.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: JomlaColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedBank,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'البنك في الأردن',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                            ),
                            items: SupabaseConfig.jordanBanks
                                .map((b) => DropdownMenuItem(
                                      value: b,
                                      child: Text(
                                        b,
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedBank = v);
                            },
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _holderCtrl,
                            decoration: const InputDecoration(
                              labelText: 'اسم صاحب الحساب البنكي (رباعي)',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().length < 3)
                                    ? 'أدخل اسم صاحب الحساب البنكي'
                                    : null,
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _ibanCtrl,
                            textDirection: TextDirection.ltr,
                            decoration: const InputDecoration(
                              labelText: 'رقم الآيبان (IBAN)',
                              hintText: 'JO94 CBJO 0010 0000 0000 0131 0003 02',
                              prefixIcon: Icon(Icons.numbers_rounded),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().length < 8)
                                    ? 'أدخل رقم IBAN أردني صحيح'
                                    : null,
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, c) {
                              final cliqField = TextFormField(
                                controller: _cliqAliasCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'الاسم المستعار كليك (اختياري)',
                                  prefixIcon: Icon(Icons.bolt_rounded),
                                ),
                              );
                              final amountField = TextFormField(
                                controller: _withdrawAmountCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'المبلغ للسحب (د.أ)',
                                  prefixIcon: Icon(Icons.attach_money_rounded),
                                ),
                                validator: (v) {
                                  final parsed = double.tryParse(
                                    (v ?? '').trim().replaceAll(',', '.'),
                                  );
                                  if (parsed == null || parsed <= 0) {
                                    return 'مبلغ غير صالح';
                                  }
                                  return null;
                                },
                              );
                              if (c.maxWidth < 500) {
                                return Column(
                                  children: [
                                    cliqField,
                                    const SizedBox(height: 10),
                                    amountField,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: cliqField),
                                  const SizedBox(width: 10),
                                  Expanded(child: amountField),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: (!hasWithdrawable || _submittingWithdraw)
                                ? null
                                : () => _submitWithdraw(summary),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: JomlaColors.success,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: _submittingWithdraw
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                            label: Text(
                              hasWithdrawable
                                  ? 'طلب سحب الأرباح إلى حسابي البنكي'
                                  : 'لا يتوفر رصيد فيزا/إلكتروني للسحب حالياً',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Pay Commission Card (when COD commission due > 0 — no sufficient Visa balance!)
                  if (hasCommissionDue) ...[
                    const SizedBox(height: 18),
                    JomlaCard(
                      color: JomlaColors.warningSoft.withValues(alpha: 0.45),
                      border: Border.all(color: JomlaColors.warning, width: 1.5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.payments_rounded,
                                  color: JomlaColors.warning),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'دفع العمولة المستحقة للمنصة (طلبات الكاش)',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: JomlaColors.navyDark,
                                  ),
                                ),
                              ),
                              StatusPill(
                                text:
                                    'مستحق: ${JodFormatter.format(summary.commissionDue)}',
                                color: JomlaColors.danger,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'لديك طلبات تم استلام قيمتها كاش (COD) ولا يوجد رصيد فيزا كافٍ في حساب الشركة لاقتطاع العمولة تلقائياً. يرجى سداد العمولة المستحقة عبر كليك أو البطاقة:',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: JomlaColors.navyDark,
                              height: 1.45,
                            ),
                          ),
                          if (summary.pendingCommissionPayments > 0) ...[
                            const SizedBox(height: 8),
                            Text(
                              'ملاحظة: لديك دفعات عمولة قيد المراجعة بقيمة ${JodFormatter.format(summary.pendingCommissionPayments)}.',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: JomlaColors.oceanBlue,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  selected: _commPayMethod == 'cliq',
                                  label: const Text('تحويل كليك (CliQ)'),
                                  onSelected: (_) =>
                                      setState(() => _commPayMethod = 'cliq'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ChoiceChip(
                                  selected: _commPayMethod == 'card',
                                  label: const Text('دفع إلكتروني / فيزا'),
                                  onSelected: (_) =>
                                      setState(() => _commPayMethod = 'card'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _commAmountCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'مبلغ العمولة للسداد (د.أ)',
                              prefixIcon: Icon(Icons.price_check_rounded),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                          if (_commPayMethod == 'cliq') ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Text(
                                          'حوّل على كليك: ${SupabaseConfig.cliqAlias}\n${SupabaseConfig.cliqBankName}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          Clipboard.setData(
                                            const ClipboardData(
                                              text: SupabaseConfig.cliqAlias,
                                            ),
                                          );
                                          JomlaToast.show(context, 'تم نسخ اسم كليك: JOMLAJO', type: JomlaToastType.info);
                                        },
                                        icon: const Icon(Icons.copy_rounded,
                                            size: 16),
                                        label: const Text('نسخ'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  if (_commReceiptBytes != null) ...[
                                    Text(
                                      'تم إرفاق الإيصال: ${_commReceiptName ?? "receipt.jpg"} ✓',
                                      style: const TextStyle(
                                        color: JomlaColors.success,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  OutlinedButton.icon(
                                    onPressed: _pickCommissionReceipt,
                                    icon: const Icon(Icons.upload_file_rounded),
                                    label: Text(
                                      _commReceiptBytes == null
                                          ? 'رفع صورة إيصال تحويل العمولة'
                                          : 'تغيير صورة الإيصال',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: _submittingComm
                                ? null
                                : () => _submitCommissionPayment(summary),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: JomlaColors.navyDark,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: _submittingComm
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    _commPayMethod == 'card'
                                        ? Icons.credit_card_rounded
                                        : Icons.verified_rounded,
                                  ),
                            label: Text(
                              _commPayMethod == 'card'
                                  ? 'دفع العمولة بالفيزا (PayTabs MEPS)'
                                  : 'إرسال إيصال كليك للمراجعة',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // 4. Chronological Financial Ledger
                  const Text(
                    'سجل المعاملات المالية والحوالات',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: JomlaColors.navyDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (summary.ledger.isEmpty)
                    const JomlaCard(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'لا توجد حركات مالية مسجّلة حتى الآن. ستظهر هنا أرباح طلبات الفيزا، عمولات الكاش، وطلبات السحب البنكي تلقائياً.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: JomlaColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    ...summary.ledger.map((entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _LedgerRowCard(entry: entry),
                        )),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRetailerWallet(BuildContext context, AppState state) {
    final orders = state.myRetailerOrders;
    final paidElectronic = JodFormatter.round3(
      orders
          .where((o) =>
              o.status != 'cancelled' &&
              (o.paymentMethod == 'card' || o.paymentMethod == 'cliq') &&
              o.paymentStatus == 'paid')
          .fold<double>(0.0, (s, o) => s + o.totalAmount),
    );
    final codTotal = JodFormatter.round3(
      orders
          .where((o) => o.status != 'cancelled' && o.paymentMethod == 'cod')
          .fold<double>(0.0, (s, o) => s + o.totalAmount),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [JomlaColors.navyDark, JomlaColors.oceanBlue],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ملخص معاملاتك المالية — صاحب محل',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _heroStatChip(
                            'مدفوع إلكترونياً (فيزا / كليك)',
                            JodFormatter.format(paidElectronic),
                            Icons.credit_card_rounded,
                          ),
                          _heroStatChip(
                            'طلبات الدفع عند الاستلام (COD)',
                            JodFormatter.format(codTotal),
                            Icons.money_rounded,
                          ),
                          _heroStatChip(
                            'إجمالي الطلبات',
                            '${orders.length} طلب',
                            Icons.receipt_long_rounded,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'سجل المدفوعات والفواتير',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: JomlaColors.navyDark,
                  ),
                ),
                const SizedBox(height: 10),
                if (orders.isEmpty)
                  const JomlaCard(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'لا توجد معاملات مالية بعد.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: JomlaColors.textSecondary),
                      ),
                    ),
                  )
                else
                  ...orders.map(
                    (o) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: JomlaCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: JomlaColors.iceTint,
                              child: Icon(
                                o.paymentMethod == 'card'
                                    ? Icons.credit_card_rounded
                                    : o.paymentMethod == 'cliq'
                                        ? Icons.account_balance_rounded
                                        : Icons.money_rounded,
                                color: JomlaColors.oceanBlue,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'طلب ${o.orderNumber}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    '${o.paymentLabelAr} • ${o.paymentStatusLabelAr}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: JomlaColors.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    DateFormat('yyyy/MM/dd – HH:mm')
                                        .format(o.createdAt),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: JomlaColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              JodFormatter.format(o.totalAmount),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: JomlaColors.oceanBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _heroStatChip(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: JomlaColors.lightSky, size: 18),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 11,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LedgerRowCard extends StatelessWidget {
  final WalletLedgerEntry entry;

  const _LedgerRowCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final isPositive = entry.signedAmount > 0;
    final isNegative = entry.signedAmount < 0;
    final color = isPositive
        ? JomlaColors.success
        : isNegative
            ? JomlaColors.danger
            : JomlaColors.textSecondary;

    final icon = switch (entry.type) {
      WalletEntryType.electronicEarning => Icons.credit_card_rounded,
      WalletEntryType.codCommissionDeducted => Icons.money_off_rounded,
      WalletEntryType.chequeCommissionMatured => Icons.receipt_long_rounded,
      WalletEntryType.chequeCommissionDeferred => Icons.event_note_rounded,
      WalletEntryType.bankPayout => Icons.account_balance_rounded,
      WalletEntryType.commissionSettlement => Icons.verified_rounded,
    };

    final amountStr = entry.signedAmount == 0
        ? '0.000 د.أ'
        : '${isPositive ? "+" : "-"}${JodFormatter.format(entry.signedAmount.abs())}';

    return JomlaCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: JomlaColors.navyDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: JomlaColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${DateFormat('yyyy/MM/dd – HH:mm').format(entry.createdAt)} • ${entry.statusLabel}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: JomlaColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amountStr,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
