import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../state/app_state.dart';
import '../../widgets/jomla_logo.dart';
import '../auth/auth_screen.dart';
import '../cart/cart_screen.dart';
import '../dashboard/admin_dashboard_screen.dart';
import '../dashboard/wholesaler_dashboard_screen.dart';
import '../legal/legal_screen.dart';
import '../orders/retailer_orders_screen.dart';
import '../storefront/storefront_screen.dart';
import '../wholesaler/wholesaler_profile_screen.dart';

class MainShell extends StatefulWidget {
  final VoidCallback onReplaySplash;

  const MainShell({super.key, required this.onReplaySplash});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  void _goToTab(int idx) {
    setState(() => _selectedIndex = idx);
  }

  void _openAuth() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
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

    ScaffoldMessenger.of(parentContext).showSnackBar(
      SnackBar(
        content: Text(err ?? 'تم حذف حسابك نهائياً بنجاح.'),
        backgroundColor: err == null ? JomlaColors.success : JomlaColors.danger,
      ),
    );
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
            return Container(
              decoration: const BoxDecoration(
                color: JomlaColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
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

                    if (profile != null) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: JomlaColors.iceTint,
                          child: Icon(
                            profile.isAdmin
                                ? Icons.admin_panel_settings_rounded
                                : profile.isWholesaler
                                    ? Icons.warehouse_rounded
                                    : Icons.storefront_rounded,
                            color: JomlaColors.oceanBlue,
                          ),
                        ),
                        title: Text(
                          profile.businessName,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${profile.fullName} • ${profile.roleLabelAr} • ${profile.isVerified ? "موثّق ✓" : "قيد التوثيق ⏳"}',
                        ),
                      ),
                      if (profile.isWholesaler)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.store_mall_directory_rounded,
                              color: JomlaColors.oceanBlue),
                          title: const Text('معاينة بروفايل مستودعي ومنتجاتي',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          trailing:
                              const Icon(Icons.arrow_forward_ios_rounded, size: 15),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => WholesalerProfileScreen(
                                  wholesalerId: profile.id,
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
                      trailing:
                          const Icon(Icons.arrow_forward_ios_rounded, size: 15),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LegalScreen(),
                          ),
                        );
                      },
                    ),

                    if (profile != null) ...[
                      const Divider(),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await app.signOut();
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                              icon: const Icon(Icons.logout_rounded, size: 18),
                              label: const Text('تسجيل الخروج'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: JomlaColors.danger,
                                side: BorderSide(
                                  color:
                                      JomlaColors.danger.withValues(alpha: 0.45),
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
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    final screens = [
      StorefrontScreen(onOpenCart: () => _goToTab(1)),
      CartScreen(onBrowseStore: () => _goToTab(0)),
      const RetailerOrdersScreen(),
      WholesalerDashboardScreen(onOpenCart: () => _goToTab(1)),
      const AdminDashboardScreen(),
    ];

    final navItems = [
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
      const NavigationDestination(
        icon: Icon(Icons.warehouse_outlined),
        selectedIcon: Icon(Icons.warehouse_rounded),
        label: 'التاجر',
      ),
      NavigationDestination(
        icon: Badge(
          isLabelVisible:
              state.isAdmin && state.pendingVerificationProfiles.isNotEmpty,
          label: Text('${state.pendingVerificationProfiles.length}'),
          child: const Icon(Icons.admin_panel_settings_outlined),
        ),
        selectedIcon: const Icon(Icons.admin_panel_settings_rounded),
        label: 'الإدارة',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: InkWell(
              onTap: () => _goToTab(0),
              borderRadius: BorderRadius.circular(10),
              child: const JomlaLogo(iconSize: 34, wordmarkWidth: 92),
            ),
            actions: [
              // Cart Pill with live count & JOD subtotal
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: InkWell(
                  onTap: () => _goToTab(1),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11),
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
                        const SizedBox(width: 6),
                        Text(
                          '${state.cartItemCount}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: JomlaColors.navyDark,
                          ),
                        ),
                        if (state.canViewPrices && state.cartSubtotal > 0) ...[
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
              const SizedBox(width: 8),

              // Account Button
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
                child: OutlinedButton.icon(
                  onPressed: () => _showAccountSheet(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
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
                        ? state.currentProfile!.roleLabelAr
                        : 'دخول / تسجيل',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
          body: Row(
            children: [
              if (isDesktop)
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _goToTab,
                  extended: constraints.maxWidth >= 1180,
                  backgroundColor: JomlaColors.surface,
                  indicatorColor: JomlaColors.iceTint,
                  selectedIconTheme:
                      const IconThemeData(color: JomlaColors.oceanBlue),
                  selectedLabelTextStyle: const TextStyle(
                    color: JomlaColors.oceanBlue,
                    fontWeight: FontWeight.w800,
                  ),
                  destinations: [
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
                      label: const Text('السلة المقسّمة'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long_rounded),
                      label: Text('طلباتي وفواتيري'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.warehouse_outlined),
                      selectedIcon: Icon(Icons.warehouse_rounded),
                      label: Text('لوحة تاجر الجملة'),
                    ),
                    NavigationRailDestination(
                      icon: Badge(
                        isLabelVisible: state.isAdmin &&
                            state.pendingVerificationProfiles.isNotEmpty,
                        label: Text(
                            '${state.pendingVerificationProfiles.length}'),
                        child: const Icon(Icons.admin_panel_settings_outlined),
                      ),
                      selectedIcon:
                          const Icon(Icons.admin_panel_settings_rounded),
                      label: const Text('الإدارة العليا'),
                    ),
                  ],
                ),
              if (isDesktop) const VerticalDivider(width: 1),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  children: screens,
                ),
              ),
            ],
          ),
          bottomNavigationBar: isDesktop
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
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
