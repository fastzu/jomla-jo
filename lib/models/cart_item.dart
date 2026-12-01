import '../core/utils/jod_formatter.dart';
import 'product.dart';

class CartItemModel {
  final ProductModel product;
  final int quantity;

  const CartItemModel({
    required this.product,
    required this.quantity,
  });

  double get lineTotal =>
      JodFormatter.round3(product.pricePerUnit * quantity);

  CartItemModel copyWith({int? quantity, ProductModel? product}) {
    return CartItemModel(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }

  Map<String, dynamic> toStorageJson() => {
        'product_id': product.id,
        'quantity': quantity,
      };
}

class WholesalerCartGroup {
  final String wholesalerId;
  final String wholesalerName;
  final String wholesalerCity;
  final String wholesalerWarehouse;
  final double minOrderAmount;
  final List<CartItemModel> items;

  const WholesalerCartGroup({
    required this.wholesalerId,
    required this.wholesalerName,
    required this.wholesalerCity,
    required this.wholesalerWarehouse,
    required this.minOrderAmount,
    required this.items,
  });

  double get subtotal => JodFormatter.round3(
      items.fold<double>(0.0, (sum, item) => sum + item.lineTotal));

  double get remainingForMinOrder {
    final diff = JodFormatter.round3(minOrderAmount - subtotal);
    return diff > 0 ? diff : 0.000;
  }

  bool get meetsMinimumOrder => remainingForMinOrder <= 0.0001;

  double get progressRatio {
    if (minOrderAmount <= 0) return 1.0;
    final ratio = subtotal / minOrderAmount;
    return ratio.clamp(0.0, 1.0);
  }

  int get totalPacks => items.fold<int>(0, (sum, i) => sum + i.quantity);

  double get commissionAmount => JodFormatter.calculateCommission(subtotal);

  double get wholesalerPayout => JodFormatter.calculateNetPayout(subtotal);
}
