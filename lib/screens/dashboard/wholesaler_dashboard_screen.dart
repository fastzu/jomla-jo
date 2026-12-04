import 'dart:typed_data';
import '../../widgets/jomla_toast.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/profile.dart';
import '../../services/excel_import_service.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/assign_driver_dialog.dart';
import '../../widgets/cancel_countdown_button.dart';
import '../../widgets/wholesaler_sales_chart.dart';
import '../auth/auth_screen.dart';
import '../documents/packing_slip_preview_screen.dart';
import '../subscriptions/subscriptions_screen.dart';
import '../wallet/wallet_screen.dart';
import '../wholesaler/wholesaler_profile_screen.dart';

class WholesalerDashboardScreen extends StatefulWidget {
  final VoidCallback onOpenCart;

  const WholesalerDashboardScreen({super.key, required this.onOpenCart});

  @override
  State<WholesalerDashboardScreen> createState() =>
      _WholesalerDashboardScreenState();
}

class _WholesalerDashboardScreenState extends State<WholesalerDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openAddProductDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddProductSheet(),
    );
  }

  void _openEditProfileDialog(UserProfile profile) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditWholesalerProfileSheet(profile: profile),
    );
  }

  Future<void> _downloadExcelTemplate() async {
    try {
      final bytes = ExcelImportService.buildTemplateXlsx();
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'حفظ قالب إكسل لمنتجات جُملة',
        fileName: 'jomla_products_template.xlsx',
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        bytes: bytes,
      );
      if (!mounted) return;
      if (savedPath != null || bytes.isNotEmpty) {
        JomlaToast.show(context, 'تم تجهيز قالب الإكسل (jomla_products_template.xlsx). عبّئ منتجاتك ثم اضغط "استيراد من إكسل".', type: JomlaToastType.success);
      }
    } catch (e) {
      if (!mounted) return;
      JomlaToast.show(context, 'تعذر حفظ قالب الإكسل: $e', type: JomlaToastType.error);
    }
  }

  Future<void> _pickAndImportExcel() async {
    final state = context.read<AppState>();
    final profile = state.currentProfile;
    if (profile == null) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'csv'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      if (!mounted) return;
      JomlaToast.show(context, 'تعذر قراءة محتوى الملف المختار.', type: JomlaToastType.error);
      return;
    }

    final parsed = ExcelImportService.parseFile(
      bytes: bytes,
      fileName: file.name,
      wholesalerId: profile.id,
      categories: state.categories,
    );

    if (!mounted) return;
    _showExcelPreviewDialog(file.name, parsed);
  }

  void _showExcelPreviewDialog(String fileName, ExcelImportResult parsed) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.table_view_rounded, color: JomlaColors.oceanBlue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'معاينة استيراد إكسل ($fileName)',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StatusPill(
                  text:
                      'منتجات جاهزة للنشر: ${parsed.validProducts.length} | أخطاء: ${parsed.errors.length}',
                  color: parsed.validProducts.isNotEmpty
                      ? JomlaColors.success
                      : JomlaColors.danger,
                ),
                if (parsed.errors.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: JomlaColors.dangerSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: parsed.errors
                          .take(5)
                          .map((e) => Text(
                                '• $e',
                                style: const TextStyle(
                                  color: JomlaColors.danger,
                                  fontSize: 12,
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                ],
                if (parsed.validProducts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'المنتجات التي ستُنشر مباشرة على بروفايلك:',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  ...parsed.validProducts.take(10).map(
                        (p) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.check_circle_outline,
                              color: JomlaColors.success, size: 19),
                          title: Text(
                            p.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          subtitle: Text(
                            '${p.unitType} • MOQ: ${p.moq} • المخزون: ${p.stockQuantity}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing: Text(
                            JodFormatter.format(p.pricePerUnit),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: JomlaColors.oceanBlue,
                            ),
                          ),
                        ),
                      ),
                  if (parsed.validProducts.length > 10)
                    Text(
                      '... و ${parsed.validProducts.length - 10} منتج آخر',
                      style: const TextStyle(
                        fontSize: 12,
                        color: JomlaColors.textSecondary,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          if (parsed.validProducts.isNotEmpty)
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  final count = await context
                      .read<AppState>()
                      .bulkImportProducts(parsed.validProducts);
                  if (!mounted) return;
                  JomlaToast.show(context, 'تم نشر $count منتج من الإكسل على بروفايلك بنجاح!', type: JomlaToastType.success);
                } catch (e) {
                  if (!mounted) return;
                  JomlaToast.show(context, 'فشل رفع المنتجات: $e', type: JomlaToastType.error);
                }
              },
              icon: const Icon(Icons.cloud_upload_rounded, size: 18),
              label: Text('نشر ${parsed.validProducts.length} منتج بكبسة زر'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final profile = state.currentProfile;

    // Role-based route protection
    if (profile == null || (!profile.isWholesaler && !profile.isAdmin)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: JomlaCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_person_rounded,
                      size: 48, color: JomlaColors.oceanBlue),
                  const SizedBox(height: 12),
                  const Text(
                    'لوحة تحكم تاجر الجملة محمية بالصلاحيات',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'هذه الصفحة مخصصة لحسابات تجار الجملة المعتمدين لإدارة بروفايل المستودع، استيراد المنتجات من إكسل، ومتابعة الطلبات الفرعية.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: JomlaColors.textSecondary),
                  ),
                  if (profile == null) ...[
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AuthScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.login_rounded),
                      label: const Text('تسجيل الدخول بحساب تاجر جملة'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (!profile.isVerified && !profile.isAdmin) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: JomlaCard(
              color: JomlaColors.warningSoft,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.hourglass_top_rounded,
                      size: 48, color: JomlaColors.warning),
                  SizedBox(height: 12),
                  Text(
                    'حساب المستودع قيد المراجعة والتوثيق',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'فور اعتماد رخصة المهن من قبل إدارة جُملة ستتمكن من نشر منتجاتك واستيراد ملفات الإكسل.',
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

    final myProducts = state.myWholesalerProducts;
    final mySubOrders = state.myWholesalerSubOrders;
    final incomingSubOrders =
        mySubOrders.where((s) => !s.isCompletedOrArchived).toList();
    final historySubOrders =
        mySubOrders.where((s) => s.isCompletedOrArchived).toList();

    final nonCancelledOrders =
        mySubOrders.where((s) => s.status != 'cancelled').toList();
    final grossSales = JodFormatter.round3(
      nonCancelledOrders.fold<double>(0.0, (sum, s) => sum + s.subtotal),
    );
    final totalCommission = JodFormatter.round3(
      nonCancelledOrders.fold<double>(
          0.0, (sum, s) => sum + s.commissionAmount),
    );
    final netPayout = JodFormatter.round3(
      nonCancelledOrders.fold<double>(
          0.0, (sum, s) => sum + s.wholesalerPayout),
    );

    final wholesalerTabBar = TabBar(
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.center,
      labelColor: JomlaColors.oceanBlue,
      unselectedLabelColor: JomlaColors.textSecondary,
      indicatorColor: JomlaColors.oceanBlue,
      tabs: [
        Tab(
          icon: const Icon(Icons.inventory_2_outlined),
          text: 'منتجات بروفايلي (${myProducts.length})',
        ),
        Tab(
          icon: const Icon(Icons.notifications_active_outlined),
          text: 'الطلبات الواردة (${incomingSubOrders.length})',
        ),
        Tab(
          icon: const Icon(Icons.history_rounded),
          text: 'سجل الطلبات (${historySubOrders.length})',
        ),
        const Tab(
          icon: Icon(Icons.bar_chart_rounded),
          text: 'المبيعات والرسوم',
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
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'لوحة تاجر الجملة — ${profile.businessName}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                            Text(
                              '${profile.city} • الحد الأدنى للطلب: ${JodFormatter.format(profile.minOrderAmount)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: JomlaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const WalletScreen(),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: JomlaColors.navyDark,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 18,
                              ),
                              label: const Text('المحفظة وسحب الأرباح'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  ManageCompanyDriversDialog.show(context),
                              icon: const Icon(
                                Icons.local_shipping_rounded,
                                size: 18,
                              ),
                              label: Text(
                                'سائقو الشركة (${state.myAcceptedCompanyDriverIds.length})',
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const SubscriptionsScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.workspace_premium_rounded,
                                size: 18,
                              ),
                              label: const Text('الاشتراكات'),
                            ),
                            ElevatedButton.icon(
                              onPressed: _openAddProductDialog,
                              icon: const Icon(Icons.add_box_rounded, size: 18),
                              label: const Text('إضافة منتج'),
                            ),
                            ElevatedButton.icon(
                              onPressed: state.isLoading
                                  ? null
                                  : _pickAndImportExcel,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: JomlaColors.success,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.upload_file_rounded,
                                  size: 18),
                              label: const Text('استيراد من إكسل'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _downloadExcelTemplate,
                              icon:
                                  const Icon(Icons.download_rounded, size: 17),
                              label: const Text('قالب إكسل'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => WholesalerProfileScreen(
                                      wholesalerId: profile.id,
                                      onOpenCart: widget.onOpenCart,
                                    ),
                                  ),
                                );
                              },
                              icon:
                                  const Icon(Icons.storefront_rounded, size: 17),
                              label: const Text('بروفايلي العام'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _openEditProfileDialog(profile),
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              label: const Text('تعديل البروفايل'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 720;
                        final cards = [
                          KpiStatCard(
                            label: 'إجمالي المبيعات',
                            value: JodFormatter.format(grossSales),
                            icon: Icons.trending_up_rounded,
                            accentColor: JomlaColors.oceanBlue,
                            subtitle: '${mySubOrders.length} طلب فرعي',
                          ),
                          KpiStatCard(
                            label: 'عمولة المنصة',
                            value: JodFormatter.format(totalCommission),
                            icon: Icons.percent_rounded,
                            accentColor: JomlaColors.warning,
                            subtitle: 'رسوم التشغيل والتسويق',
                          ),
                          KpiStatCard(
                            label: 'صافي المستحقات',
                            value: JodFormatter.format(netPayout),
                            icon: Icons.account_balance_wallet_rounded,
                            accentColor: JomlaColors.success,
                            subtitle: 'جاهز للتسوية المالية',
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
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: cards
                                .map((c) => SizedBox(
                                      width: 225,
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
          delegate: PinnedTabBarDelegate(wholesalerTabBar),
        ),
      ],
      body: TabBarView(
        controller: _tabController,
        children: [
              // Tab 1: Products + Inline Quick Edit
              myProducts.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.inventory_2_outlined,
                                size: 48, color: JomlaColors.oceanBlue),
                            const SizedBox(height: 10),
                            const Text(
                              'لا توجد منتجات على بروفايلك بعد',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'أضف منتجك الأول يدوياً أو ارفع كامل كتالوجك من ملف إكسل بكبسة زر.',
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: JomlaColors.textSecondary),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: _pickAndImportExcel,
                                  icon: const Icon(Icons.upload_file_rounded),
                                  label: const Text('استيراد من إكسل'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _openAddProductDialog,
                                  icon: const Icon(Icons.add_box_outlined),
                                  label: const Text('إضافة منتج يدوياً'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: myProducts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1060),
                            child: _InlineEditableProductRow(
                              product: myProducts[index],
                            ),
                          ),
                        );
                      },
                    ),

              // Tab 2: Active Incoming Sub-Orders (moves to History once completed/cancelled)
              incomingSubOrders.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'لا توجد طلبات واردة قيد التجهيز حالياً. الطلبات المنتهية تنتقل تلقائياً إلى "سجل الطلبات".',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: incomingSubOrders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1060),
                            child: _WholesalerSubOrderCard(
                              subOrder: incomingSubOrders[index],
                            ),
                          ),
                        );
                      },
                    ),

              // Tab 3: Completed & Cancelled Order History
              historySubOrders.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'سجل الطلبات فارغ حالياً. عند تسليم أي طلب للشحن أو إلغائه سينتقل تلقائياً إلى هنا.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: historySubOrders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1060),
                            child: _WholesalerSubOrderCard(
                              subOrder: historySubOrders[index],
                            ),
                          ),
                        );
                      },
                    ),

              // Tab 4: Interactive Sales Analytics & Custom Date Chart
              WholesalerSalesChart(subOrders: mySubOrders),
            ],
          ),
    );
  }
}

class _InlineEditableProductRow extends StatefulWidget {
  final ProductModel product;

  const _InlineEditableProductRow({required this.product});

  @override
  State<_InlineEditableProductRow> createState() =>
      _InlineEditableProductRowState();
}

class _InlineEditableProductRowState extends State<_InlineEditableProductRow> {
  late TextEditingController _priceCtrl;
  late TextEditingController _stockCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _priceCtrl = TextEditingController(
      text: JodFormatter.formatNumber(widget.product.pricePerUnit),
    );
    _stockCtrl = TextEditingController(
      text: '${widget.product.stockQuantity}',
    );
  }

  @override
  void didUpdateWidget(covariant _InlineEditableProductRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.pricePerUnit != widget.product.pricePerUnit) {
      _priceCtrl.text = JodFormatter.formatNumber(widget.product.pricePerUnit);
    }
    if (oldWidget.product.stockQuantity != widget.product.stockQuantity) {
      _stockCtrl.text = '${widget.product.stockQuantity}';
    }
  }

  @override
  void dispose() {
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveQuickUpdate() async {
    final price = double.tryParse(_priceCtrl.text.trim());
    final stock = int.tryParse(_stockCtrl.text.trim());
    if (price == null || stock == null) return;

    setState(() => _saving = true);
    await context.read<AppState>().quickUpdateProduct(
          productId: widget.product.id,
          pricePerUnit: price,
          stockQuantity: stock,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    JomlaToast.show(context, 'تم تحديث "${widget.product.title}" — السعر: ${JodFormatter.format(price)} | المخزون: $stock', type: JomlaToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return JomlaCard(
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 680;
          final productMeta = Row(
            children: [
              NetworkProductImage(
                url: p.images.isNotEmpty ? p.images.first : null,
                width: 62,
                height: 62,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${p.unitType} • MOQ: ${p.moq} • SKU: ${p.skuCode}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: JomlaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final inlineControls = Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _priceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'السعر (د.أ)',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _stockCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'المخزون',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: _saving ? null : _saveQuickUpdate,
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_rounded, size: 18),
                label: const Text('حفظ'),
              ),
            ],
          );

          if (isWide) {
            return Row(
              children: [
                Expanded(flex: 5, child: productMeta),
                const SizedBox(width: 16),
                Expanded(flex: 5, child: inlineControls),
              ],
            );
          }
          return Column(
            children: [
              productMeta,
              const SizedBox(height: 12),
              inlineControls,
            ],
          );
        },
      ),
    );
  }
}

class _WholesalerSubOrderCard extends StatelessWidget {
  final SubOrderModel subOrder;

  const _WholesalerSubOrderCard({required this.subOrder});

  Color _statusColor(String status) {
    switch (status) {
      case 'handed_to_shipping':
        return JomlaColors.success;
      case 'packed':
        return JomlaColors.oceanBlue;
      default:
        return JomlaColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final orderInvites = state.invitationsForOrder(subOrder.parentOrderId);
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
                      'طلب فرعي ${subOrder.shortCode} (الطلب: ${subOrder.parentOrderNumber})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      'الوجهة: ${subOrder.shippingCity} • ${subOrder.deliveryMethod == "pickup" ? "استلام من المستودع" : "توصيل مجمّع"}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: JomlaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                text: subOrder.statusLabelAr,
                color: _statusColor(subOrder.status),
              ),
            ],
          ),
          const Divider(height: 18),
          ...subOrder.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined,
                      size: 16, color: JomlaColors.oceanBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${item.productTitle} (${item.unitType})',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                  Text(
                    '× ${item.quantity}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: JomlaColors.navyDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: JomlaColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text(
                  'الإجمالي: ${JodFormatter.format(subOrder.subtotal)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                Text(
                  'العمولة 5%: ${JodFormatter.format(subOrder.commissionAmount)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: JomlaColors.warning,
                  ),
                ),
                Text(
                  'صافي مستحقاتك: ${JodFormatter.format(subOrder.wholesalerPayout)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: JomlaColors.success,
                  ),
                ),
              ],
            ),
          ),
          if (subOrder.paymentMethod == 'cheque') ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: subOrder.chequeStatus == 'agreed' ||
                        subOrder.chequeStatus == 'cleared'
                    ? JomlaColors.successSoft
                    : JomlaColors.warningSoft.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: subOrder.chequeStatus == 'agreed' ||
                          subOrder.chequeStatus == 'cleared'
                      ? JomlaColors.success
                      : JomlaColors.warning,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '💳 دفع بشيك بنكي مؤجّل — ${subOrder.chequeBankName ?? ""}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: JomlaColors.navyDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'تاريخ الاستحقاق: ${subOrder.chequeDueDate != null ? DateFormat('yyyy-MM-dd').format(subOrder.chequeDueDate!) : "-"}'
                    '${subOrder.chequeNumber != null ? " • رقم الشيك: ${subOrder.chequeNumber}" : ""}'
                    '\nالعمولة (${JodFormatter.format(subOrder.commissionAmount)}) تُخصم تلقائياً عند حلول تاريخ استحقاق الشيك فقط.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: JomlaColors.navyDark,
                      height: 1.4,
                    ),
                  ),
                  if (subOrder.chequeNotes != null &&
                      subOrder.chequeNotes!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'ملاحظة العميل: ${subOrder.chequeNotes}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: JomlaColors.textSecondary,
                      ),
                    ),
                  ],
                  if (subOrder.chequeVerificationStatus != null &&
                      subOrder.chequeVerificationStatus != 'unverified') ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: subOrder.chequeVerificationStatus == 'verified'
                            ? JomlaColors.successSoft
                            : subOrder.chequeVerificationStatus == 'rejected'
                                ? JomlaColors.dangerSoft
                                : JomlaColors.warningSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            subOrder.chequeVerificationStatus == 'verified'
                                ? Icons.verified_user_rounded
                                : Icons.gpp_maybe_rounded,
                            size: 17,
                            color: subOrder.chequeVerificationStatus ==
                                    'verified'
                                ? JomlaColors.success
                                : subOrder.chequeVerificationStatus ==
                                        'rejected'
                                    ? JomlaColors.danger
                                    : JomlaColors.warning,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'فحص أصالة الشيك (${subOrder.chequeVerificationScore ?? 0}%): ${subOrder.chequeVerificationNotes ?? ""}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (subOrder.chequeStatus == 'proposed')
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () async {
                            final err = await state.wholesalerRespondCheque(
                              orderId: subOrder.parentOrderId,
                              action: 'agree',
                            );
                            if (!context.mounted) return;
                            if (err == null) {
                              JomlaToast.success(context,
                                  'تمت الموافقة على الشيك وتثبيت تاريخ استحقاقه ✓');
                            } else {
                              JomlaToast.error(context, err);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: JomlaColors.success,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.check_circle_rounded, size: 17),
                          label: const Text('قبول الشيك والاتفاق'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _openCounterChequeDateDialog(context, state),
                          icon: const Icon(Icons.event_repeat_rounded, size: 17),
                          label: const Text('اقتراح تاريخ استحقاق آخر'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final err = await state.wholesalerRespondCheque(
                              orderId: subOrder.parentOrderId,
                              action: 'reject',
                            );
                            if (!context.mounted) return;
                            if (err == null) {
                              JomlaToast.warning(
                                  context, 'تم رفض الشيك وإلغاء الطلب.');
                            } else {
                              JomlaToast.error(context, err);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: JomlaColors.danger,
                          ),
                          icon: const Icon(Icons.cancel_outlined, size: 17),
                          label: const Text('رفض الشيك'),
                        ),
                      ],
                    )
                  else if (subOrder.chequeStatus == 'counter_proposed')
                    Text(
                      '⏳ تم إرسال تاريخ استحقاق مقترح (${subOrder.chequeCounterDueDate != null ? DateFormat('yyyy-MM-dd').format(subOrder.chequeCounterDueDate!) : ""}) — بانتظار موافقة العميل.',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: JomlaColors.oceanBlue,
                      ),
                    )
                  else if (subOrder.chequeStatus == 'agreed')
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          '✅ تم الاتفاق على الشيك وتاريخ الاستحقاق',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: JomlaColors.success,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final err = await state.wholesalerRespondCheque(
                              orderId: subOrder.parentOrderId,
                              action: 'clear',
                            );
                            if (!context.mounted) return;
                            if (err == null) {
                              JomlaToast.success(
                                  context, 'تم تسجيل صرف الشيك بنجاح ✓');
                            } else {
                              JomlaToast.error(context, err);
                            }
                          },
                          icon: const Icon(Icons.verified_rounded, size: 16),
                          label: const Text('تأكيد صرف الشيك'),
                        ),
                      ],
                    )
                  else if (subOrder.chequeStatus == 'cleared')
                    const Text(
                      '✅ تم صرف الشيك بالكامل',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: JomlaColors.success,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (subOrder.status == 'cancelled' &&
              subOrder.cancellationReason != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: JomlaColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'سبب الإلغاء: ${subOrder.cancellationReason}',
                style: const TextStyle(
                  color: JomlaColors.danger,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
          if (subOrder.replacementProductTitle != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: JomlaColors.warningSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'المنتج البديل المقترح: ${subOrder.replacementProductTitle} '
                '(${subOrder.replacementStatus == "accepted" ? "قبله الزبون ✓" : subOrder.replacementStatus == "rejected" ? "رفضه الزبون" : "بانتظار رد الزبون"})',
                style: const TextStyle(
                  color: JomlaColors.navyDark,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
          if (subOrder.driverName != null &&
              subOrder.driverName!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: JomlaColors.successSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: JomlaColors.success.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_shipping_rounded,
                      size: 18, color: JomlaColors.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '🚛 السائق المستلم للشحنة: ${subOrder.driverName} — يظهر موقعه مباشرة على البروجرس',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: JomlaColors.navyDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (latestInvite != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: latestInvite.isAccepted
                    ? JomlaColors.successSoft
                    : latestInvite.isRejected
                        ? JomlaColors.dangerSoft
                        : JomlaColors.iceTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_shipping_rounded,
                    size: 17,
                    color: latestInvite.isAccepted
                        ? JomlaColors.success
                        : latestInvite.isRejected
                            ? JomlaColors.danger
                            : JomlaColors.oceanBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'دعوة السائق (${latestInvite.driverName}): ${latestInvite.statusLabelAr}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: JomlaColors.navyDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (subOrder.status != 'cancelled' &&
                  subOrder.deliveryMethod == 'delivery')
                ElevatedButton.icon(
                  onPressed: () => AssignDriverInvitationDialog.show(
                    context,
                    orderId: subOrder.parentOrderId,
                    orderNumber: subOrder.parentOrderNumber,
                    shippingCity: subOrder.shippingCity,
                    subOrderId: subOrder.id,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: JomlaColors.navyDark,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                  label: const Text('تعيين سائق (دعوة)'),
                ),
              if (subOrder.status != 'cancelled') ...[
                _WorkflowChip(
                  label: 'طلب جديد',
                  active: subOrder.status == 'new',
                  onTap: () => state.updateSubOrderStatus(subOrder.id, 'new'),
                ),
                _WorkflowChip(
                  label: 'تم التجهيز',
                  active: subOrder.status == 'packed',
                  onTap: () => state.updateSubOrderStatus(subOrder.id, 'packed'),
                ),
                _WorkflowChip(
                  label: 'سُلم لشركة الشحن',
                  active: subOrder.status == 'handed_to_shipping',
                  onTap: () => state.updateSubOrderStatus(
                      subOrder.id, 'handed_to_shipping'),
                ),
              ],
              if (subOrder.status != 'cancelled' &&
                  subOrder.status != 'handed_to_shipping') ...[
                OutlinedButton.icon(
                  onPressed: () => _openOfferReplacementDialog(context, state),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                  label: const Text('عرض منتج بديل'),
                ),
                LiveCancelCountdownButton(
                  createdAt: subOrder.createdAt,
                  isCancelAllowedStatus: subOrder.status == 'new' ||
                      subOrder.status == 'replacement_offered',
                  labelPrefix: 'إلغاء الطلب',
                  onPressed: () => _openCancelSubOrderDialog(context, state),
                ),
              ],
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          PackingSlipPreviewScreen(subOrder: subOrder),
                    ),
                  );
                },
                icon: const Icon(Icons.print_rounded, size: 17),
                label: const Text('بوليصة التجهيز (للمستودع)'),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (subOrder.retailerPhone.trim().isEmpty) {
                    JomlaToast.show(context, 'رقم هاتف الزبون غير مسجّل على هذا الطلب. تأكد من تشغيل تحديث قاعدة البيانات supabase_production_setup.sql.', type: JomlaToastType.warning);
                    return;
                  }
                  final opened =
                      await WhatsAppHelper.sendSubOrderStatusNotification(
                    phone: subOrder.retailerPhone,
                    subOrderId: subOrder.id,
                    wholesalerName: subOrder.wholesalerName,
                    statusLabel: subOrder.statusLabelAr,
                    deliveryMethod: subOrder.deliveryMethod,
                    city: subOrder.shippingCity,
                    retailerName: subOrder.retailerName,
                    parentOrderNumber: subOrder.parentOrderNumber,
                  );
                  if (!opened && context.mounted) {
                    JomlaToast.show(context, 'رقم هاتف الزبون غير صالح لفتح واتساب.', type: JomlaToastType.error);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: JomlaColors.whatsapp,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                icon: const Icon(Icons.chat_rounded, size: 17),
                label: const Text('إشعار الزبون بالتجهيز / الشحن'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openCounterChequeDateDialog(
    BuildContext context,
    AppState state,
  ) async {
    DateTime pickedDate =
        subOrder.chequeDueDate ?? DateTime.now().add(const Duration(days: 15));
    final noteCtrl = TextEditingController(
      text: 'نقترح تقريب تاريخ استحقاق الشيك لإتمام الموافقة والتجهيز.',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text(
            'اقتراح تاريخ استحقاق بديل للشيك',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: pickedDate,
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 365)),
                  );
                  if (d != null) setDlgState(() => pickedDate = d);
                },
                icon: const Icon(Icons.event_rounded),
                label: Text(
                  'التاريخ المقترح: ${DateFormat('yyyy-MM-dd').format(pickedDate)}',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة للعميل',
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إرسال المقترح للعميل'),
            ),
          ],
        ),
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    final err = await state.wholesalerRespondCheque(
      orderId: subOrder.parentOrderId,
      action: 'counter',
      counterDueDate: pickedDate,
      counterNote: note,
    );
    if (!context.mounted) return;
    if (err == null) {
      JomlaToast.success(context,
          'تم إرسال مقترح تاريخ الشيك الجديد للعميل بانتظار موافقته ✓');
    } else {
      JomlaToast.error(context, err);
    }
  }

  Future<void> _openCancelSubOrderDialog(
    BuildContext context,
    AppState state,
  ) async {
    final reasonCtrl = TextEditingController(text: 'نفاد الكمية من المستودع');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'إلغاء الطلب الفرعي',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              subOrder.paymentMethod == 'card' &&
                      subOrder.paymentStatus == 'paid'
                  ? 'سيتم إلغاء الطلب خلال مهلة أول 5 دقائق وإرجاع الكميات لمخزونك، واسترجاع مبلغ الفيزا لحساب العميل تلقائياً. اكتب السبب:'
                  : 'سيتم إلغاء هذا الطلب الفرعي (خلال أول 5 دقائق فقط) وإرجاع الكميات لمخزونك تلقائياً. اكتب السبب للزبون:',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'سبب الإلغاء',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: JomlaColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );
    final reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    final err = await state.wholesalerCancelSubOrder(
      subOrderId: subOrder.id,
      reason: reason.isEmpty ? 'إلغاء من المستودع' : reason,
      parentOrderId: subOrder.parentOrderId,
    );
    if (!context.mounted) return;
    final isPaidVisa =
        subOrder.paymentMethod == 'card' && subOrder.paymentStatus == 'paid';
    JomlaToast.show(
      context,
      err ??
          (isPaidVisa
              ? 'تم إلغاء الطلب وإرجاع المخزون واسترجاع مبلغ الفيزا لحساب العميل ✓'
              : 'تم إلغاء الطلب الفرعي وإرجاع المخزون ونقله إلى سجل الطلبات ✓'),
      type: err == null ? JomlaToastType.success : JomlaToastType.error,
    );
  }

  Future<void> _openOfferReplacementDialog(
    BuildContext context,
    AppState state,
  ) async {
    final products = state.myWholesalerProducts
        .where((p) => p.stockQuantity > 0)
        .toList();
    if (products.isEmpty) {
      JomlaToast.show(context, 'لا توجد منتجات متوفرة بالمخزون لعرضها كبديل.', type: JomlaToastType.warning);
      return;
    }

    String selectedProductId = products.first.id;
    final noteCtrl = TextEditingController(
      text: 'الصنف الأصلي نفد، نعرض لك هذا البديل المتوفر بنفس الجودة.',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text(
            'عرض منتج بديل للزبون',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedProductId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'اختر المنتج البديل من مستودعك',
                  ),
                  items: products
                      .map((p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              '${p.title} — ${JodFormatter.format(p.pricePerUnit)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => selectedProductId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظة للزبون حول البديل',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إرسال عرض البديل للزبون'),
            ),
          ],
        ),
      ),
    );

    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    final err = await state.wholesalerOfferReplacement(
      subOrderId: subOrder.id,
      replacementProductId: selectedProductId,
      note: note,
    );
    if (!context.mounted) return;
    JomlaToast.show(context, err ??
              'تم إرسال عرض المنتج البديل للزبون! سيظهر له في صفحة طلباته للموافقة أو الرفض ✓', type: err == null ? JomlaToastType.success : JomlaToastType.error);
  }
}

class _WorkflowChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _WorkflowChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: JomlaColors.oceanBlue,
      labelStyle: TextStyle(
        color: active ? Colors.white : JomlaColors.navyDark,
        fontWeight: FontWeight.w700,
        fontSize: 12.5,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _EditWholesalerProfileSheet extends StatefulWidget {
  final UserProfile profile;

  const _EditWholesalerProfileSheet({required this.profile});

  @override
  State<_EditWholesalerProfileSheet> createState() =>
      _EditWholesalerProfileSheetState();
}

class _EditWholesalerProfileSheetState
    extends State<_EditWholesalerProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _fullNameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _businessNameCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _bioCtrl;
  late TextEditingController _hoursCtrl;
  late TextEditingController _minOrderCtrl;
  late String _city;

  Uint8List? _logoBytes;
  String? _logoFileName;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _fullNameCtrl = TextEditingController(text: p.fullName);
    _phoneCtrl = TextEditingController(text: p.phone);
    _businessNameCtrl = TextEditingController(text: p.businessName);
    _addressCtrl = TextEditingController(text: p.addressDetails ?? '');
    _bioCtrl = TextEditingController(text: p.bio ?? '');
    _hoursCtrl = TextEditingController(
      text: p.workingHours ?? 'السبت - الخميس: 9:00 صباحاً - 6:00 مساءً',
    );
    _minOrderCtrl = TextEditingController(
      text: JodFormatter.formatNumber(p.minOrderAmount),
    );
    _city = SupabaseConfig.jordanGovernorates.contains(p.city)
        ? p.city
        : SupabaseConfig.jordanGovernorates.first;
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _businessNameCtrl.dispose();
    _addressCtrl.dispose();
    _bioCtrl.dispose();
    _hoursCtrl.dispose();
    _minOrderCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _logoBytes = bytes;
      _logoFileName = picked.name;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final err = await context.read<AppState>().updateMyProfile(
          fullName: _fullNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          businessName: _businessNameCtrl.text.trim(),
          city: _city,
          addressDetails: _addressCtrl.text.trim(),
          bio: _bioCtrl.text.trim(),
          workingHours: _hoursCtrl.text.trim(),
          minOrderAmount: double.tryParse(_minOrderCtrl.text.trim()) ?? 0.000,
          logoBytes: _logoBytes,
          logoFileName: _logoFileName,
        );
    if (!mounted) return;
    if (err != null) {
      JomlaToast.show(context, err, type: JomlaToastType.error);
    } else {
      Navigator.pop(context);
      JomlaToast.show(context, 'تم تحديث بيانات بروفايل المستودع بنجاح!', type: JomlaToastType.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AppState>().isLoading;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: JomlaColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Form(
            key: _formKey,
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: JomlaColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'تعديل بروفايل المستودع',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: JomlaColors.iceTint,
                      backgroundImage: _logoBytes != null
                          ? MemoryImage(_logoBytes!)
                          : (widget.profile.logoUrl != null &&
                                  widget.profile.logoUrl!.isNotEmpty
                              ? NetworkImage(widget.profile.logoUrl!)
                              : null) as ImageProvider?,
                      child: (_logoBytes == null &&
                              (widget.profile.logoUrl == null ||
                                  widget.profile.logoUrl!.isEmpty))
                          ? const Icon(Icons.warehouse_rounded,
                              color: JomlaColors.oceanBlue)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: _pickLogo,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: const Text('تحديث شعار المستودع'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _businessNameCtrl,
                  decoration: const InputDecoration(labelText: 'اسم المستودع'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _fullNameCtrl,
                  decoration: const InputDecoration(labelText: 'اسم المسؤول'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration:
                      const InputDecoration(labelText: 'رقم هاتف واتساب'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _city,
                  decoration: const InputDecoration(labelText: 'المحافظة'),
                  items: SupabaseConfig.jordanGovernorates
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _city = v);
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _addressCtrl,
                  decoration:
                      const InputDecoration(labelText: 'موقع المستودع التفصيلي'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _bioCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'نبذة عن المستودع والاختصاص',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _hoursCtrl,
                  decoration: const InputDecoration(labelText: 'ساعات العمل'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _minOrderCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'الحد الأدنى للطلب (د.أ)',
                    suffixText: 'د.أ',
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: loading ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('حفظ تعديلات البروفايل'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AddProductSheet extends StatefulWidget {
  const _AddProductSheet();

  @override
  State<_AddProductSheet> createState() => _AddProductSheetState();
}

class _AddProductSheetState extends State<_AddProductSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _unitsPerPackCtrl = TextEditingController(text: '24');
  final _priceCtrl = TextEditingController(text: '18.500');
  final _moqCtrl = TextEditingController(text: '2');
  final _stockCtrl = TextEditingController(text: '100');

  String _unitType = SupabaseConfig.packagingUnitTypes.first;
  String? _categoryId;
  bool _isNewArrival = true;

  final List<Uint8List> _pickedImages = [];
  final List<String> _pickedNames = [];

  @override
  void initState() {
    super.initState();
    final cats = context.read<AppState>().categories;
    if (cats.isNotEmpty) _categoryId = cats.first.id;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _unitsPerPackCtrl.dispose();
    _priceCtrl.dispose();
    _moqCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final files = await picker.pickMultiImage(imageQuality: 80);
    if (files.isEmpty) return;
    for (final f in files) {
      final bytes = await f.readAsBytes();
      _pickedImages.add(bytes);
      _pickedNames.add(f.name);
    }
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final err = await context.read<AppState>().addProduct(
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          categoryId: _categoryId,
          unitType: _unitType,
          unitsPerPack: int.tryParse(_unitsPerPackCtrl.text.trim()) ?? 1,
          pricePerUnit: double.tryParse(_priceCtrl.text.trim()) ?? 1.000,
          moq: int.tryParse(_moqCtrl.text.trim()) ?? 1,
          stockQuantity: int.tryParse(_stockCtrl.text.trim()) ?? 0,
          isNewArrival: _isNewArrival,
          imageBytesList: _pickedImages,
          imageFileNames: _pickedNames,
        );
    if (!mounted) return;
    if (err != null) {
      JomlaToast.show(context, err, type: JomlaToastType.error);
      return;
    }
    Navigator.pop(context);
    JomlaToast.show(context, 'تم إضافة المنتج الجديد إلى بروفايلك بنجاح!', type: JomlaToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    final cats = context.watch<AppState>().categories;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: JomlaColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Form(
            key: _formKey,
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: JomlaColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'إضافة منتج جملة جديد إلى بروفايلك',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'اسم المنتج'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'وصف المنتج'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'القسم'),
                  items: cats
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.nameAr),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        initialValue: _unitType,
                        decoration:
                            const InputDecoration(labelText: 'وحدة التعبئة'),
                        items: SupabaseConfig.packagingUnitTypes
                            .map((u) =>
                                DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _unitType = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _unitsPerPackCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'عدد القطع بالوحدة'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'سعر الوحدة (د.أ)',
                          suffixText: 'د.أ',
                        ),
                        validator: (v) => double.tryParse(v ?? '') == null
                            ? 'رقم غير صحيح'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _moqCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'أقل كمية MOQ'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _stockCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المخزون'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تمييز كـ "وصل حديثاً / حاوية جديدة"'),
                  value: _isNewArrival,
                  onChanged: (v) => setState(() => _isNewArrival = v),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickImages,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(_pickedImages.isEmpty
                      ? 'رفع صور المنتج'
                      : 'تم اختيار ${_pickedImages.length} صورة — إضافة المزيد'),
                ),
                if (_pickedImages.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 76,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _pickedImages.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _pickedImages[i],
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('نشر المنتج على بروفايلي'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
