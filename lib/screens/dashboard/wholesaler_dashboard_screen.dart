import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../documents/packing_slip_preview_screen.dart';

class WholesalerDashboardScreen extends StatefulWidget {
  const WholesalerDashboardScreen({super.key});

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
    _tabController = TabController(length: 2, vsync: this);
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
                    'هذه الصفحة مخصصة لحسابات تجار الجملة المعتمدين لإدارة المنتجات والطلبات الفرعية.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: JomlaColors.textSecondary),
                  ),
                  if (state.isSeedMode) ...[
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => state.switchDemoAccount('wholesaler'),
                      icon: const Icon(Icons.warehouse_rounded),
                      label: const Text(
                          'معاينة فورية بحساب مستودعات سحاب (Seed Mode)'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final myProducts = state.myWholesalerProducts;
    final mySubOrders = state.myWholesalerSubOrders;

    final grossSales = JodFormatter.round3(
      mySubOrders.fold<double>(0.0, (sum, s) => sum + s.subtotal),
    );
    final totalCommission = JodFormatter.round3(
      mySubOrders.fold<double>(0.0, (sum, s) => sum + s.commissionAmount),
    );
    final netPayout = JodFormatter.round3(
      mySubOrders.fold<double>(0.0, (sum, s) => sum + s.wholesalerPayout),
    );

    return Column(
      children: [
        // Top Header + KPI Cards
        Container(
          color: JomlaColors.surface,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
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
                              'لوحة تاجر الجملة — ${profile.businessName}',
                              style: const TextStyle(
                                fontSize: 18,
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
                      ),
                      ElevatedButton.icon(
                        onPressed: _openAddProductDialog,
                        icon: const Icon(Icons.add_box_rounded, size: 19),
                        label: const Text('إضافة منتج'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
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
                          label: 'عمولة المنصة (5%)',
                          value: JodFormatter.format(totalCommission),
                          icon: Icons.percent_rounded,
                          accentColor: JomlaColors.warning,
                          subtitle: 'رسوم التشغيل والتسويق',
                        ),
                        KpiStatCard(
                          label: 'صافي المستحقات للتحويل',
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
                  const SizedBox(height: 10),
                  TabBar(
                    controller: _tabController,
                    labelColor: JomlaColors.oceanBlue,
                    unselectedLabelColor: JomlaColors.textSecondary,
                    indicatorColor: JomlaColors.oceanBlue,
                    tabs: [
                      Tab(
                        icon: const Icon(Icons.inventory_2_outlined),
                        text: 'المنتجات والتعديل السريع (${myProducts.length})',
                      ),
                      Tab(
                        icon: const Icon(Icons.local_shipping_outlined),
                        text: 'الطلبات الفرعية الواردة (${mySubOrders.length})',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),

        // Tabs Body
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Products + Inline Quick Edit
              ListView.separated(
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

              // Tab 2: Incoming Sub-Orders
              mySubOrders.isEmpty
                  ? const Center(
                      child: Text('لا توجد طلبات فرعية واردة لهذا المستودع بعد.'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: mySubOrders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1060),
                            child: _WholesalerSubOrderCard(
                              subOrder: mySubOrders[index],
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'تم تحديث "${widget.product.title}" — السعر: ${JodFormatter.format(price)} | المخزون: $stock'),
        backgroundColor: JomlaColors.success,
      ),
    );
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

          // Items list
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

          const SizedBox(height: 12),
          // Status Workflow Buttons + Packing Slip + WhatsApp
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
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
                onPressed: () {
                  WhatsAppHelper.sendSubOrderStatusNotification(
                    phone: subOrder.retailerPhone.isNotEmpty
                        ? subOrder.retailerPhone
                        : SupabaseConfig.operationsWhatsapp,
                    subOrderId: subOrder.id,
                    wholesalerName: subOrder.wholesalerName,
                    statusLabel: subOrder.statusLabelAr,
                    deliveryMethod: subOrder.deliveryMethod,
                    city: subOrder.shippingCity,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: JomlaColors.whatsapp,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                icon: const Icon(Icons.chat_rounded, size: 17),
                label: const Text('إشعار التجهيز / الشحن'),
              ),
            ],
          ),
        ],
      ),
    );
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
    await context.read<AppState>().addProduct(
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
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم إضافة المنتج الجديد إلى الكتالوج بنجاح!'),
        backgroundColor: JomlaColors.success,
      ),
    );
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
                  'إضافة منتج جملة جديد',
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
                        validator: (v) =>
                            double.tryParse(v ?? '') == null ? 'رقم غير صحيح' : null,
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
                      ? 'رفع صور المنتج (bucket: products)'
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
                    label: const Text('نشر المنتج في جُملة'),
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
