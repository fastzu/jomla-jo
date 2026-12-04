import 'package:flutter/services.dart';
import '../../widgets/jomla_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../models/profile.dart';
import '../../models/wallet.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/assign_driver_dialog.dart';
import '../documents/invoice_preview_screen.dart';
import 'admin_control_tabs.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  Future<void> _showQuickNotifyUserDialog(UserProfile targetUser) async {
    final titleCtrl = TextEditingController(text: 'رسالة خاصة من إدارة جُملة');
    final bodyCtrl = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'إرسال إشعار فوري إلى ${targetUser.businessName}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'عنوان الإشعار'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'نص الرسالة'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال لهاتفه الآن'),
          ),
        ],
      ),
    );
    final t = titleCtrl.text.trim();
    final b = bodyCtrl.text.trim();
    titleCtrl.dispose();
    bodyCtrl.dispose();
    if (sent != true || !mounted || t.isEmpty || b.isEmpty) return;

    final res = await context.read<AppState>().adminSendTargetedNotification(
          title: t,
          body: b,
          targetUserIds: [targetUser.id],
        );
    if (!mounted) return;
    if (res.error == null) {
      JomlaToast.success(context, 'تم إرسال الإشعار إلى ${targetUser.businessName} ✓');
    } else {
      JomlaToast.error(context, res.error!);
    }
  }

  Future<void> _showApprovePayoutDialog(PayoutRequestModel req) async {
    final refCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'تأكيد التحويل البنكي للتاجر',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'المستفيد: ${req.wholesalerName}\nالبنك: ${req.bankName}\nIBAN: ${req.iban}\nالمبلغ: ${JodFormatter.format(req.amount)}',
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: refCtrl,
              decoration: const InputDecoration(
                labelText: 'رقم الحوالة البنكية (مرجع البنك - اختياري)',
                hintText: 'مثال: TRF-2026-9910',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: JomlaColors.success,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد التحويل البنكي ✓'),
          ),
        ],
      ),
    );
    final bankRef = refCtrl.text.trim();
    refCtrl.dispose();
    if (confirmed != true || !mounted) return;

    final err = await context.read<AppState>().adminProcessPayoutRequest(
          requestId: req.id,
          status: 'paid',
          bankReference: bankRef.isEmpty ? null : bankRef,
        );
    if (!mounted) return;
    JomlaToast.show(context, err ?? 'تم تأكيد التحويل البنكي للطلب ${req.wholesalerName} بنجاح ✓', type: err == null ? JomlaToastType.success : JomlaToastType.error);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _viewPrivateDocumentDialog({
    required String title,
    required String bucket,
    required String? storedValue,
  }) {
    final futureUrl = context.read<AppState>().resolveSignedDocumentUrl(
          bucket: bucket,
          storedValue: storedValue,
        );
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FutureBuilder<String?>(
                future: futureUrl,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox(
                      height: 220,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (!snapshot.hasData || snapshot.data == null) {
                    return const SizedBox(
                      height: 140,
                      child: Center(
                        child: Text('لا توجد وثيقة مرفوعة لهذا السجل.'),
                      ),
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: NetworkProductImage(
                      url: snapshot.data,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final profile = state.currentProfile;

    // Strict Admin Role Protection
    if (profile == null || !profile.isAdmin) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: JomlaCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.admin_panel_settings_rounded,
                      size: 48, color: JomlaColors.navyDark),
                  const SizedBox(height: 12),
                  const Text(
                    'لوحة الإدارة العليا (Super Admin)',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'مخصصة لمدير المنصة فقط لمراجعة رخص المهن، إيصالات كليك، وعمولات المنصة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: JomlaColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final pendingProfiles = state.pendingVerificationProfiles;
    final verifiedProfiles = state.allProfiles
        .where((p) => p.isVerified && !p.isAdmin)
        .toList();
    final orders = state.orders;
    final payouts = state.payoutRequests;
    final commPayments = state.commissionPayments;
    final subscriptions = state.subscriptions;
    final pendingWalletCount = state.pendingPayoutRequests.length +
        state.pendingCommissionPayments.length +
        state.pendingSubscriptions.length;

    final totalGmv = JodFormatter.round3(
      orders.fold<double>(0.0, (sum, o) => sum + o.totalAmount),
    );
    final totalCommission = JodFormatter.round3(
      orders.fold<double>(0.0, (sum, o) => sum + o.totalPlatformCommission),
    );

    final adminTabBar = TabBar(
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelColor: JomlaColors.oceanBlue,
      unselectedLabelColor: JomlaColors.textSecondary,
      indicatorColor: JomlaColors.oceanBlue,
      tabs: [
        const Tab(
          icon: Icon(Icons.dashboard_customize_outlined),
          text: 'التحكم والإعدادات',
        ),
        Tab(
          icon: const Icon(Icons.fact_check_outlined),
          text: 'المستخدمون والتوثيق (${pendingProfiles.length})',
        ),
        Tab(
          icon: const Icon(Icons.campaign_outlined),
          text: 'الإشعارات والخصومات (${state.discountCoupons.length})',
        ),
        Tab(
          icon: const Icon(Icons.receipt_long_outlined),
          text: 'الطلبات وكليك (${orders.length})',
        ),
        Tab(
          icon: const Icon(Icons.account_balance_wallet_outlined),
          text: 'المحافظ والبنك ($pendingWalletCount)',
        ),
      ],
    );

    return NestedScrollView(
      headerSliverBuilder: (context, innerBoxIsScrolled) => [
        SliverToBoxAdapter(
          child: Container(
            color: JomlaColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'لوحة الإدارة العليا — Jomla.jo Super Admin',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: JomlaColors.navyDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 720;
                        final cards = [
                          KpiStatCard(
                            label: 'بانتظار التوثيق',
                            value: '${pendingProfiles.length} حساب',
                            icon: Icons.verified_user_outlined,
                            accentColor: JomlaColors.warning,
                            subtitle: 'رخص مهن وسجلات تجارية',
                          ),
                          KpiStatCard(
                            label: 'إجمالي حجم الطلبات',
                            value: JodFormatter.format(totalGmv),
                            icon: Icons.shopping_bag_rounded,
                            accentColor: JomlaColors.oceanBlue,
                            subtitle: '${orders.length} طلب رئيسي',
                          ),
                          KpiStatCard(
                            label: 'إيرادات عمولة المنصة',
                            value: JodFormatter.format(totalCommission),
                            icon: Icons.account_balance_rounded,
                            accentColor: JomlaColors.success,
                            subtitle: 'صافي أرباح المنصة',
                          ),
                        ];

                        if (wide) {
                          return Row(
                            children: cards
                                .map((c) => Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5),
                                        child: c,
                                      ),
                                    ))
                                .toList(),
                          );
                        }
                        // Mobile-friendly horizontal KPI carousel (doesn't eat screen height!)
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: cards
                                .map((c) => SizedBox(
                                      width: 230,
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.only(left: 10),
                                        child: c,
                                      ),
                                    ))
                                .toList(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: PinnedTabBarDelegate(adminTabBar),
        ),
      ],
      body: TabBarView(
        controller: _tabController,
        children: [
              // Tab 1: Full App Control, Analytics & Product Moderation
              const AdminOverviewAndSettingsTab(),

              // Tab 2: Users, Roles, Verification & Suspension
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1060),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (pendingProfiles.isEmpty)
                            JomlaCard(
                              color: JomlaColors.successSoft,
                              child: const Row(
                                children: [
                                  Icon(Icons.check_circle_rounded,
                                      color: JomlaColors.success),
                                  SizedBox(width: 10),
                                  Text(
                                    'ممتاز! لا توجد طلبات توثيق معلّقة حالياً.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: JomlaColors.navyDark,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...pendingProfiles.map(
                              (p) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _VerificationCard(
                                  profile: p,
                                  onViewLicense: () =>
                                      _viewPrivateDocumentDialog(
                                    title: 'رخصة المهن — ${p.businessName}',
                                    bucket: 'licenses',
                                    storedValue: p.licenseImageUrl,
                                  ),
                                  onApprove: () async {
                                    await state.approveProfile(p.id);
                                    if (!context.mounted) return;
                                    JomlaToast.show(context, 'تم اعتماد حساب "${p.businessName}" بنجاح!', type: JomlaToastType.success, actionLabel: 'إشعار واتساب', onAction: () {
                                            WhatsAppHelper
                                                .sendAccountVerifiedNotification(
                                              phone: p.phone,
                                              fullName: p.fullName,
                                              businessName: p.businessName,
                                              role: p.role,
                                            );
                                          });
                                  },
                                  onReject: () => state.rejectProfile(p.id),
                                ),
                              ),
                            ),

                          const SizedBox(height: 18),
                          const Text(
                            'الحسابات الموثّقة (إرسال إشعار واتساب سريع)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...verifiedProfiles.map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: JomlaCard(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          p.isSuspended
                                              ? Icons.block_rounded
                                              : Icons.verified_rounded,
                                          color: p.isSuspended
                                              ? JomlaColors.danger
                                              : JomlaColors.success,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${p.businessName} (${p.roleLabelAr})${p.isSuspended ? " — موقوف" : ""}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14,
                                                ),
                                              ),
                                              Text(
                                                '${p.fullName} • ${p.phone} • ${p.city}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      JomlaColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        DropdownButton<String>(
                                          value: p.role,
                                          underline: const SizedBox(),
                                          items: const [
                                            DropdownMenuItem(
                                                value: 'retailer',
                                                child: Text('صاحب محل')),
                                            DropdownMenuItem(
                                                value: 'wholesaler',
                                                child: Text('تاجر جملة')),
                                            DropdownMenuItem(
                                                value: 'driver',
                                                child: Text('سائق شاحنة')),
                                            DropdownMenuItem(
                                                value: 'admin',
                                                child: Text('مدير')),
                                          ],
                                          onChanged: (newRole) async {
                                            if (newRole == null ||
                                                newRole == p.role) {
                                              return;
                                            }
                                            final err =
                                                await state.adminManageUser(
                                              userId: p.id,
                                              role: newRole,
                                            );
                                            if (!context.mounted) return;
                                            if (err == null) {
                                              JomlaToast.success(context,
                                                  'تم تغيير دور ${p.businessName} بنجاح ✓');
                                            } else {
                                              JomlaToast.error(context, err);
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              _showQuickNotifyUserDialog(p),
                                          icon: const Icon(
                                              Icons.notifications_active_outlined,
                                              size: 16),
                                          label: const Text('إرسال إشعار له'),
                                        ),
                                        OutlinedButton.icon(
                                          onPressed: () async {
                                            final err =
                                                await state.adminManageUser(
                                              userId: p.id,
                                              isSuspended: !p.isSuspended,
                                            );
                                            if (!context.mounted) return;
                                            if (err == null) {
                                              JomlaToast.info(
                                                context,
                                                p.isSuspended
                                                    ? 'تم فك إيقاف ${p.businessName}'
                                                    : 'تم إيقاف حساب ${p.businessName} مؤقتاً',
                                              );
                                            } else {
                                              JomlaToast.error(context, err);
                                            }
                                          },
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: p.isSuspended
                                                ? JomlaColors.success
                                                : JomlaColors.danger,
                                          ),
                                          icon: Icon(
                                            p.isSuspended
                                                ? Icons.check_circle_outline
                                                : Icons.block_rounded,
                                            size: 16,
                                          ),
                                          label: Text(p.isSuspended
                                              ? 'إعادة التفعيل'
                                              : 'إيقاف الحساب'),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () {
                                            WhatsAppHelper
                                                .sendAccountVerifiedNotification(
                                              phone: p.phone,
                                              fullName: p.fullName,
                                              businessName: p.businessName,
                                              role: p.role,
                                            );
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                JomlaColors.whatsapp,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 10),
                                          ),
                                          icon: const Icon(Icons.chat_rounded,
                                              size: 16),
                                          label: const Text(
                                            'واتساب',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      ],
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
              ),

              // Tab 3: Targeted Notifications & Discount Coupons (Custom Date Range!)
              const AdminCampaignsAndDiscountsTab(),

              // Tab 4: CliQ Payments & Orders Monitor
              ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final ord = orders[index];
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1060),
                      child: _AdminOrderCard(
                        order: ord,
                        onViewReceipt: () => _viewPrivateDocumentDialog(
                          title: 'إيصال تحويل CliQ — ${ord.orderNumber}',
                          bucket: 'receipts',
                          storedValue: ord.paymentProofUrl,
                        ),
                      ),
                    ),
                  );
                },
              ),

              // Tab 3: Wholesaler Bank Payouts & COD Commission Settlements
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1060),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'طلبات سحب أرباح التجار إلى البنوك (من حساب الشركة)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (payouts.isEmpty)
                            const JomlaCard(
                              child: Text(
                                'لا توجد طلبات سحب بنكية حالياً.',
                                style:
                                    TextStyle(color: JomlaColors.textSecondary),
                              ),
                            )
                          else
                            ...payouts.map(
                              (req) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: JomlaCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${req.wholesalerName} — ${JodFormatter.format(req.amount)}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 15.5,
                                                    color: JomlaColors.navyDark,
                                                  ),
                                                ),
                                                Text(
                                                  '${req.bankName} • صاحب الحساب: ${req.accountHolderName}',
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    color: JomlaColors
                                                        .textSecondary,
                                                  ),
                                                ),
                                                Text(
                                                  'IBAN: ${req.iban}${req.cliqAlias != null ? " • CliQ: ${req.cliqAlias}" : ""}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        JomlaColors.oceanBlue,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          StatusPill(
                                            text: req.statusLabelAr,
                                            color: req.status == 'paid'
                                                ? JomlaColors.success
                                                : req.status == 'rejected'
                                                    ? JomlaColors.danger
                                                    : JomlaColors.warning,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () {
                                              Clipboard.setData(
                                                ClipboardData(text: req.iban),
                                              );
                                              JomlaToast.show(context, 'تم نسخ رقم الـ IBAN ✓', type: JomlaToastType.info);
                                            },
                                            icon: const Icon(Icons.copy_rounded,
                                                size: 16),
                                            label: const Text('نسخ IBAN'),
                                          ),
                                          if (req.status == 'pending' ||
                                              req.status == 'processing') ...[
                                            ElevatedButton.icon(
                                              onPressed: () =>
                                                  _showApprovePayoutDialog(req),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    JomlaColors.success,
                                                foregroundColor: Colors.white,
                                              ),
                                              icon: const Icon(
                                                  Icons.check_circle_rounded,
                                                  size: 17),
                                              label: const Text(
                                                  'تم التحويل البنكي'),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () async {
                                                await state
                                                    .adminProcessPayoutRequest(
                                                  requestId: req.id,
                                                  status: 'rejected',
                                                );
                                              },
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    JomlaColors.danger,
                                              ),
                                              icon: const Icon(
                                                  Icons.cancel_outlined,
                                                  size: 17),
                                              label: const Text('رفض'),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          const SizedBox(height: 20),
                          const Text(
                            'دفعات سداد عمولة طلبات الكاش (COD) من التجار',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (commPayments.isEmpty)
                            const JomlaCard(
                              child: Text(
                                'لا توجد دفعات عمولة مرسلة حالياً.',
                                style:
                                    TextStyle(color: JomlaColors.textSecondary),
                              ),
                            )
                          else
                            ...commPayments.map(
                              (cp) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: JomlaCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        '${cp.wholesalerName} — ${JodFormatter.format(cp.amount)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'الطريقة: ${cp.paymentMethod == "card" ? "بطاقة / فيزا" : "تحويل كليك (CliQ)"} • ${cp.statusLabelAr}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: JomlaColors.textSecondary,
                                        ),
                                      ),
                                      if (cp.receiptUrl != null ||
                                          cp.status == 'pending')
                                        const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (cp.receiptUrl != null)
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  _viewPrivateDocumentDialog(
                                                title:
                                                    'إيصال سداد عمولة — ${cp.wholesalerName}',
                                                bucket: 'receipts',
                                                storedValue: cp.receiptUrl,
                                              ),
                                              icon: const Icon(
                                                  Icons.receipt_long_rounded,
                                                  size: 16),
                                              label: const Text('فحص الإيصال'),
                                            ),
                                          if (cp.status == 'pending') ...[
                                            ElevatedButton.icon(
                                              onPressed: () async {
                                                await state
                                                    .adminVerifyCommissionPayment(
                                                  paymentId: cp.id,
                                                  status: 'paid',
                                                );
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    JomlaColors.success,
                                                foregroundColor: Colors.white,
                                              ),
                                              icon: const Icon(
                                                  Icons.verified_rounded,
                                                  size: 16),
                                              label:
                                                  const Text('تأكيد الاستلام'),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () async {
                                                await state
                                                    .adminVerifyCommissionPayment(
                                                  paymentId: cp.id,
                                                  status: 'rejected',
                                                );
                                              },
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    JomlaColors.danger,
                                              ),
                                              icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 16),
                                              label: const Text('رفض'),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          const SizedBox(height: 20),
                          const Text(
                            'طلبات اشتراكات الباقات (كليك / فيزا)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (subscriptions.isEmpty)
                            const JomlaCard(
                              child: Text(
                                'لا توجد طلبات اشتراك حالياً.',
                                style:
                                    TextStyle(color: JomlaColors.textSecondary),
                              ),
                            )
                          else
                            ...subscriptions.map(
                              (sub) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: JomlaCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        '${sub.userBusinessName} — ${sub.planNameAr} (${sub.cycleLabelAr})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${JodFormatter.format(sub.amount)} • ${sub.paymentMethod == "card" ? "فيزا" : "كليك"} • ${sub.statusLabelAr}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: JomlaColors.textSecondary,
                                        ),
                                      ),
                                      if (sub.receiptUrl != null ||
                                          sub.status == 'pending')
                                        const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (sub.receiptUrl != null)
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  _viewPrivateDocumentDialog(
                                                title:
                                                    'إيصال اشتراك — ${sub.userBusinessName}',
                                                bucket: 'receipts',
                                                storedValue: sub.receiptUrl,
                                              ),
                                              icon: const Icon(
                                                  Icons.receipt_long_rounded,
                                                  size: 16),
                                              label: const Text('فحص الإيصال'),
                                            ),
                                          if (sub.status == 'pending') ...[
                                            ElevatedButton.icon(
                                              onPressed: () async {
                                                await state
                                                    .adminActivateSubscription(
                                                  subId: sub.id,
                                                  approve: true,
                                                );
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    JomlaColors.success,
                                                foregroundColor: Colors.white,
                                              ),
                                              icon: const Icon(
                                                  Icons.verified_rounded,
                                                  size: 16),
                                              label: const Text('تفعيل الباقة'),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () async {
                                                await state
                                                    .adminActivateSubscription(
                                                  subId: sub.id,
                                                  approve: false,
                                                );
                                              },
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    JomlaColors.danger,
                                              ),
                                              icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 16),
                                              label: const Text('رفض'),
                                            ),
                                          ],
                                        ],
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
              ),
            ],
          ),
    );
  }
}

class _VerificationCard extends StatelessWidget {
  final UserProfile profile;
  final VoidCallback onViewLicense;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _VerificationCard({
    required this.profile,
    required this.onViewLicense,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return JomlaCard(
      border: Border.all(
        color: JomlaColors.warning.withValues(alpha: 0.45),
        width: 1.4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: JomlaColors.warningSoft,
                child: Icon(
                  profile.isWholesaler
                      ? Icons.warehouse_rounded
                      : Icons.storefront_rounded,
                  color: JomlaColors.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.businessName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                    Text(
                      '${profile.fullName} • ${profile.phone} • ${profile.city}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: JomlaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                text: profile.roleLabelAr,
                color: JomlaColors.oceanBlue,
              ),
            ],
          ),
          if (profile.addressDetails != null &&
              profile.addressDetails!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'العنوان: ${profile.addressDetails}',
              style: const TextStyle(
                fontSize: 12.5,
                color: JomlaColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onViewLicense,
                icon: const Icon(Icons.image_search_rounded, size: 18),
                label: const Text('معاينة صورة الرخصة'),
              ),
              ElevatedButton.icon(
                onPressed: onApprove,
                style: ElevatedButton.styleFrom(
                  backgroundColor: JomlaColors.success,
                ),
                icon: const Icon(Icons.check_circle_rounded, size: 18),
                label: const Text('اعتماد الحساب (Approve)'),
              ),
              OutlinedButton.icon(
                onPressed: onReject,
                style: OutlinedButton.styleFrom(
                  foregroundColor: JomlaColors.danger,
                  side: const BorderSide(color: JomlaColors.danger),
                ),
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('رفض'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminOrderCard extends StatelessWidget {
  final MasterOrderModel order;
  final VoidCallback onViewReceipt;

  const _AdminOrderCard({
    required this.order,
    required this.onViewReceipt,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final orderInvites = state.invitationsForOrder(order.id);
    final latestInvite = orderInvites.isNotEmpty ? orderInvites.first : null;

    return JomlaCard(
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
                      '${order.orderNumber} — ${order.retailerBusinessName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${order.paymentLabelAr} (${order.paymentStatusLabelAr}) • ${order.deliveryLabelAr} (${order.shippingCity ?? "عمّان"})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: JomlaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              DropdownButton<String>(
                value: order.status,
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: 'pending', child: Text('بانتظار التأكيد')),
                  DropdownMenuItem(value: 'processing', child: Text('قيد التجهيز')),
                  DropdownMenuItem(value: 'shipped', child: Text('تم الشحن')),
                  DropdownMenuItem(value: 'delivered', child: Text('تم التسليم')),
                  DropdownMenuItem(value: 'cancelled', child: Text('ملغي')),
                ],
                onChanged: (v) {
                  if (v != null) state.updateMasterOrderStatus(order.id, v);
                },
              ),
            ],
          ),
          const Divider(height: 18),
          ...order.subOrders.map(
            (sub) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '• ${sub.wholesalerName} (${sub.statusLabelAr})',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                  Text(
                    'عمولة: ${JodFormatter.format(sub.commissionAmount)} | صافي للتاجر: ${JodFormatter.format(sub.wholesalerPayout)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: JomlaColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'الإجمالي: ${JodFormatter.format(order.totalAmount)} | عمولة المنصة: ${JodFormatter.format(order.totalPlatformCommission)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: JomlaColors.oceanBlue,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (order.deliveryMethod == 'delivery' &&
                      order.status != 'delivered' &&
                      order.status != 'cancelled')
                    ElevatedButton.icon(
                      onPressed: () => AssignDriverInvitationDialog.show(
                        context,
                        orderId: order.id,
                        orderNumber: order.orderNumber,
                        shippingCity: order.shippingCity ?? 'عمّان',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: JomlaColors.navyDark,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.local_shipping_rounded, size: 17),
                      label: Text(
                        latestInvite != null
                            ? 'تعيين سائق (${latestInvite.statusLabelAr})'
                            : 'تعيين سائق (إرسال دعوة)',
                      ),
                    ),
                  if (order.effectiveGoogleMapsUrl != null)
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(order.effectiveGoogleMapsUrl!),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.map_rounded, size: 17),
                      label: const Text('موقع Google Maps'),
                    ),
                  if (order.paymentMethod == 'cliq')
                    ElevatedButton.icon(
                      onPressed: onViewReceipt,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: JomlaColors.navyDark,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      icon: const Icon(Icons.receipt_long_rounded, size: 17),
                      label: const Text('فحص إيصال CliQ'),
                    ),
                  if (order.paymentMethod == 'cliq' &&
                      order.paymentStatus != 'paid')
                    ElevatedButton.icon(
                      onPressed: () async {
                        await state.confirmOrderPayment(order.id);
                        if (!context.mounted) return;
                        JomlaToast.show(context, 'تم تأكيد استلام تحويل كليك للطلب ${order.orderNumber} وتحويله للتجهيز ✓', type: JomlaToastType.success);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: JomlaColors.success,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      icon: const Icon(Icons.verified_rounded, size: 17),
                      label: const Text('تأكيد استلام كليك'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => InvoicePreviewScreen(order: order),
                        ),
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                    label: const Text('الفاتورة'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
