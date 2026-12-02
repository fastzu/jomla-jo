import '../core/utils/jod_formatter.dart';

class ProductModel {
  final String id;
  final String wholesalerId;
  final String? categoryId;
  final String title;
  final String? description;
  final List<String> images;
  final String? videoUrl;
  final String unitType; // قطعة، دزينة 12 حبة، كرتونة 24 حبة، طقم
  final int unitsPerPack;
  final double pricePerUnit; // Price per packaging unit in JOD (3 decimals)
  final int moq; // Minimum order quantity (in packaging units)
  final int stockQuantity;
  final bool isNewArrival;
  final DateTime createdAt;

  // Joined / hydrated display helpers
  final String? wholesalerName;
  final String? wholesalerCity;
  final String? wholesalerWarehouse;
  final double? wholesalerMinOrder;

  const ProductModel({
    required this.id,
    required this.wholesalerId,
    this.categoryId,
    required this.title,
    this.description,
    this.images = const [],
    this.videoUrl,
    required this.unitType,
    this.unitsPerPack = 1,
    required this.pricePerUnit,
    this.moq = 1,
    this.stockQuantity = 0,
    this.isNewArrival = true,
    required this.createdAt,
    this.wholesalerName,
    this.wholesalerCity,
    this.wholesalerWarehouse,
    this.wholesalerMinOrder,
  });

  double get pricePerSinglePiece =>
      JodFormatter.pricePerPiece(pricePerUnit, unitsPerPack);

  String get skuCode =>
      'JML-${id.replaceAll('-', '').substring(0, id.replaceAll('-', '').length >= 6 ? 6 : id.replaceAll('-', '').length).toUpperCase()}';

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawImages = json['images'];
    final imageList = rawImages is List
        ? rawImages.map((e) => e.toString()).toList()
        : <String>[];

    final profileData = json['profiles'] as Map<String, dynamic>?;

    return ProductModel(
      id: json['id'] as String,
      wholesalerId: json['wholesaler_id'] as String,
      categoryId: json['category_id'] as String?,
      title: (json['title'] ?? '') as String,
      description: json['description'] as String?,
      images: imageList,
      videoUrl: json['video_url'] as String?,
      unitType: (json['unit_type'] ?? 'كرتونة') as String,
      unitsPerPack: ((json['units_per_pack'] ?? 1) as num).toInt(),
      pricePerUnit:
          JodFormatter.round3(((json['price_per_unit'] ?? 0) as num).toDouble()),
      moq: ((json['moq'] ?? 1) as num).toInt(),
      stockQuantity: ((json['stock_quantity'] ?? 0) as num).toInt(),
      isNewArrival: (json['is_new_arrival'] ?? false) as bool,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      wholesalerName: profileData?['business_name'] as String? ??
          json['wholesaler_name'] as String?,
      wholesalerCity:
          profileData?['city'] as String? ?? json['wholesaler_city'] as String?,
      wholesalerWarehouse: profileData?['address_details'] as String? ??
          json['wholesaler_warehouse'] as String?,
      wholesalerMinOrder: profileData?['min_order_amount'] != null
          ? (profileData!['min_order_amount'] as num).toDouble()
          : (json['wholesaler_min_order'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toDbInsertJson() {
    return {
      'wholesaler_id': wholesalerId,
      'category_id': categoryId,
      'title': title,
      'description': description,
      'images': images,
      'video_url': videoUrl,
      'unit_type': unitType,
      'units_per_pack': unitsPerPack,
      'price_per_unit': JodFormatter.round3(pricePerUnit),
      'moq': moq,
      'stock_quantity': stockQuantity,
      'is_new_arrival': isNewArrival,
    };
  }

  ProductModel copyWith({
    String? title,
    String? description,
    String? categoryId,
    List<String>? images,
    String? videoUrl,
    String? unitType,
    int? unitsPerPack,
    double? pricePerUnit,
    int? moq,
    int? stockQuantity,
    bool? isNewArrival,
    String? wholesalerName,
    String? wholesalerCity,
    String? wholesalerWarehouse,
    double? wholesalerMinOrder,
  }) {
    return ProductModel(
      id: id,
      wholesalerId: wholesalerId,
      categoryId: categoryId ?? this.categoryId,
      title: title ?? this.title,
      description: description ?? this.description,
      images: images ?? this.images,
      videoUrl: videoUrl ?? this.videoUrl,
      unitType: unitType ?? this.unitType,
      unitsPerPack: unitsPerPack ?? this.unitsPerPack,
      pricePerUnit: pricePerUnit != null
          ? JodFormatter.round3(pricePerUnit)
          : this.pricePerUnit,
      moq: moq ?? this.moq,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      isNewArrival: isNewArrival ?? this.isNewArrival,
      createdAt: createdAt,
      wholesalerName: wholesalerName ?? this.wholesalerName,
      wholesalerCity: wholesalerCity ?? this.wholesalerCity,
      wholesalerWarehouse: wholesalerWarehouse ?? this.wholesalerWarehouse,
      wholesalerMinOrder: wholesalerMinOrder ?? this.wholesalerMinOrder,
    );
  }
}
