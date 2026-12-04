import 'package:material_ui/material_ui.dart';
import '../../widgets/jomla_toast.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../state/app_state.dart';
import '../../widgets/jomla_logo.dart';
import '../auth/auth_screen.dart';
import '../auth/license_verification_screen.dart';
import '../cart/cart_screen.dart';
import '../dashboard/admin_dashboard_screen.dart';
import '../dashboard/driver_dashboard_screen.dart';
import '../dashboard/wholesaler_dashboard_screen.dart';
import '../legal/legal_screen.dart';
import '../notifications/notifications_screen.dart';
import '../orders/retailer_orders_screen.dart';
import '../storefront/storefront_screen.dart';
import '../subscriptions/subscriptions_screen.dart';
import '../wallet/wallet_screen.dart';
import '../wholesaler/wholesaler_profile_screen.dart';

class MainShell extends StatefulWidget {
  final VoidCallback onReplaySplash;

  const MainShell({super.key, required this.onReplaySplash});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  String? _dismissedAnnouncementText;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AppState>().onIncomingNotification = (notif) {
        if (!mounted) return;
        JomlaToast.show(
          context,
          notif.body,
          title: notif.title,
          type: notif.type == 'discount'
              ? JomlaToastType.success
              : JomlaToastType.info,
          duration: const Duration(seconds: 6),
          actionLabel: 'فتح الإشعارات',
          onAction: _openNotifications,
        );
      };
    });
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }

  void _goToTab(int idx) {
    setState(() => _selectedIndex = idx);
  }

  void _openAuth() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  void _openWallet() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const WalletScreen()),
    );
  }

  void _openSubscriptions() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SubscriptionsScreen()),
    );
  }

  Widget _buildDrawer(
    BuildContext context,
    AppState state,
    bool showWholesalerTab,
    bool showDriverTab,
    bool showAdminTab,
  ) {
    final profile = state.currentProfile;
    final wallet = state.myWalletSummary;
    final showWalletBadge = state.isWholesaler || state.isAdmin;

    return Drawer(
      backgroundColor: JomlaColors.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [JomlaColors.navyDark, JomlaColors.oceanBlue],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const JomlaLogo(iconSize: 30, wordmarkWidth: 88),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    state.isLoggedIn
                        ? (profile?.businessName ??
                            state.currentAuthEmail ??
                            'حسابي')
                        : 'زائر — سوق الجملة الأردني',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    state.isLoggedIn && profile != null
                        ? '${profile.fullName} • ${profile.roleLabelAr} • ${profile.isVerified ? "موثّق ✓" : "قيد التوثيق"}'
                        : 'سجّل دخولك للوصول إلى أسعار الجملة والمحفظة',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // Highlighted Financial Wallet entry in Drawer
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Material(
                color: JomlaColors.iceTint,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: JomlaColors.oceanBlue,
                    child: Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'المحفظة والمعاملات المالية',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: JomlaColors.navyDark,
                    ),
                  ),
                  subtitle: Text(
                    showWalletBadge
                        ? (wallet.commissionDue > 0
                            ? 'عمولة مستحقة: ${JodFormatter.format(wallet.commissionDue)}'
                            : 'متاح للسحب: ${JodFormatter.format(wallet.withdrawableBalance)}')
                        : 'عرض سجل مدفوعاتك وفواتيرك',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: showWalletBadge && wallet.commissionDue > 0
                          ? JomlaColors.danger
                          : JomlaColors.success,
                    ),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
                  onTap: () {
                    Navigator.pop(context);
                    _openWallet();
                  },
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Material(
                color: JomlaColors.warningSoft.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: JomlaColors.navyDark,
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      color: Colors.amberAccent,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'الاشتراكات والباقات المميزة',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: JomlaColors.navyDark,
                    ),
                  ),
                  subtitle: Text(
                    profile?.hasActivePaidSubscription == true
                        ? 'باقة فعّالة: ${profile!.subscriptionPlan.toUpperCase()} ✓'
                        : 'خفّض عمولتك حتى 2.5% ومميزات أكثر',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: JomlaColors.oceanBlue,
                    ),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
                  onTap: () {
                    Navigator.pop(context);
                    _openSubscriptions();
                  },
                ),
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                children: [
                  ListTile(
                    leading: const Icon(Icons.storefront_rounded),
                    title: const Text('سوق الجملة'),
                    onTap: () {
                      Navigator.pop(context);
                      _goToTab(0);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.shopping_cart_rounded),
                    title: Text('السلة (${state.cartItemCount})'),
                    onTap: () {
                      Navigator.pop(context);
                      _goToTab(1);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.receipt_long_rounded),
                    title: const Text('طلباتي وفواتيري'),
                    onTap: () {
                      Navigator.pop(context);
                      _goToTab(2);
                    },
                  ),
                  if (showWholesalerTab)
                    ListTile(
                      leading: const Icon(Icons.warehouse_rounded),
                      title: const Text('لوحة تاجر الجملة'),
                      onTap: () {
                        Navigator.pop(context);
                        _goToTab(3);
                      },
                    ),
                  if (showDriverTab)
                    ListTile(
                      leading: const Icon(Icons.local_shipping_rounded,
                          color: JomlaColors.oceanBlue),
                      title: const Text('لوحة سائق الشاحنة وتوصيل الشحنات'),
                      onTap: () {
                        Navigator.pop(context);
                        _goToTab(3 + (showWholesalerTab ? 1 : 0));
                      },
                    ),
                  if (showAdminTab)
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings_rounded,
                          color: JomlaColors.oceanBlue),
                      title: const Text('لوحة الإدارة والتحويلات البنكية'),
                      onTap: () {
                        Navigator.pop(context);
                        _goToTab(3 +
                            (showWholesalerTab ? 1 : 0) +
                            (showDriverTab ? 1 : 0));
                      },
                    ),
                  const Divider(),
                  if (state.isLoggedIn && (profile == null || !profile.isVerified))
                    ListTile(
                      leading: const Icon(Icons.qr_code_scanner_rounded,
                          color: JomlaColors.warning),
                      title: const Text('توثيق رخصة المهن (QR)'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LicenseVerificationScreen(),
                          ),
                        );
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('سياسة الخصوصية والشروط'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const LegalScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(12),
              child: state.isLoggedIn
                  ? OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(context);
                        await state.signOut();
                      },
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('تسجيل الخروج'),
                    )
                  : ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _openAuth();
                      },
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: const Text('تسجيل الدخول / إنشاء حساب'),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext parentContext) async {
    final confirmed = await showDialog<bool>(
      context: parentContext,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'حذف الحساب نهائياً',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'هل أنت متأكد من رغبتك في حذف حسابك نهائياً من منصة جُملة (Jomla.jo)؟ لا يمكن التراجع عن هذا الإجراء وسيتم حذف جميع بيانات ملفك الشخصي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: JomlaColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، احذف حسابي نهائياً'),
          ),
        ],
      ),
    );

    if (confirmed != true || !parentContext.mounted) return;
    final err = await parentContext.read<AppState>().deleteMyAccount();
    if (!parentContext.mounted) return;

    JomlaToast.show(parentContext, err ?? 'تم حذف حسابك نهائياً بنجاح.', type: err == null ? JomlaToastType.success : JomlaToastType.error);
  }

  void _showAccountSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer<AppState>(
          builder: (_, app, _) {
            final profile = app.currentProfile;
            final loggedIn = app.isLoggedIn;
            return Material(
              color: JomlaColors.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 5,
                          decoration: BoxDecoration(
                            color: JomlaColors.border,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const JomlaLogo(iconSize: 34, wordmarkWidth: 90),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              widget.onReplaySplash();
                            },
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: const Text('شاشة البداية'),
                          ),
                        ],
                      ),
                      const Divider(height: 22),

                      if (loggedIn) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: JomlaColors.iceTint,
                            child: Icon(
                              profile?.isAdmin == true
                                  ? Icons.admin_panel_settings_rounded
                                  : profile?.isWholesaler == true
                                      ? Icons.warehouse_rounded
                                      : Icons.storefront_rounded,
                              color: JomlaColors.oceanBlue,
                            ),
                          ),
                          title: Text(
                            profile?.businessName ??
                                (app.currentAuthEmail ?? 'حسابي'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            profile != null
                                ? '${profile.fullName} • ${profile.roleLabelAr} • ${profile.isVerified ? "موثّق ✓" : "قيد التوثيق ⏳"}'
                                : 'مسجّل الدخول — جارٍ مزامنة ملفك الشخصي',
                          ),
                        ),
                        if (profile == null || !profile.isVerified)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.qr_code_scanner_rounded,
                                color: JomlaColors.warning),
                            title: const Text(
                              'توثيق الرخصة تلقائياً عبر QR وتاريخ الصلاحية',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: const Text(
                              'ارفع صورة رخصة المهن لفتح أسعار الجملة فوراً',
                              style: TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15),
                            onTap: () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const LicenseVerificationScreen(),
                                ),
                              );
                            },
                          ),
                        if (profile?.isWholesaler == true)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                                Icons.store_mall_directory_rounded,
                                color: JomlaColors.oceanBlue),
                            title: const Text(
                                'معاينة بروفايل مستودعي ومنتجاتي',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15),
                            onTap: () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => WholesalerProfileScreen(
                                    wholesalerId: profile!.id,
                                    onOpenCart: () => _goToTab(1),
                                  ),
                                ),
                              );
                            },
                          ),
                      ] else
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openAuth();
                          },
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('تسجيل الدخول / توثيق محل جديد'),
                        ),

                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.privacy_tip_outlined,
                            color: JomlaColors.textSecondary),
                        title: const Text('سياسة الخصوصية والشروط والأحكام'),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded,
                            size: 15),
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const LegalScreen(),
                            ),
                          );
                        },
                      ),

                      if (loggedIn) ...[
                        const Divider(),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  await app.signOut();
                                  if (ctx.mounted) Navigator.pop(ctx);
                                },
                                icon:
                                    const Icon(Icons.logout_rounded, size: 18),
                                label: const Text('تسجيل الخروج'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: JomlaColors.danger,
                                  side: BorderSide(
                                    color: JomlaColors.danger
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _confirmDeleteAccount(context);
                                },
                                icon: const Icon(Icons.delete_forever_rounded,
                                    size: 18),
                                label: const Text('حذف الحساب'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    // Avoid flashing empty/unverified storefront while live session & profile load on refresh
    if (state.isInitializing) {
      return const Scaffold(
        backgroundColor: JomlaColors.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              JomlaLogo(iconSize: 48, wordmarkWidth: 130),
              SizedBox(height: 18),
              CircularProgressIndicator(color: JomlaColors.oceanBlue),
              SizedBox(height: 12),
              Text(
                'جاري تحميل بيانات حسابك وسوق الجملة...',
                style: TextStyle(
                  color: JomlaColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Maintenance Mode Guard (Admin bypasses to manage app settings)
    if (state.appSettings.maintenanceMode && !state.isAdmin) {
      return Scaffold(
        backgroundColor: JomlaColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const JomlaLogo(iconSize: 54, wordmarkWidth: 140),
                  const SizedBox(height: 18),
                  const Icon(Icons.engineering_rounded,
                      size: 56, color: JomlaColors.warning),
                  const SizedBox(height: 12),
                  const Text(
                    'المنصة تحت الصيانة والتحديث حالياً',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'نقوم بإجراء تحسينات سريعة على جُملة (Jomla.jo). سنعود خلال دقائق قليلة!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: JomlaColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => state.initialize(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Suspended Account Guard
    if (state.currentProfile?.isSuspended == true && !state.isAdmin) {
      return Scaffold(
        backgroundColor: JomlaColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.block_rounded,
                      size: 56, color: JomlaColors.danger),
                  const SizedBox(height: 12),
                  const Text(
                    'تم إيقاف هذا الحساب مؤقتاً من قِبل الإدارة',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'يرجى التواصل مع إدارة جُملة لمراجعة حالة حسابك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: JomlaColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => state.signOut(),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('تسجيل الخروج'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Dynamic role-based navigation:
    // - Admin tab ONLY visible to role == 'admin'
    // - Wholesaler tab ONLY visible to role == 'wholesaler' or 'admin'
    // - Driver tab ONLY visible to role == 'driver' or 'admin'
    final bool showWholesalerTab = state.isWholesaler || state.isAdmin;
    final bool showDriverTab = state.isDriver || state.isAdmin;
    final bool showAdminTab = state.isAdmin;

    final tabCount = 3 +
        (showWholesalerTab ? 1 : 0) +
        (showDriverTab ? 1 : 0) +
        (showAdminTab ? 1 : 0);
    final safeIndex = _selectedIndex.clamp(0, tabCount - 1);

    final screens = <Widget>[
      RepaintBoundary(
        child: StorefrontScreen(
          onOpenCart: () => _goToTab(1),
          onOpenOrders: () => _goToTab(2),
          isVisible: safeIndex == 0,
        ),
      ),
      RepaintBoundary(child: CartScreen(onBrowseStore: () => _goToTab(0))),
      const RepaintBoundary(child: RetailerOrdersScreen()),
      if (showWholesalerTab)
        RepaintBoundary(
          child: WholesalerDashboardScreen(onOpenCart: () => _goToTab(1)),
        ),
      if (showDriverTab)
        const RepaintBoundary(child: DriverDashboardScreen()),
      if (showAdminTab) const RepaintBoundary(child: AdminDashboardScreen()),
    ];

    final navItems = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.storefront_outlined),
        selectedIcon: Icon(Icons.storefront_rounded),
        label: 'السوق',
      ),
      NavigationDestination(
        icon: Badge(
          isLabelVisible: state.cartItemCount > 0,
          label: Text('${state.cartItemCount}'),
          child: const Icon(Icons.shopping_cart_outlined),
        ),
        selectedIcon: Badge(
          isLabelVisible: state.cartItemCount > 0,
          label: Text('${state.cartItemCount}'),
          child: const Icon(Icons.shopping_cart_rounded),
        ),
        label: 'السلة',
      ),
      const NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long_rounded),
        label: 'طلباتي',
      ),
      if (showWholesalerTab)
        const NavigationDestination(
          icon: Icon(Icons.warehouse_outlined),
          selectedIcon: Icon(Icons.warehouse_rounded),
          label: 'التاجر',
        ),
      if (showDriverTab)
        NavigationDestination(
          icon: Badge(
            isLabelVisible: state.pendingDriverInvitationsForMe.isNotEmpty,
            label: Text('${state.pendingDriverInvitationsForMe.length}'),
            child: const Icon(Icons.local_shipping_outlined),
          ),
          selectedIcon: Badge(
            isLabelVisible: state.pendingDriverInvitationsForMe.isNotEmpty,
            label: Text('${state.pendingDriverInvitationsForMe.length}'),
            child: const Icon(Icons.local_shipping_rounded),
          ),
          label: 'التوصيل',
        ),
      if (showAdminTab)
        NavigationDestination(
          icon: Badge(
            isLabelVisible: state.pendingVerificationProfiles.isNotEmpty,
            label: Text('${state.pendingVerificationProfiles.length}'),
            child: const Icon(Icons.admin_panel_settings_outlined),
          ),
          selectedIcon: const Icon(Icons.admin_panel_settings_rounded),
          label: 'الإدارة',
        ),
    ];

    final railDestinations = <NavigationRailDestination>[
      const NavigationRailDestination(
        icon: Icon(Icons.storefront_outlined),
        selectedIcon: Icon(Icons.storefront_rounded),
        label: Text('سوق الجملة'),
      ),
      NavigationRailDestination(
        icon: Badge(
          isLabelVisible: state.cartItemCount > 0,
          label: Text('${state.cartItemCount}'),
          child: const Icon(Icons.shopping_cart_outlined),
        ),
        selectedIcon: const Icon(Icons.shopping_cart_rounded),
        label: const Text('السلة'),
      ),
      const NavigationRailDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long_rounded),
        label: Text('طلباتي وفواتيري'),
      ),
      if (showWholesalerTab)
        const NavigationRailDestination(
          icon: Icon(Icons.warehouse_outlined),
          selectedIcon: Icon(Icons.warehouse_rounded),
          label: Text('لوحة تاجر الجملة'),
        ),
      if (showDriverTab)
        NavigationRailDestination(
          icon: Badge(
            isLabelVisible: state.pendingDriverInvitationsForMe.isNotEmpty,
            label: Text('${state.pendingDriverInvitationsForMe.length}'),
            child: const Icon(Icons.local_shipping_outlined),
          ),
          selectedIcon: const Icon(Icons.local_shipping_rounded),
          label: const Text('توصيل الشحنات'),
        ),
      if (showAdminTab)
        NavigationRailDestination(
          icon: Badge(
            isLabelVisible: state.pendingVerificationProfiles.isNotEmpty,
            label: Text('${state.pendingVerificationProfiles.length}'),
            child: const Icon(Icons.admin_panel_settings_outlined),
          ),
          selectedIcon: const Icon(Icons.admin_panel_settings_rounded),
          label: const Text('الإدارة العليا'),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 900;
        final isCompactPhone = width < 430;

        return Scaffold(
          drawer: _buildDrawer(
            context,
            state,
            showWholesalerTab,
            showDriverTab,
            showAdminTab,
          ),
          appBar: AppBar(
            titleSpacing: isCompactPhone ? 10 : 16,
            title: InkWell(
              onTap: () => _goToTab(0),
              borderRadius: BorderRadius.circular(10),
              child: JomlaLogo(
                iconSize: isCompactPhone ? 28 : 34,
                wordmarkWidth: isCompactPhone ? 74 : 92,
              ),
            ),
            actions: [
              // Notifications Bell with live unread count
              if (state.isLoggedIn)
                IconButton(
                  tooltip: 'الإشعارات والعروض',
                  onPressed: _openNotifications,
                  icon: Badge(
                    isLabelVisible: state.unreadNotificationsCount > 0,
                    label: Text('${state.unreadNotificationsCount}'),
                    child: const Icon(
                      Icons.notifications_outlined,
                      color: JomlaColors.navyDark,
                    ),
                  ),
                ),

              // Cart Pill with live count & JOD subtotal
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: InkWell(
                  onTap: () => _goToTab(1),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: isCompactPhone ? 8 : 11),
                    decoration: BoxDecoration(
                      color: JomlaColors.iceTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: JomlaColors.oceanBlue.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.shopping_cart_rounded,
                            size: 18, color: JomlaColors.oceanBlue),
                        const SizedBox(width: 5),
                        Text(
                          '${state.cartItemCount}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: JomlaColors.navyDark,
                          ),
                        ),
                        if (!isCompactPhone &&
                            state.canViewPrices &&
                            state.cartSubtotal > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: JomlaColors.oceanBlue,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              JodFormatter.format(state.cartSubtotal),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Account Button
              Padding(
                padding: EdgeInsets.only(
                  left: isCompactPhone ? 8 : 12,
                  top: 8,
                  bottom: 8,
                ),
                child: OutlinedButton.icon(
                  onPressed: () => _showAccountSheet(context),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.symmetric(
                        horizontal: isCompactPhone ? 9 : 12),
                  ),
                  icon: Icon(
                    state.isLoggedIn
                        ? (state.canViewPrices
                            ? Icons.verified_user_rounded
                            : Icons.hourglass_top_rounded)
                        : Icons.person_outline_rounded,
                    size: 18,
                    color: state.canViewPrices
                        ? JomlaColors.success
                        : JomlaColors.oceanBlue,
                  ),
                  label: Text(
                    state.isLoggedIn
                        ? (state.currentProfile?.roleLabelAr ?? 'حسابي')
                        : (isCompactPhone ? 'دخول' : 'دخول / تسجيل'),
                    style: TextStyle(fontSize: isCompactPhone ? 12 : 12.5),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Row(
              children: [
                if (isDesktop)
                  NavigationRail(
                    selectedIndex: safeIndex,
                    onDestinationSelected: _goToTab,
                    extended: width >= 1180,
                    backgroundColor: JomlaColors.surface,
                    indicatorColor: JomlaColors.iceTint,
                    selectedIconTheme:
                        const IconThemeData(color: JomlaColors.oceanBlue),
                    selectedLabelTextStyle: const TextStyle(
                      color: JomlaColors.oceanBlue,
                      fontWeight: FontWeight.w800,
                    ),
                    destinations: railDestinations,
                  ),
                if (isDesktop) const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      if (state.appSettings.announcementEnabled &&
                          state.appSettings.announcementBanner.isNotEmpty &&
                          _dismissedAnnouncementText !=
                              state.appSettings.announcementBanner)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          color: JomlaColors.navyDark,
                          child: Row(
                            children: [
                              const SizedBox(width: 28),
                              Expanded(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.campaign_rounded,
                                        color: Colors.amberAccent, size: 18),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        state.appSettings.announcementBanner,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: state.isAdmin
                                    ? 'حذف وإخفاء شريط الإعلان للجميع'
                                    : 'إغلاق الإعلان',
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () async {
                                  if (state.isAdmin) {
                                    final err = await state
                                        .adminClearAnnouncementBanner();
                                    if (!context.mounted) return;
                                    if (err != null) {
                                      JomlaToast.error(context, err);
                                    } else {
                                      JomlaToast.success(
                                        context,
                                        'تم إخفاء وحذف شريط الإعلان العلوي للجميع ✓',
                                      );
                                    }
                                  } else {
                                    setState(() {
                                      _dismissedAnnouncementText =
                                          state.appSettings.announcementBanner;
                                    });
                                  }
                                },
                                icon: Icon(
                                  state.isAdmin
                                      ? Icons.delete_outline_rounded
                                      : Icons.close_rounded,
                                  color: Colors.white70,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Expanded(
                        child: IndexedStack(
                          index: safeIndex,
                          children: screens,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: isDesktop
              ? null
              : NavigationBar(
                  selectedIndex: safeIndex,
                  onDestinationSelected: _goToTab,
                  backgroundColor: JomlaColors.surface,
                  indicatorColor: JomlaColors.iceTint,
                  destinations: navItems,
                ),
        );
      },
    );
  }
}
