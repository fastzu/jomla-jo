import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../models/profile.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../documents/invoice_preview_screen.dart';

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
    _tabController = TabController(length: 2, vsync: this);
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

    final totalGmv = JodFormatter.round3(
      orders.fold<double>(0.0, (sum, o) => sum + o.totalAmount),
    );
    final totalCommission = JodFormatter.round3(
      orders.fold<double>(0.0, (sum, o) => sum + o.totalPlatformCommission),
    );

    return Column(
      children: [
        Container(
          color: JomlaColors.surface,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'لوحة الإدارة العليا — Jomla.jo Super Admin',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: JomlaColors.navyDark,
                    ),
                  ),
                  const SizedBox(height: 12),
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
                          label: 'إيرادات عمولة المنصة (5%)',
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
                      return Column(
                        children: cards
                            .map((c) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: c,
                                ))
                            .toList(),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  TabBar(
                    controller: _tabController,
                    labelColor: JomlaColors.oceanBlue,
                    unselectedLabelColor: JomlaColors.textSecondary,
                    indicatorColor: JomlaColors.oceanBlue,
                    tabs: [
                      Tab(
                        icon: const Icon(Icons.fact_check_outlined),
                        text: 'مركز التوثيق (${pendingProfiles.length})',
                      ),
                      Tab(
                        icon: const Icon(Icons.receipt_long_outlined),
                        text: 'طلبات كليك والعمولات (${orders.length})',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Verification Queue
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
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'تم اعتماد حساب "${p.businessName}" بنجاح!'),
                                        backgroundColor: JomlaColors.success,
                                        action: SnackBarAction(
                                          label: 'إشعار واتساب',
                                          textColor: Colors.white,
                                          onPressed: () {
                                            WhatsAppHelper
                                                .sendAccountVerifiedNotification(
                                              phone: p.phone,
                                              fullName: p.fullName,
                                              businessName: p.businessName,
                                              role: p.role,
                                            );
                                          },
                                        ),
                                      ),
                                    );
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
                                child: Row(
                                  children: [
                                    const Icon(Icons.verified_rounded,
                                        color: JomlaColors.success),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${p.businessName} (${p.roleLabelAr})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                            ),
                                          ),
                                          Text(
                                            '${p.fullName} • ${p.phone} • ${p.city}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: JomlaColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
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
                                        backgroundColor: JomlaColors.whatsapp,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 10),
                                      ),
                                      icon: const Icon(Icons.chat_rounded,
                                          size: 16),
                                      label: const Text(
                                        'إشعار التفعيل',
                                        style: TextStyle(fontSize: 12),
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
              ),

              // Tab 2: CliQ Payments & Orders Monitor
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
            ],
          ),
        ),
      ],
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
    final state = context.read<AppState>();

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
                      '${order.paymentLabelAr} • ${order.deliveryLabelAr} (${order.shippingCity ?? "عمّان"})',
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
                children: [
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
