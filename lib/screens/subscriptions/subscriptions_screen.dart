import 'package:flutter/services.dart';
import '../../widgets/jomla_toast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/subscription.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/visa_payment_gate_dialog.dart';
import '../auth/auth_screen.dart';

class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  String _billingCycle = 'monthly'; // 'monthly' | 'yearly'

  Future<void> _openSubscribeSheet(SubscriptionPlanInfo plan) async {
    final state = context.read<AppState>();
    if (!state.isLoggedIn) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
      return;
    }

    final amount =
        _billingCycle == 'yearly' ? plan.yearlyPrice : plan.monthlyPrice;
    String payMethod = 'card';
    Uint8List? receiptBytes;
    String? receiptName;
    bool busy = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Material(
            color: JomlaColors.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'تفعيل ${plan.nameAr}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'المدة: ${_billingCycle == "yearly" ? "سنوي (توفير شهرين)" : "شهري"} • المبلغ: ${JodFormatter.format(amount)}',
                        style: const TextStyle(
                          color: JomlaColors.oceanBlue,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'اختر طريقة الدفع (لا يتفعّل الاشتراك إلا بعد تأكيد الدفع):',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              selected: payMethod == 'card',
                              label: const Text('بطاقة فيزا (MEPS)'),
                              onSelected: (_) =>
                                  setSheetState(() => payMethod = 'card'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ChoiceChip(
                              selected: payMethod == 'cliq',
                              label: const Text('تحويل كليك (CliQ)'),
                              onSelected: (_) =>
                                  setSheetState(() => payMethod = 'cliq'),
                            ),
                          ),
                        ],
                      ),
                      if (payMethod == 'cliq') ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: JomlaColors.iceTint,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'الاسم المستعار كليك: ${SupabaseConfig.cliqAlias}\n${SupabaseConfig.cliqBankName}',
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
                                    icon:
                                        const Icon(Icons.copy_rounded, size: 16),
                                    label: const Text('نسخ'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (receiptBytes != null) ...[
                                Text(
                                  'تم إرفاق الإيصال: ${receiptName ?? "receipt.jpg"} ✓',
                                  style: const TextStyle(
                                    color: JomlaColors.success,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final picker = ImagePicker();
                                  final f = await picker.pickImage(
                                    source: ImageSource.gallery,
                                    imageQuality: 85,
                                  );
                                  if (f == null) return;
                                  final b = await f.readAsBytes();
                                  setSheetState(() {
                                    receiptBytes = b;
                                    receiptName = f.name.isNotEmpty
                                        ? f.name
                                        : 'sub_receipt.jpg';
                                  });
                                },
                                icon: const Icon(Icons.upload_file_rounded),
                                label: Text(receiptBytes == null
                                    ? 'رفع صورة إيصال كليك'
                                    : 'تغيير الإيصال'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                setSheetState(() => busy = true);
                                final res =
                                    await state.startSubscriptionCheckout(
                                  planCode: plan.code,
                                  billingCycle: _billingCycle,
                                  paymentMethod: payMethod,
                                  receiptBytes: receiptBytes,
                                  receiptFileName: receiptName,
                                );
                                if (!ctx.mounted) return;
                                setSheetState(() => busy = false);

                                if (res.error != null) {
                                  if (mounted) {
                                    JomlaToast.show(context, res.error!, type: JomlaToastType.error, duration: const Duration(seconds: 6));
                                  }
                                  return;
                                }

                                Navigator.pop(ctx);

                                if (payMethod == 'card' &&
                                    res.paymentUrl != null &&
                                    res.subId != null) {
                                  await launchUrl(
                                    Uri.parse(res.paymentUrl!),
                                    mode: LaunchMode.externalApplication,
                                  );
                                  if (!mounted) return;
                                  final paid = await showDialog<bool>(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (_) => VisaPaymentGateDialog(
                                      title:
                                          'بانتظار تأكيد دفع الاشتراك بالفيزا',
                                      subtitle:
                                          'لن يتم تفعيل ${plan.nameAr} إلا بعد تأكيد الدفع الرسمي من PayTabs MEPS.',
                                      amountJod: amount,
                                      paymentUrl: res.paymentUrl!,
                                      onPollStatus: () => state
                                          .pollSubscriptionPaymentStatus(
                                              res.subId!),
                                      onCancelUnpaid: () =>
                                          state.cancelUnpaidSubscription(
                                              res.subId!),
                                    ),
                                  );
                                  if (!mounted) return;
                                  JomlaToast.show(context, paid == true
                                            ? 'مبارك! تم تأكيد الدفع وتفعيل ${plan.nameAr} بنجاح ✓'
                                            : 'لم يكتمل الدفع بالفيزا ولم يتم تفعيل الاشتراك.', type: JomlaToastType.info);
                                } else {
                                  if (!mounted) return;
                                  JomlaToast.show(context, 'تم إرسال إيصال الاشتراك بنجاح — سيتم تفعيل الباقة فور مراجعة الإدارة.', type: JomlaToastType.warning);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: JomlaColors.oceanBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(payMethod == 'card'
                                ? Icons.credit_card_rounded
                                : Icons.send_rounded),
                        label: Text(
                          payMethod == 'card'
                              ? 'الدفع بالفيزا عبر PayTabs MEPS'
                              : 'إرسال إيصال كليك لتفعيل الاشتراك',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final profile = state.currentProfile;
    final activePlan = SubscriptionPlanInfo.byCode(
      profile?.hasActivePaidSubscription == true
          ? profile!.subscriptionPlan
          : 'free',
    );
    final mySubs = state.subscriptions
        .where((s) => profile == null || s.userId == profile.id)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('باقات الاشتراك والمميزات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Current Active Plan Banner
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [JomlaColors.navyDark, JomlaColors.oceanBlue],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 26,
                          backgroundColor: Colors.white24,
                          child: Icon(
                            Icons.workspace_premium_rounded,
                            color: Colors.amberAccent,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'باقتك الحالية: ${activePlan.nameAr}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                profile?.hasActivePaidSubscription == true &&
                                        profile?.subscriptionExpiresAt != null
                                    ? 'عمولة المنصة الحالية: ${activePlan.commissionPercent}% • سارية حتى ${DateFormat('yyyy/MM/dd').format(profile!.subscriptionExpiresAt!)}'
                                    : 'عمولة المنصة الحالية: ${activePlan.commissionPercent}% — رقّي باقتك لتخفيض العمولة وزيادة مبيعاتك!',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Clean 1-line Mobile-Friendly Monthly / Yearly Toggle
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: JomlaColors.iceTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: JomlaColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                setState(() => _billingCycle = 'monthly'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: _billingCycle == 'monthly'
                                    ? JomlaColors.oceanBlue
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'اشتراك شهري',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: _billingCycle == 'monthly'
                                      ? Colors.white
                                      : JomlaColors.navyDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                setState(() => _billingCycle = 'yearly'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: _billingCycle == 'yearly'
                                    ? JomlaColors.oceanBlue
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'سنوي (وفر شهرين!)',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: _billingCycle == 'yearly'
                                      ? Colors.white
                                      : JomlaColors.navyDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 3 Plan Cards (Responsive Grid)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 780;
                      final cards = SubscriptionPlanInfo.allPlans.map((plan) {
                        final isCurrent = activePlan.code == plan.code;
                        final price = _billingCycle == 'yearly'
                            ? plan.yearlyPrice
                            : plan.monthlyPrice;

                        return JomlaCard(
                          padding: const EdgeInsets.all(18),
                          color: plan.highlighted
                              ? JomlaColors.iceTint
                              : JomlaColors.surface,
                          border: Border.all(
                            color: plan.highlighted
                                ? JomlaColors.oceanBlue
                                : JomlaColors.border,
                            width: plan.highlighted ? 2 : 1,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      plan.nameAr,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: JomlaColors.navyDark,
                                      ),
                                    ),
                                  ),
                                  if (plan.highlighted)
                                    const StatusPill(
                                      text: 'الأكثر طلباً ⭐',
                                      color: JomlaColors.oceanBlue,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                plan.taglineAr,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: JomlaColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                price == 0
                                    ? 'مجاناً'
                                    : '${JodFormatter.format(price)} / ${_billingCycle == "yearly" ? "سنوياً" : "شهرياً"}',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: JomlaColors.oceanBlue,
                                ),
                              ),
                              const Divider(height: 22),
                              ...plan.featuresAr.map(
                                (f) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        size: 17,
                                        color: JomlaColors.success,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          f,
                                          style: const TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: (isCurrent || plan.code == 'free')
                                    ? null
                                    : () => _openSubscribeSheet(plan),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: plan.highlighted
                                      ? JomlaColors.oceanBlue
                                      : JomlaColors.navyDark,
                                  foregroundColor: Colors.white,
                                ),
                                child: Text(
                                  isCurrent
                                      ? 'باقتك الحالية ✓'
                                      : plan.code == 'free'
                                          ? 'الباقة الافتراضية'
                                          : 'اشترك الآن',
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList();

                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: cards
                              .map((c) => Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6),
                                      child: c,
                                    ),
                                  ))
                              .toList(),
                        );
                      }
                      return Column(
                        children: cards
                            .map((c) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: c,
                                ))
                            .toList(),
                      );
                    },
                  ),

                  if (mySubs.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    const Text(
                      'سجل اشتراكاتك',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: JomlaColors.navyDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...mySubs.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: JomlaCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(Icons.workspace_premium_rounded,
                                  color: JomlaColors.oceanBlue),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${s.planNameAr} (${s.cycleLabelAr})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${JodFormatter.format(s.amount)} • ${s.statusLabelAr}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: JomlaColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              StatusPill(
                                text: s.statusLabelAr,
                                color: s.status == 'active'
                                    ? JomlaColors.success
                                    : s.status == 'cancelled'
                                        ? JomlaColors.danger
                                        : JomlaColors.warning,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
