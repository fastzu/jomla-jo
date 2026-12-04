import 'package:material_ui/material_ui.dart';
import '../../widgets/jomla_toast.dart';
import 'package:provider/provider.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/product.dart';
import '../../models/profile.dart';
import '../../state/app_state.dart';
import '../../widgets/active_order_tracker_banner.dart';
import '../../widgets/ad_banner_carousel.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/price_gate_badge.dart';
import '../../widgets/product_card.dart';
import '../auth/auth_screen.dart';
import '../auth/license_verification_screen.dart';
import '../product/product_detail_screen.dart';
import '../wholesaler/wholesaler_profile_screen.dart';

class StorefrontScreen extends StatefulWidget {
  final VoidCallback onOpenCart;
  final VoidCallback? onOpenOrders;
  final bool isVisible;

  const StorefrontScreen({
    super.key,
    required this.onOpenCart,
    this.onOpenOrders,
    this.isVisible = true,
  });

  @override
  State<StorefrontScreen> createState() => _StorefrontScreenState();
}

class _StorefrontScreenState extends State<StorefrontScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToCatalog() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(
      520,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  IconData _categoryIcon(String slug) {
    switch (slug) {
      case 'homeware':
        return Icons.home_work_outlined;
      case 'linens':
        return Icons.bed_outlined;
      case 'gifts':
        return Icons.card_giftcard_rounded;
      case 'plastics':
        return Icons.recycling_rounded;
      case 'kitchen':
        return Icons.kitchen_rounded;
      case 'detergents':
        return Icons.cleaning_services_rounded;
      default:
        return Icons.category_outlined;
    }
  }

  void _openAuth({bool register = false}) {
    final state = context.read<AppState>();
    if (state.isLoggedIn && !state.canViewPrices) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const LicenseVerificationScreen(),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AuthScreen(initialRegister: register),
      ),
    );
  }

  void _openProduct(ProductModel product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          productId: product.id,
          onOpenCart: widget.onOpenCart,
        ),
      ),
    );
  }

  void _addToCartWithToast(ProductModel product) {
    final state = context.read<AppState>();
    state.addToCart(product);
    JomlaToast.show(context, 'تمت إضافة ${product.moq} × ${product.unitType} من "${product.title}" إلى السلة', type: JomlaToastType.info, actionLabel: 'عرض السلة', onAction: widget.onOpenCart);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final products = state.filteredProducts;
    final newArrivals = state.newArrivals;
    final wholesalers = state.verifiedWholesalers;

    return RefreshIndicator(
      onRefresh: () => state.initialize(),
      child: CustomScrollView(
        controller: _scrollCtrl,
        slivers: [
          // Sticky Search + Governorate bar
          SliverToBoxAdapter(
            child: Container(
              color: JomlaColors.surface,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth > 680;
                      final searchField = TextField(
                        controller: _searchCtrl,
                        onChanged: state.setSearchQuery,
                        decoration: InputDecoration(
                          hintText:
                              'ابحث عن منتج، كرتونة، دزينة، أو اسم مستودع في عمّان...',
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: JomlaColors.oceanBlue),
                          suffixIcon: state.searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    state.setSearchQuery('');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                      );

                      final govDropdown = Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: JomlaColors.iceTint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: JomlaColors.oceanBlue.withValues(alpha: 0.25),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: state.selectedGovernorate,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded,
                                color: JomlaColors.oceanBlue),
                            items: SupabaseConfig.jordanGovernorates
                                .map((city) => DropdownMenuItem(
                                      value: city,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.location_on_rounded,
                                              size: 16,
                                              color: JomlaColors.oceanBlue),
                                          const SizedBox(width: 6),
                                          Text(
                                            city,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) state.setGovernorate(v);
                            },
                          ),
                        ),
                      );

                      if (isWide) {
                        return Row(
                          children: [
                            Expanded(flex: 3, child: searchField),
                            const SizedBox(width: 12),
                            govDropdown,
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Text(
                                'التوصيل إلى محافظة:',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: JomlaColors.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: govDropdown),
                            ],
                          ),
                        ],
                      );
                    },
                  ),

                  // Golden Rule Status Banner if Guest or Unverified
                  if (!state.canViewPrices) ...[
                    const SizedBox(height: 12),
                    PriceGateBadge(
                      isLoggedIn: state.isLoggedIn,
                      onTap: () => _openAuth(register: !state.isLoggedIn),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Live Order Progress Tracker (Dynamic-Island style on Home when active order exists)
          if (state.activeTrackedOrders.isNotEmpty)
            SliverToBoxAdapter(
              child: ActiveOrderTrackerBanner(
                orders: state.activeTrackedOrders,
                onOpenOrders: widget.onOpenOrders,
              ),
            ),

          // Admin-Controlled Multi-Slide Ad Banner Carousel (Images & Videos, 10s auto-scroll + manual swipe)
          if (state.appSettings.adsBannerEnabled &&
              state.activeAdBanners.isNotEmpty)
            SliverToBoxAdapter(
              child: AdBannerCarousel(
                enabled: state.appSettings.adsBannerEnabled,
                isVisible: widget.isVisible,
                ads: state.activeAdBanners,
              ),
            ),

          // Hero Banner
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: FadeSlideIn(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        JomlaColors.navyDark,
                        JomlaColors.oceanBlue,
                        JomlaColors.mediumBlue,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: JomlaColors.oceanBlue.withValues(alpha: 0.25),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 620;
                      final textContent = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '🇯🇴 سوق الجملة الأول في الأردن',
                              style: TextStyle(
                                color: JomlaColors.iceBlue,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'اطلب بضاعة محلك من أكبر مستودعات الجملة في عمّان بضغطة زر',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: wide ? 23 : 18.5,
                              fontWeight: FontWeight.w800,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'أسعار مستودعات مباشرة بالدينار الأردني • توصيل مجمّع لجميع المحافظات • فواتير رسمية وإدارة ذكية للطلبات',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () {
                                  if (state.canViewPrices) {
                                    state.clearFilters();
                                    _scrollToCatalog();
                                  } else {
                                    _openAuth(register: !state.isLoggedIn);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: JomlaColors.navyDark,
                                ),
                                icon: Icon(state.canViewPrices
                                    ? Icons.verified_rounded
                                    : Icons.storefront_rounded),
                                label: Text(state.canViewPrices
                                    ? 'حسابك موثّق — تسوّق الآن'
                                    : 'وثّق محلك واكشف الأسعار'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  state.clearFilters();
                                  _scrollToCatalog();
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.55),
                                  ),
                                ),
                                icon: const Icon(Icons.local_shipping_outlined),
                                label: const Text('استعراض الحاويات الجديدة'),
                              ),
                            ],
                          ),
                        ],
                      );

                      if (!wide) return textContent;
                      return Row(
                        children: [
                          Expanded(flex: 3, child: textContent),
                          const SizedBox(width: 24),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Image.asset(
                              'assets/logo/logo_open.png',
                              width: 120,
                              height: 120,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),

          // Categories Horizontal Slider
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionHeader(
                    title: 'الأقسام الرئيسية',
                    subtitle: 'تصفّح حسب تصنيف البضاعة',
                    actionLabel: state.selectedCategoryId != null
                        ? 'عرض الكل'
                        : null,
                    onAction: state.selectedCategoryId != null
                        ? () => state.selectCategory(null)
                        : null,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 92,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: state.categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final cat = state.categories[index];
                        final selected = state.selectedCategoryId == cat.id;
                        return InkWell(
                          onTap: () => state.selectCategory(cat.id),
                          borderRadius: BorderRadius.circular(16),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 122,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              color: selected
                                  ? JomlaColors.oceanBlue
                                  : JomlaColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? JomlaColors.oceanBlue
                                    : JomlaColors.border,
                              ),
                              boxShadow: selected
                                  ? [
                                      BoxShadow(
                                        color: JomlaColors.oceanBlue
                                            .withValues(alpha: 0.25),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      )
                                    ]
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _categoryIcon(cat.slug),
                                  color: selected
                                      ? Colors.white
                                      : JomlaColors.oceanBlue,
                                  size: 26,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  cat.nameAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : JomlaColors.navyDark,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // New Arrivals (حاويات جديدة)
          if (newArrivals.isNotEmpty &&
              state.searchQuery.isEmpty &&
              state.selectedCategoryId == null &&
              state.selectedWholesalerId == null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionHeader(
                      title: 'وصل حديثاً (حاويات جديدة)',
                      subtitle: 'بضائع أضيفت للمستودعات خلال آخر 7 أيام',
                      badge: 'جديد',
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 345,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: newArrivals.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final product = newArrivals[index];
                          return SizedBox(
                            width: 245,
                            child: ProductCard(
                              product: product,
                              canViewPrices: state.canViewPrices,
                              isLoggedIn: state.isLoggedIn,
                              onTap: () => _openProduct(product),
                              onAddToCart: () => _addToCartWithToast(product),
                              onGateTap: () =>
                                  _openAuth(register: !state.isLoggedIn),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Verified Wholesalers Section
          if (wholesalers.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionHeader(
                      title: 'أبرز تجار الجملة الموثوقين',
                      subtitle: 'اضغط على أي مستودع للدخول إلى بروفايله وتصفح جميع منتجاته',
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 146,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: wholesalers.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final w = wholesalers[index];
                          final count = state.productsForWholesaler(w.id).length;
                          return _WholesalerCard(
                            wholesaler: w,
                            productCount: count,
                            selected: false,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => WholesalerProfileScreen(
                                    wholesalerId: w.id,
                                    onOpenCart: widget.onOpenCart,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Active filters banner + All Products Grid Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'كتالوج الجملة (${products.length} منتج)',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: JomlaColors.navyDark,
                          ),
                        ),
                        const Text(
                          'الأسعار المعروضة بالدينار الأردني وبنظام التعبئة بالجملة',
                          style: TextStyle(
                            fontSize: 12,
                            color: JomlaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.selectedCategoryId != null ||
                      state.selectedWholesalerId != null ||
                      state.searchQuery.isNotEmpty)
                    TextButton.icon(
                      onPressed: () {
                        _searchCtrl.clear();
                        state.clearFilters();
                      },
                      icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                      label: const Text('مسح الفلاتر'),
                    ),
                ],
              ),
            ),
          ),

          // Products Grid
          if (products.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Column(
                  children: [
                    Image.asset('assets/logo/logo_closed.png', width: 90),
                    const SizedBox(height: 12),
                    const Text(
                      'لا توجد منتجات مطابقة لخيارات البحث الحالية',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        state.clearFilters();
                      },
                      child: const Text('عرض جميع المنتجات'),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.crossAxisExtent;
                  int crossAxisCount = 1;
                  if (width >= 1150) {
                    crossAxisCount = 4;
                  } else if (width >= 820) {
                    crossAxisCount = 3;
                  } else if (width >= 390) {
                    crossAxisCount = 2;
                  }

                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: width < 480 ? 335 : 350,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final product = products[index];
                        return FadeSlideIn(
                          delayMs: (index % 4) * 55,
                          child: ProductCard(
                            product: product,
                            canViewPrices: state.canViewPrices,
                            isLoggedIn: state.isLoggedIn,
                            onTap: () => _openProduct(product),
                            onAddToCart: () => _addToCartWithToast(product),
                            onGateTap: () =>
                                _openAuth(register: !state.isLoggedIn),
                          ),
                        );
                      },
                      childCount: products.length,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? badge;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    this.badge,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      StatusPill(text: badge!, color: JomlaColors.oceanBlue),
                    ],
                  ],
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: JomlaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class _WholesalerCard extends StatelessWidget {
  final UserProfile wholesaler;
  final int productCount;
  final bool selected;
  final VoidCallback onTap;

  const _WholesalerCard({
    required this.wholesaler,
    required this.productCount,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 292,
      child: JomlaCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        color: selected ? JomlaColors.iceTint : JomlaColors.surface,
        border: Border.all(
          color: selected ? JomlaColors.oceanBlue : JomlaColors.border,
          width: selected ? 2 : 1,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: JomlaColors.oceanBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: (wholesaler.logoUrl != null &&
                          wholesaler.logoUrl!.isNotEmpty)
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            wholesaler.logoUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.warehouse_rounded,
                              color: JomlaColors.oceanBlue,
                            ),
                          ),
                        )
                      : const Icon(
                          Icons.warehouse_rounded,
                          color: JomlaColors.oceanBlue,
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              wholesaler.businessName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: JomlaColors.skyBlue,
                          ),
                        ],
                      ),
                      Text(
                        '${wholesaler.city} • ${wholesaler.addressDetails ?? "مستودع معتمد"}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: JomlaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: JomlaColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'الحد الأدنى: ${JodFormatter.format(wholesaler.minOrderAmount)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: JomlaColors.oceanBlue,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'زيارة البروفايل ($productCount)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 11, color: JomlaColors.navyDark),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
