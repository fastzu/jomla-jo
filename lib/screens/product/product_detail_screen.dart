import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/price_gate_badge.dart';
import '../auth/auth_screen.dart';
import '../wholesaler/wholesaler_profile_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final String productId;
  final VoidCallback onOpenCart;

  const ProductDetailScreen({
    super.key,
    required this.productId,
    required this.onOpenCart,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _selectedImageIndex = 0;
  int? _quantity;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final product =
        state.allProducts.where((p) => p.id == widget.productId).firstOrNull;

    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('تفاصيل المنتج')),
        body: const Center(child: Text('المنتج غير موجود')),
      );
    }

    final moq = product.moq > 0 ? product.moq : 1;
    final qty = _quantity ?? moq;
    final lineTotal = JodFormatter.round3(product.pricePerUnit * qty);
    final totalPieces = qty * product.unitsPerPack;
    final images = product.images.isNotEmpty ? product.images : <String>[''];

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل منتج الجملة'),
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 760;

                final gallerySection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Hero(
                      tag: 'product-img-${product.id}',
                      child: AspectRatio(
                        aspectRatio: 1.25,
                        child: NetworkProductImage(
                          url: images[_selectedImageIndex],
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    if (images.length > 1) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 68,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: images.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final active = index == _selectedImageIndex;
                            return GestureDetector(
                              onTap: () =>
                                  setState(() => _selectedImageIndex = index),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 68,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: active
                                        ? JomlaColors.oceanBlue
                                        : JomlaColors.border,
                                    width: active ? 2.2 : 1,
                                  ),
                                ),
                                child: NetworkProductImage(
                                  url: images[index],
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    if (product.videoUrl != null &&
                        product.videoUrl!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      JomlaCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        color: JomlaColors.iceTint,
                        onTap: () => launchUrl(
                          Uri.parse(product.videoUrl!),
                          mode: LaunchMode.externalApplication,
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.play_circle_fill_rounded,
                                color: JomlaColors.oceanBlue, size: 28),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'مشاهدة فيديو استعراض البضاعة من المستودع',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: JomlaColors.navyDark,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Icon(Icons.open_in_new_rounded,
                                size: 18, color: JomlaColors.oceanBlue),
                          ],
                        ),
                      ),
                    ],
                  ],
                );

                final infoSection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (product.isNewArrival)
                          const StatusPill(
                            text: 'حاوية جديدة',
                            color: JomlaColors.oceanBlue,
                            icon: Icons.auto_awesome_rounded,
                          ),
                        StatusPill(
                          text: 'رمز الصنف: ${product.skuCode}',
                          color: JomlaColors.textSecondary,
                        ),
                        StatusPill(
                          text: product.stockQuantity > 0
                              ? 'متوفر (${product.stockQuantity} وحدة)'
                              : 'نفدت الكمية',
                          color: product.stockQuantity > 0
                              ? JomlaColors.success
                              : JomlaColors.danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      product.title,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: JomlaColors.navyDark,
                        height: 1.35,
                      ),
                    ),
                    if (product.description != null &&
                        product.description!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        product.description!,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: JomlaColors.textSecondary,
                          height: 1.6,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Unit Breakdown Table (Prices gated by Golden Rule)
                    JomlaCard(
                      padding: const EdgeInsets.all(16),
                      color: JomlaColors.surface,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.table_chart_outlined,
                                  color: JomlaColors.oceanBlue, size: 19),
                              SizedBox(width: 6),
                              Text(
                                'تفاصيل التعبئة والتسعير بالجملة',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (state.canViewPrices)
                            Table(
                              border: TableBorder.all(
                                color: JomlaColors.border,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              children: [
                                _tableRow(
                                  'وحدة التعبئة',
                                  '${product.unitType} (${product.unitsPerPack} قطعة)',
                                  isHeader: false,
                                ),
                                _tableRow(
                                  'سعر القطعة الواحدة',
                                  JodFormatter.format(
                                      product.pricePerSinglePiece),
                                ),
                                _tableRow(
                                  'سعر الوحدة (${product.unitType})',
                                  JodFormatter.format(product.pricePerUnit),
                                  highlight: true,
                                ),
                                _tableRow(
                                  'الحد الأدنى للطلب (MOQ)',
                                  '${product.moq} × ${product.unitType}',
                                ),
                              ],
                            )
                          else ...[
                            Table(
                              border: TableBorder.all(
                                color: JomlaColors.border,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              children: [
                                _tableRow(
                                  'وحدة التعبئة',
                                  '${product.unitType} (${product.unitsPerPack} قطعة)',
                                ),
                                _tableRow(
                                  'الحد الأدنى للطلب (MOQ)',
                                  '${product.moq} × ${product.unitType}',
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            PriceGateBadge(
                              isLoggedIn: state.isLoggedIn,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AuthScreen(
                                        initialRegister: !state.isLoggedIn),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Quantity selector (strictly MOQ minimum & step) + Add to Cart
                    if (state.canViewPrices)
                      JomlaCard(
                        color: JomlaColors.iceTint.withValues(alpha: 0.6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'الكمية المطلوبة (بمضاعفات MOQ)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'الحد الأدنى والزيادة: $moq وحدة ($totalPieces قطعة إجمالاً)',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: JomlaColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    _QtyCircleButton(
                                      icon: Icons.remove_rounded,
                                      enabled: qty > moq,
                                      onTap: () => setState(
                                          () => _quantity = (qty - moq) < moq
                                              ? moq
                                              : qty - moq),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      child: Text(
                                        '$qty',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: JomlaColors.navyDark,
                                        ),
                                      ),
                                    ),
                                    _QtyCircleButton(
                                      icon: Icons.add_rounded,
                                      enabled: qty + moq <=
                                          (product.stockQuantity > 0
                                              ? product.stockQuantity
                                              : 9999),
                                      onTap: () =>
                                          setState(() => _quantity = qty + moq),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'الإجمالي الفرعي',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: JomlaColors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      JodFormatter.format(lineTotal),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: JomlaColors.oceanBlue,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: ElevatedButton.icon(
                                      onPressed: () {
                                        state.addToCart(product, quantity: qty);
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'تمت إضافة $qty × ${product.unitType} إلى السلة'),
                                            backgroundColor:
                                                JomlaColors.success,
                                            action: SnackBarAction(
                                              label: 'اذهب للسلة',
                                              textColor: Colors.white,
                                              onPressed: () {
                                                Navigator.pop(context);
                                                widget.onOpenCart();
                                              },
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                          Icons.add_shopping_cart_rounded),
                                      label: const Text('أضف إلى سلة الجملة'),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 14),

                    // Wholesaler Info Card (tappable -> opens Wholesaler Profile Page)
                    JomlaCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => WholesalerProfileScreen(
                              wholesalerId: product.wholesalerId,
                              onOpenCart: widget.onOpenCart,
                            ),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: JomlaColors.iceTint,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.warehouse_rounded,
                              color: JomlaColors.oceanBlue,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        product.wholesalerName ??
                                            'مستودع جملة معتمد',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.verified_rounded,
                                        color: JomlaColors.skyBlue, size: 17),
                                  ],
                                ),
                                Text(
                                  '${product.wholesalerCity ?? "عمّان"} — ${product.wholesalerWarehouse ?? "مستودعات الجملة"}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: JomlaColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'الحد الأدنى للطلب: ${JodFormatter.format(product.wholesalerMinOrder ?? 0.000)} • عرض بروفايل التاجر',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: JomlaColors.oceanBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_back_ios_new_rounded,
                              size: 16, color: JomlaColors.oceanBlue),
                        ],
                      ),
                    ),
                  ],
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: gallerySection),
                      const SizedBox(width: 24),
                      Expanded(flex: 6, child: infoSection),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    gallerySection,
                    const SizedBox(height: 18),
                    infoSection,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  TableRow _tableRow(
    String label,
    String value, {
    bool isHeader = false,
    bool highlight = false,
  }) {
    return TableRow(
      decoration: BoxDecoration(
        color: highlight ? JomlaColors.iceTint : Colors.transparent,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: JomlaColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(
            value,
            style: TextStyle(
              fontSize: highlight ? 14.5 : 13,
              fontWeight: FontWeight.w800,
              color: highlight ? JomlaColors.oceanBlue : JomlaColors.navyDark,
            ),
          ),
        ),
      ],
    );
  }
}

class _QtyCircleButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _QtyCircleButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: enabled ? JomlaColors.oceanBlue : JomlaColors.border,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: enabled ? Colors.white : JomlaColors.textMuted,
          size: 20,
        ),
      ),
    );
  }
}
