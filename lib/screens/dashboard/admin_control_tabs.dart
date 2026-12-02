import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/app_settings.dart';
import '../../models/profile.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/jomla_toast.dart';

/// Tab 1: Executive Overview + Live App-Wide Settings + Product Moderation
class AdminOverviewAndSettingsTab extends StatefulWidget {
  const AdminOverviewAndSettingsTab({super.key});

  @override
  State<AdminOverviewAndSettingsTab> createState() =>
      _AdminOverviewAndSettingsTabState();
}

class _AdminOverviewAndSettingsTabState
    extends State<AdminOverviewAndSettingsTab> {
  late bool _maintenanceMode;
  late bool _announcementEnabled;
  late bool _allowNewRegistrations;
  late TextEditingController _bannerCtrl;
  late TextEditingController _commRateCtrl;
  late TextEditingController _codMaxCtrl;
  late TextEditingController _shipAmmanCtrl;
  late TextEditingController _shipGovCtrl;
  final _prodSearchCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>().appSettings;
    _maintenanceMode = s.maintenanceMode;
    _announcementEnabled = s.announcementEnabled;
    _allowNewRegistrations = s.allowNewRegistrations;
    _bannerCtrl = TextEditingController(text: s.announcementBanner);
    _commRateCtrl = TextEditingController(
      text: (s.defaultCommissionRate * 100).toStringAsFixed(1),
    );
    _codMaxCtrl = TextEditingController(
      text: JodFormatter.formatNumber(s.codMaxAmount),
    );
    _shipAmmanCtrl = TextEditingController(
      text: JodFormatter.formatNumber(s.shippingAmman),
    );
    _shipGovCtrl = TextEditingController(
      text: JodFormatter.formatNumber(s.shippingGovernorates),
    );
  }

  @override
  void dispose() {
    _bannerCtrl.dispose();
    _commRateCtrl.dispose();
    _codMaxCtrl.dispose();
    _shipAmmanCtrl.dispose();
    _shipGovCtrl.dispose();
    _prodSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    final commPct = double.tryParse(_commRateCtrl.text.trim()) ?? 5.0;
    final updated = AppSettingsModel(
      maintenanceMode: _maintenanceMode,
      announcementEnabled: _announcementEnabled,
      announcementBanner: _bannerCtrl.text.trim(),
      defaultCommissionRate: (commPct / 100.0).clamp(0.0, 0.25),
      codMaxAmount: double.tryParse(_codMaxCtrl.text.trim()) ?? 500.000,
      shippingAmman: double.tryParse(_shipAmmanCtrl.text.trim()) ?? 3.000,
      shippingGovernorates: double.tryParse(_shipGovCtrl.text.trim()) ?? 5.000,
      allowNewRegistrations: _allowNewRegistrations,
    );
    final err = await context.read<AppState>().adminUpdateAppSettings(updated);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err == null) {
      JomlaToast.success(context, 'تم حفظ وتطبيق إعدادات المنصة فوراً ✓');
    } else {
      JomlaToast.error(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final query = _prodSearchCtrl.text.trim().toLowerCase();
    final filteredProducts = state.allProducts.where((p) {
      if (query.isEmpty) return true;
      return p.title.toLowerCase().contains(query) ||
          (p.wholesalerName ?? '').toLowerCase().contains(query);
    }).toList();

    final wholesalersCount =
        state.allProfiles.where((p) => p.role == 'wholesaler').length;
    final retailersCount =
        state.allProfiles.where((p) => p.role == 'retailer').length;
    final activeCouponsCount =
        state.discountCoupons.where((c) => c.isActive).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick Platform Analytics Summary
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _miniStat(
                      'تجار الجملة',
                      '$wholesalersCount',
                      Icons.warehouse_rounded,
                      JomlaColors.oceanBlue,
                    ),
                    _miniStat(
                      'أصحاب المحلات',
                      '$retailersCount',
                      Icons.storefront_rounded,
                      JomlaColors.success,
                    ),
                    _miniStat(
                      'إجمالي المنتجات',
                      '${state.allProducts.length}',
                      Icons.inventory_2_rounded,
                      JomlaColors.navyDark,
                    ),
                    _miniStat(
                      'كوبونات نشطة',
                      '$activeCouponsCount',
                      Icons.local_offer_rounded,
                      JomlaColors.warning,
                    ),
                    _miniStat(
                      'سحوبات معلّقة',
                      '${state.pendingPayoutRequests.length}',
                      Icons.account_balance_rounded,
                      JomlaColors.danger,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Live App Control Settings Card
                JomlaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.tune_rounded,
                              color: JomlaColors.oceanBlue),
                          SizedBox(width: 8),
                          Text(
                            'التحكم الكامل بإعدادات التطبيق (تحديث مباشر)',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'تفعيل وضع الصيانة (إغلاق مؤقت للمستخدمين)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'يمنع دخول المستخدمين مؤقتاً بينما يبقى المدير قادراً على التحكم الكامل',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: _maintenanceMode,
                        activeThumbColor: JomlaColors.danger,
                        onChanged: (v) => setState(() => _maintenanceMode = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'السماح بتسجيل حسابات جديدة',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        value: _allowNewRegistrations,
                        onChanged: (v) =>
                            setState(() => _allowNewRegistrations = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'إظهار شريط الإعلانات العلوي في التطبيق',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        value: _announcementEnabled,
                        onChanged: (v) =>
                            setState(() => _announcementEnabled = v),
                      ),
                      if (_announcementEnabled) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _bannerCtrl,
                          decoration: const InputDecoration(
                            labelText: 'نص شريط الإعلان العلوي',
                            hintText:
                                'مثال: عروض رمضان الكبرى! استخدم كود JOMLA10 لخصم 10% اليوم فقط',
                            prefixIcon: Icon(Icons.campaign_rounded),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SizedBox(
                            width: 220,
                            child: TextField(
                              controller: _commRateCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'نسبة العمولة الافتراضية (%)',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: TextField(
                              controller: _codMaxCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'الحد الأقصى للـ COD (د.أ)',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: TextField(
                              controller: _shipAmmanCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'توصيل عمّان (د.أ)',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: TextField(
                              controller: _shipGovCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'توصيل المحافظات (د.أ)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : _saveSettings,
                        icon: _saving
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: const Text('حفظ وتطبيق إعدادات التطبيق فوراً'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Product Moderation Section
                JomlaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.inventory_rounded,
                              color: JomlaColors.oceanBlue),
                          SizedBox(width: 8),
                          Text(
                            'إدارة ومراقبة منتجات المنصة',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _prodSearchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'ابحث باسم المنتج أو المستودع...',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (filteredProducts.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            'لا توجد منتجات مطابقة.',
                            style: TextStyle(color: JomlaColors.textSecondary),
                          ),
                        )
                      else
                        ...filteredProducts.take(25).map(
                              (p) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  p.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(
                                  '${p.wholesalerName} • ${JodFormatter.format(p.pricePerUnit)} • المخزون: ${p.stockQuantity}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: IconButton(
                                  tooltip: 'حذف المنتج',
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      color: JomlaColors.danger),
                                  onPressed: () async {
                                    await state.deleteProduct(p.id);
                                    if (!context.mounted) return;
                                    JomlaToast.success(
                                      context,
                                      'تم حذف المنتج "${p.title}" من المنصة.',
                                    );
                                  },
                                ),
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
    );
  }

  Widget _miniStat(String label, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: JomlaColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: JomlaColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: JomlaColors.textSecondary,
                ),
              ),
              Text(
                val,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tab 3: Targeted Push Notifications + Targeted Discount Coupons (Role, City, Specific Users & Custom Registration Date Range!)
class AdminCampaignsAndDiscountsTab extends StatefulWidget {
  const AdminCampaignsAndDiscountsTab({super.key});

  @override
  State<AdminCampaignsAndDiscountsTab> createState() =>
      _AdminCampaignsAndDiscountsTabState();
}

class _AdminCampaignsAndDiscountsTabState
    extends State<AdminCampaignsAndDiscountsTab> {
  // Shared Target Audience Filters
  String? _targetRole; // null | 'retailer' | 'wholesaler'
  String? _targetCity; // null | governorate
  final Set<String> _selectedUserIds = {};
  final _userSearchCtrl = TextEditingController();
  DateTime? _registeredFrom;
  DateTime? _registeredTo;

  // Notification Composer
  final _notifTitleCtrl = TextEditingController();
  final _notifBodyCtrl = TextEditingController();
  String _notifType = 'general';
  bool _sendingNotif = false;

  // Discount Coupon Composer
  final _couponCodeCtrl = TextEditingController();
  final _couponTitleCtrl = TextEditingController();
  String _discountType = 'percent'; // 'percent' | 'fixed'
  final _discountValCtrl = TextEditingController(text: '10');
  final _minOrderCtrl = TextEditingController(text: '0');
  final _maxUsesCtrl = TextEditingController();
  String? _targetCategoryId;
  DateTime? _couponExpiresAt;
  bool _notifyOnCoupon = true;
  bool _creatingCoupon = false;

  @override
  void dispose() {
    _userSearchCtrl.dispose();
    _notifTitleCtrl.dispose();
    _notifBodyCtrl.dispose();
    _couponCodeCtrl.dispose();
    _couponTitleCtrl.dispose();
    _discountValCtrl.dispose();
    _minOrderCtrl.dispose();
    _maxUsesCtrl.dispose();
    super.dispose();
  }

  List<UserProfile> _matchingUsers(List<UserProfile> all) {
    return all.where((p) {
      if (p.isSuspended) return false;
      if (_targetRole != null && p.role != _targetRole) return false;
      if (_targetCity != null && p.city != _targetCity) return false;
      if (_selectedUserIds.isNotEmpty && !_selectedUserIds.contains(p.id)) {
        return false;
      }
      final day = DateTime(p.createdAt.year, p.createdAt.month, p.createdAt.day);
      if (_registeredFrom != null) {
        final f = DateTime(_registeredFrom!.year, _registeredFrom!.month,
            _registeredFrom!.day);
        if (day.isBefore(f)) return false;
      }
      if (_registeredTo != null) {
        final t = DateTime(
            _registeredTo!.year, _registeredTo!.month, _registeredTo!.day);
        if (day.isAfter(t)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _registeredFrom : _registeredTo) ?? now,
      firstDate: DateTime(2024),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _registeredFrom = picked;
        } else {
          _registeredTo = picked;
        }
      });
    }
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _couponExpiresAt ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (picked != null) {
      setState(() {
        _couponExpiresAt =
            DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      });
    }
  }

  Future<void> _sendNotification() async {
    final title = _notifTitleCtrl.text.trim();
    final body = _notifBodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      JomlaToast.warning(context, 'يرجى كتابة عنوان ونص الإشعار.');
      return;
    }

    setState(() => _sendingNotif = true);
    final res = await context.read<AppState>().adminSendTargetedNotification(
          title: title,
          body: body,
          type: _notifType,
          targetRole: _targetRole,
          targetCity: _targetCity,
          targetUserIds:
              _selectedUserIds.isEmpty ? null : _selectedUserIds.toList(),
          registeredFrom: _registeredFrom,
          registeredTo: _registeredTo,
        );
    if (!mounted) return;
    setState(() => _sendingNotif = false);

    if (res.error == null) {
      _notifTitleCtrl.clear();
      _notifBodyCtrl.clear();
      JomlaToast.success(
        context,
        'تم إرسال الإشعار بنجاح إلى ${res.sentCount} مستخدم (وصل لهواتفهم وإشعاراتهم فوراً) ✓',
      );
    } else {
      JomlaToast.error(context, res.error!);
    }
  }

  Future<void> _createCoupon() async {
    final code = _couponCodeCtrl.text.trim().toUpperCase();
    final val = double.tryParse(_discountValCtrl.text.trim()) ?? 0.0;
    if (code.length < 3 || val <= 0) {
      JomlaToast.warning(
          context, 'أدخل كود خصم (3 أحرف على الأقل) وقيمة خصم صحيحة.');
      return;
    }

    setState(() => _creatingCoupon = true);
    final res = await context.read<AppState>().adminCreateDiscountCoupon(
          code: code,
          title: _couponTitleCtrl.text.trim().isEmpty
              ? 'عرض خصم خاص من جُملة'
              : _couponTitleCtrl.text.trim(),
          discountType: _discountType,
          discountValue: val,
          minOrderAmount: double.tryParse(_minOrderCtrl.text.trim()) ?? 0.0,
          maxUses: int.tryParse(_maxUsesCtrl.text.trim()),
          targetRole: _targetRole,
          targetCity: _targetCity,
          targetCategoryId: _targetCategoryId,
          targetUserIds:
              _selectedUserIds.isEmpty ? null : _selectedUserIds.toList(),
          registeredFrom: _registeredFrom,
          registeredTo: _registeredTo,
          expiresAt: _couponExpiresAt,
          notifyUsers: _notifyOnCoupon,
        );
    if (!mounted) return;
    setState(() => _creatingCoupon = false);

    if (res.error == null) {
      _couponCodeCtrl.clear();
      _couponTitleCtrl.clear();
      JomlaToast.success(
        context,
        _notifyOnCoupon
            ? 'تم إنشاء كود الخصم $code وإرسال إشعار فوري إلى ${res.notifiedCount} مستخدم ✓'
            : 'تم إنشاء كود الخصم $code بنجاح ✓',
      );
    } else {
      JomlaToast.error(context, res.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final allProfiles = state.allProfiles;
    final matched = _matchingUsers(allProfiles);
    final dateFmt = DateFormat('yyyy-MM-dd');

    final userQ = _userSearchCtrl.text.trim().toLowerCase();
    final searchableUsers = allProfiles.where((p) {
      if (userQ.isEmpty) return true;
      return p.businessName.toLowerCase().contains(userQ) ||
          p.fullName.toLowerCase().contains(userQ) ||
          p.phone.contains(userQ);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Smart Audience Targeting Builder (Custom Date, Role, City, Specific People!)
                JomlaCard(
                  color: JomlaColors.iceTint.withValues(alpha: 0.55),
                  border: Border.all(color: JomlaColors.oceanBlue, width: 1.5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.track_changes_rounded,
                              color: JomlaColors.oceanBlue),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'تحديد الجمهور المستهدف (للإشعارات والخصومات)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                          ),
                          StatusPill(
                            text: 'المطابقون: ${matched.length} مستخدم',
                            color: matched.isNotEmpty
                                ? JomlaColors.success
                                : JomlaColors.danger,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Role & City dropdowns
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SizedBox(
                            width: 240,
                            child: DropdownButtonFormField<String?>(
                              initialValue: _targetRole,
                              decoration: const InputDecoration(
                                labelText: 'فئة الحساب',
                                filled: true,
                                fillColor: Colors.white,
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(
                                    value: null, child: Text('كل الحسابات')),
                                DropdownMenuItem(
                                    value: 'retailer',
                                    child: Text('أصحاب المحلات فقط')),
                                DropdownMenuItem(
                                    value: 'wholesaler',
                                    child: Text('تجار الجملة فقط')),
                              ],
                              onChanged: (v) => setState(() => _targetRole = v),
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: DropdownButtonFormField<String?>(
                              initialValue: _targetCity,
                              decoration: const InputDecoration(
                                labelText: 'المحافظة',
                                filled: true,
                                fillColor: Colors.white,
                                isDense: true,
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('كل محافظات الأردن'),
                                ),
                                ...SupabaseConfig.jordanGovernorates.map(
                                  (c) => DropdownMenuItem<String?>(
                                    value: c,
                                    child: Text(c),
                                  ),
                                ),
                              ],
                              onChanged: (v) => setState(() => _targetCity = v),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Custom Registration Date Range Picker
                      const Text(
                        'فترة تاريخ تسجيل الحساب (Custom Date — لإرسال خصم أو إشعار لمن سجّل بيوم أو فترة محددة):',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _pickDate(isFrom: true),
                            icon: const Icon(Icons.date_range_rounded, size: 17),
                            label: Text(
                              _registeredFrom == null
                                  ? 'من تاريخ التسجيل'
                                  : 'من: ${dateFmt.format(_registeredFrom!)}',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _pickDate(isFrom: false),
                            icon: const Icon(Icons.event_rounded, size: 17),
                            label: Text(
                              _registeredTo == null
                                  ? 'إلى تاريخ التسجيل'
                                  : 'إلى: ${dateFmt.format(_registeredTo!)}',
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              final today = DateTime.now();
                              setState(() {
                                _registeredFrom = today;
                                _registeredTo = today;
                              });
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: JomlaColors.navyDark,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.today_rounded, size: 17),
                            label: const Text('المسجلين اليوم فقط'),
                          ),
                          if (_registeredFrom != null || _registeredTo != null)
                            TextButton.icon(
                              onPressed: () => setState(() {
                                _registeredFrom = null;
                                _registeredTo = null;
                              }),
                              icon: const Icon(Icons.clear_rounded, size: 16),
                              label: const Text('مسح التاريخ'),
                            ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Specific Users Multi-Selector
                      const Text(
                        'أو اختر أشخاصاً / حسابات محددة (اتركه فارغاً لاستهداف الكل حسب الفلاتر أعلاه):',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _userSearchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          hintText: 'ابحث باسم الشخص أو المحل أو رقم الهاتف...',
                          prefixIcon: Icon(Icons.person_search_rounded),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: searchableUsers.take(16).map((u) {
                          final selected = _selectedUserIds.contains(u.id);
                          return FilterChip(
                            selected: selected,
                            label: Text(
                              '${u.businessName.isNotEmpty ? u.businessName : u.fullName} (${u.roleLabelAr})',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onSelected: (v) {
                              setState(() {
                                if (v) {
                                  _selectedUserIds.add(u.id);
                                } else {
                                  _selectedUserIds.remove(u.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      if (_selectedUserIds.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: () =>
                                setState(() => _selectedUserIds.clear()),
                            child: Text(
                                'إلغاء تحديد الأشخاص (${_selectedUserIds.length})'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 2. Send Targeted Phone Notification Card
                JomlaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.notifications_active_rounded,
                              color: JomlaColors.oceanBlue),
                          SizedBox(width: 8),
                          Text(
                            'إرسال إشعار فوري للهواتف والتطبيق',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _notifTitleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'عنوان الإشعار',
                          hintText: 'مثال: عرض خاص لك من منصة جُملة 🔥',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notifBodyCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'محتوى رسالة الإشعار',
                          hintText: 'اكتب الرسالة التي ستصل على هاتف المستخدم...',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            selected: _notifType == 'general',
                            label: const Text('إشعار عام'),
                            onSelected: (_) =>
                                setState(() => _notifType = 'general'),
                          ),
                          ChoiceChip(
                            selected: _notifType == 'discount',
                            label: const Text('عرض / خصم'),
                            onSelected: (_) =>
                                setState(() => _notifType = 'discount'),
                          ),
                          ChoiceChip(
                            selected: _notifType == 'system',
                            label: const Text('تنبيه إداري'),
                            onSelected: (_) =>
                                setState(() => _notifType = 'system'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: _sendingNotif ? null : _sendNotification,
                        icon: _sendingNotif
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                        label: Text(
                          'إرسال الإشعار الآن إلى (${matched.length}) مستخدم',
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 3. Create Targeted Discount Coupon Card
                JomlaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.local_offer_rounded,
                              color: JomlaColors.success),
                          SizedBox(width: 8),
                          Text(
                            'إنشاء كود خصم مستهدف وإرساله للجمهور المحدد',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SizedBox(
                            width: 240,
                            child: TextField(
                              controller: _couponCodeCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: InputDecoration(
                                labelText: 'كود الخصم (مثال: JOMLA15)',
                                suffixIcon: IconButton(
                                  tooltip: 'توليد كود عشوائي',
                                  icon: const Icon(Icons.auto_awesome_rounded),
                                  onPressed: () {
                                    final rnd = DateTime.now()
                                        .millisecondsSinceEpoch
                                        .remainder(9000) +
                                        1000;
                                    _couponCodeCtrl.text = 'JOMLA$rnd';
                                  },
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 300,
                            child: TextField(
                              controller: _couponTitleCtrl,
                              decoration: const InputDecoration(
                                labelText: 'اسم العرض / الوصف',
                                hintText: 'خصم ترحيبي لمسجّلي اليوم',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 200,
                            child: DropdownButtonFormField<String>(
                              initialValue: _discountType,
                              decoration:
                                  const InputDecoration(labelText: 'نوع الخصم'),
                              items: const [
                                DropdownMenuItem(
                                    value: 'percent',
                                    child: Text('نسبة مئوية (%)')),
                                DropdownMenuItem(
                                    value: 'fixed',
                                    child: Text('مبلغ ثابت (د.أ)')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _discountType = v);
                                }
                              },
                            ),
                          ),
                          SizedBox(
                            width: 170,
                            child: TextField(
                              controller: _discountValCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                labelText: _discountType == 'percent'
                                    ? 'النسبة (%)'
                                    : 'المبلغ (د.أ)',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 190,
                            child: TextField(
                              controller: _minOrderCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'أقل مبلغ طلب (د.أ)',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 170,
                            child: TextField(
                              controller: _maxUsesCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'أقصى عدد استخدامات',
                                hintText: 'غير محدود',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: DropdownButtonFormField<String?>(
                              initialValue: _targetCategoryId,
                              decoration: const InputDecoration(
                                labelText: 'قسم منتجات محدد (اختياري)',
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('جميع الأقسام'),
                                ),
                                ...state.categories.map(
                                  (c) => DropdownMenuItem<String?>(
                                    value: c.id,
                                    child: Text(c.nameAr),
                                  ),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _targetCategoryId = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _pickExpiryDate,
                            icon: const Icon(Icons.event_available_rounded,
                                size: 17),
                            label: Text(
                              _couponExpiresAt == null
                                  ? 'تحديد تاريخ انتهاء الكوبون (اختياري)'
                                  : 'ينتهي في: ${dateFmt.format(_couponExpiresAt!)}',
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: _notifyOnCoupon,
                                onChanged: (v) => setState(
                                    () => _notifyOnCoupon = v ?? true),
                              ),
                              const Text(
                                'إرسال إشعار فوري بكود الخصم للمستهدفين',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _creatingCoupon ? null : _createCoupon,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: JomlaColors.success,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: _creatingCoupon
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.add_card_rounded),
                        label: Text(
                          _notifyOnCoupon
                              ? 'إنشاء الكوبون + إرسال إشعار إلى (${matched.length}) مستخدم'
                              : 'إنشاء كود الخصم',
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 4. Existing Coupons List
                const Text(
                  'أكواد الخصم والحملات المسجّلة',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: JomlaColors.navyDark,
                  ),
                ),
                const SizedBox(height: 10),
                if (state.discountCoupons.isEmpty)
                  const JomlaCard(
                    child: Text(
                      'لا توجد أكواد خصم منشأة بعد.',
                      style: TextStyle(color: JomlaColors.textSecondary),
                    ),
                  )
                else
                  ...state.discountCoupons.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: JomlaCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${c.code} — ${c.title} (${c.valueLabelAr})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  Text(
                                    'استُخدم: ${c.usedCount}${c.maxUses != null ? "/${c.maxUses}" : ""}'
                                    '${c.targetRole != null ? " • الفئة: ${c.targetRole}" : ""}'
                                    '${c.targetCity != null ? " • المحافظة: ${c.targetCity}" : ""}'
                                    '${c.targetUserIds.isNotEmpty ? " • حسابات محددة (${c.targetUserIds.length})" : ""}'
                                    '${c.registeredFrom != null || c.registeredTo != null ? " • مسجلو الفترة: ${c.registeredFrom != null ? dateFmt.format(c.registeredFrom!) : "..."} → ${c.registeredTo != null ? dateFmt.format(c.registeredTo!) : "..."}" : ""}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: JomlaColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: c.isActive,
                              onChanged: (v) => state.adminToggleCoupon(c.id, v),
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
}
