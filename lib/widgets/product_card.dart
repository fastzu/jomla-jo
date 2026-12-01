import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/jod_formatter.dart';
import '../models/product.dart';
import 'animated_containers.dart';
import 'price_gate_badge.dart';

class ProductCard extends StatelessWidget {
  final ProductModel product;
  final bool canViewPrices;
  final bool isLoggedIn;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;
  final VoidCallback onGateTap;

  const ProductCard({
    super.key,
    required this.product,
    required this.canViewPrices,
    required this.isLoggedIn,
    required this.onTap,
    required this.onAddToCart,
    required this.onGateTap,
  });

  @override
  Widget build(BuildContext context) {
    return JomlaCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Product image + badges
          Stack(
            children: [
              Hero(
                tag: 'product-img-${product.id}',
                child: NetworkProductImage(
                  url: product.images.isNotEmpty ? product.images.first : null,
                  height: 155,
                  width: double.infinity,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(17),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: Wrap(
                  spacing: 6,
                  children: [
                    if (product.isNewArrival)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              JomlaColors.oceanBlue,
                              JomlaColors.skyBlue,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'حاوية جديدة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                bottom: 8,
                left: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: JomlaColors.navyDark.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'أقل طلب: ${product.moq}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Body details
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.warehouse_rounded,
                        size: 13,
                        color: JomlaColors.oceanBlue,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          product.wholesalerName ?? 'مستودع جملة معتمد',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: JomlaColors.oceanBlue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    product.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: JomlaColors.navyDark,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Packaging unit pill
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: JomlaColors.iceTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 13,
                          color: JomlaColors.oceanBlue,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            product.unitType,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: JomlaColors.navyDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 8),
                  if (canViewPrices) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                JodFormatter.format(product.pricePerUnit),
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: JomlaColors.navyDark,
                                ),
                              ),
                              if (product.unitsPerPack > 1)
                                Text(
                                  'الحبة: ${JodFormatter.format(product.pricePerSinglePiece)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: JomlaColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 38,
                          child: ElevatedButton.icon(
                            onPressed: onAddToCart,
                            style: ElevatedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            icon: const Icon(Icons.add_shopping_cart_rounded,
                                size: 16),
                            label: const Text(
                              'أضف',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else
                    PriceGateBadge(
                      isLoggedIn: isLoggedIn,
                      compact: true,
                      onTap: onGateTap,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
