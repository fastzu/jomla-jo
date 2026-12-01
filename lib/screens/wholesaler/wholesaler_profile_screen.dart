import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../core/utils/whatsapp_helper.dart';
import '../../models/product.dart';
import '../../models/profile.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/price_gate_badge.dart';
import '../../widgets/product_card.dart';
import '../auth/auth_screen.dart';
import '../product/product_detail_screen.dart';

/// Dedicated Storefront Profile Page for every Wholesaler — all their products live here.
class WholesalerProfileScreen extends StatefulWidget {
  final String wholesalerId;
  final VoidCallback onOpenCart;

  const WholesalerProfileScreen({
    super.key,
    required this.wholesalerId,
    required this.onOpenCart,
  });

  @override
  State<WholesalerProfileScreen> createState() =>
      _WholesalerProfileScreenState();
}

class _WholesalerProfileScreenState extends State<WholesalerProfileScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _selectedCategoryId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAuth({bool register = false}) {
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

  void _addToCart(ProductModel product) {
    context.read<AppState>().addToCart(product);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'تمت إضافة ${product.moq} × ${product.unitType} من "${product.title}"'),
        backgroundColor: JomlaColors.navyDark,
        action: SnackBarAction(
          label: 'عرض السلة',
          textColor: JomlaColors.lightSky,
          onPressed: () {
            Navigator.pop(context);
            widget.onOpenCart();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final UserProfile? merchant = state.wholesalerById(widget.wholesalerId);
    final allMerchantProducts =
        state.productsForWholesaler(widget.wholesalerId);

    final filtered = allMerchantProducts.where((p) {
      if (_selectedCategoryId != null && p.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return p.title.toLowerCase().contains(q) ||
            (p.description ?? '').toLowerCase().contains(q) ||
            p.unitType.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    // Categories available in this wholesaler's catalog
    final merchantCatIds =
        allMerchantProducts.map((p) => p.categoryId).whereType<String>().toSet();
    final merchantCategories =
        state.categories.where((c) => merchantCatIds.contains(c.id)).toList();

    final businessName = merchant?.businessName ??
        (allMerchantProducts.isNotEmpty
            ? allMerchantProducts.first.wholesalerName ?? 'مستودع جملة معتمد'
            : 'بروفايل التاجر');
    final city = merchant?.city ??
        (allMerchantProducts.isNotEmpty
            ? allMerchantProducts.first.wholesalerCity ?? 'عمّان'
            : 'عمّان');
    final address = merchant?.addressDetails ??
        (allMerchantProducts.isNotEmpty
            ? allMerchantProducts.first.wholesalerWarehouse ?? ''
            : '');
    final minOrder = merchant?.minOrderAmount ??
        (allMerchantProducts.isNotEmpty
            ? allMerchantProducts.first.wholesalerMinOrder ?? 0.000
            : 0.000);

    return Scaffold(
      appBar: AppBar(
        title: Text(businessName),
        actions: [
          if (state.canViewPrices)
            IconButton(
              onPressed: () {
                Navigator.pop(context);
                widget.onOpenCart();
              },
              icon: Badge(
                isLabelVisible: state.cartItemCount > 0,
                label: Text('${state.cartItemCount}'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // Branded Wholesaler Profile Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: const LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [
                              JomlaColors.navyDark,
                              JomlaColors.oceanBlue,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  JomlaColors.oceanBlue.withValues(alpha: 0.22),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Container(
                                    width: 72,
                                    height: 72,
                                    color: Colors.white.withValues(alpha: 0.14),
                                    child: (merchant?.logoUrl != null &&
                                            merchant!.logoUrl!.isNotEmpty)
                                        ? Image.network(
                                            merchant.logoUrl!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(
                                              Icons.warehouse_rounded,
                                              color: Colors.white,
                                              size: 36,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.warehouse_rounded,
                                            color: Colors.white,
                                            size: 36,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            businessName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          if (merchant?.isVerified ?? true)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                color: JomlaColors.skyBlue
                                                    .withValues(alpha: 0.25),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.verified_rounded,
                                                      size: 14,
                                                      color:
                                                          JomlaColors.iceBlue),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    'مستودع موثّق',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(Icons.location_on_outlined,
                                              color: JomlaColors.iceBlue,
                                              size: 16),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              address.isNotEmpty
                                                  ? '$city — $address'
                                                  : city,
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.88),
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (merchant?.workingHours != null &&
                                          merchant!.workingHours!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.schedule_rounded,
                                                color: JomlaColors.iceBlue,
                                                size: 15),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                merchant.workingHours!,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.8),
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (merchant?.bio != null &&
                                merchant!.bio!.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                merchant.bio!,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  fontSize: 13.5,
                                  height: 1.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    _ProfileMetricPill(
                                      icon: Icons.payments_outlined,
                                      label:
                                          'الحد الأدنى للطلب: ${JodFormatter.format(minOrder)}',
                                    ),
                                    _ProfileMetricPill(
                                      icon: Icons.inventory_2_outlined,
                                      label:
                                          '${allMerchantProducts.length} منتج متاح',
                                    ),
                                  ],
                                ),
                                if (state.canViewPrices &&
                                    merchant?.phone != null &&
                                    merchant!.phone.isNotEmpty)
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      WhatsAppHelper.openWhatsApp(
                                        phone: merchant.phone,
                                        message:
                                            'مرحباً $businessName، أتواصل معكم من خلال منصة جُملة (Jomla.jo) للاستفسار عن بضاعة الجملة.',
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: JomlaColors.whatsapp,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.chat_rounded,
                                        size: 18),
                                    label: const Text('تواصل مع المستودع'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (!state.canViewPrices) ...[
                        const SizedBox(height: 12),
                        PriceGateBadge(
                          isLoggedIn: state.isLoggedIn,
                          onTap: () => _openAuth(register: !state.isLoggedIn),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Search & Category filter inside this Wholesaler's Profile
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'ابحث داخل منتجات $businessName...',
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: JomlaColors.oceanBlue),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                )
                              : null,
                        ),
                      ),

                      if (merchantCategories.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: ChoiceChip(
                                  label: const Text('الكل'),
                                  selected: _selectedCategoryId == null,
                                  onSelected: (_) => setState(
                                      () => _selectedCategoryId = null),
                                ),
                              ),
                              ...merchantCategories.map(
                                (cat) => Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: ChoiceChip(
                                    label: Text(cat.nameAr),
                                    selected: _selectedCategoryId == cat.id,
                                    onSelected: (_) => setState(
                                      () => _selectedCategoryId =
                                          _selectedCategoryId == cat.id
                                              ? null
                                              : cat.id,
                                    ),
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
              ),
            ),
          ),

          // Wholesaler's Products Grid
          if (filtered.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: Text(
                    'لا توجد منتجات مطابقة في بروفايل هذا التاجر حالياً.',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: JomlaColors.textSecondary,
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.crossAxisExtent;
                  int crossAxisCount = 1;
                  if (width >= 1150) {
                    crossAxisCount = 4;
                  } else if (width >= 820) {
                    crossAxisCount = 3;
                  } else if (width >= 520) {
                    crossAxisCount = 2;
                  }

                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      mainAxisExtent: 350,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final product = filtered[index];
                        return FadeSlideIn(
                          delayMs: (index % 4) * 50,
                          child: ProductCard(
                            product: product,
                            canViewPrices: state.canViewPrices,
                            isLoggedIn: state.isLoggedIn,
                            onTap: () => _openProduct(product),
                            onAddToCart: () => _addToCart(product),
                            onGateTap: () =>
                                _openAuth(register: !state.isLoggedIn),
                          ),
                        );
                      },
                      childCount: filtered.length,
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

class _ProfileMetricPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ProfileMetricPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: JomlaColors.iceBlue),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}
