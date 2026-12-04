import '../core/utils/jod_formatter.dart';

class DiscountCouponModel {
  final String id;
  final String code;
  final String title;
  final String discountType; // 'percent' | 'fixed'
  final double discountValue;
  final double minOrderAmount;
  final int? maxUses;
  final int usedCount;
  final String? targetRole; // null | 'retailer' | 'wholesaler'
  final String? targetCity;
  final String? targetCategoryId;
  final List<String> targetUserIds;
  final DateTime? registeredFrom;
  final DateTime? registeredTo;
  final DateTime? expiresAt;
  final bool isActive;
  final DateTime createdAt;

  const DiscountCouponModel({
    required this.id,
    required this.code,
    required this.title,
    required this.discountType,
    required this.discountValue,
    this.minOrderAmount = 0.000,
    this.maxUses,
    this.usedCount = 0,
    this.targetRole,
    this.targetCity,
    this.targetCategoryId,
    this.targetUserIds = const [],
    this.registeredFrom,
    this.registeredTo,
    this.expiresAt,
    this.isActive = true,
    required this.createdAt,
  });

  String get valueLabelAr => discountType == 'percent'
      ? '${discountValue.toStringAsFixed(0)}%'
      : JodFormatter.format(discountValue);

  /// Pure deterministic eligibility & discount calculator (also enforced on Postgres).
  double calculateDiscountFor({
    required double subtotal,
    required String userId,
    required String userRole,
    required String userCity,
    required DateTime userRegisteredAt,
    Set<String> cartCategoryIds = const {},
  }) {
    if (!isActive) return 0.000;
    if (expiresAt != null && expiresAt!.isBefore(DateTime.now())) return 0.000;
    if (maxUses != null && usedCount >= maxUses!) return 0.000;
    if (subtotal < minOrderAmount) return 0.000;
    if (targetRole != null && targetRole!.isNotEmpty && targetRole != userRole) {
      return 0.000;
    }
    if (targetCity != null && targetCity!.isNotEmpty && targetCity != userCity) {
      return 0.000;
    }
    if (targetUserIds.isNotEmpty && !targetUserIds.contains(userId)) {
      return 0.000;
    }
    if (targetCategoryId != null &&
        targetCategoryId!.isNotEmpty &&
        !cartCategoryIds.contains(targetCategoryId)) {
      return 0.000;
    }
    final regDay = DateTime(
      userRegisteredAt.year,
      userRegisteredAt.month,
      userRegisteredAt.day,
    );
    if (registeredFrom != null) {
      final fromDay = DateTime(
        registeredFrom!.year,
        registeredFrom!.month,
        registeredFrom!.day,
      );
      if (regDay.isBefore(fromDay)) return 0.000;
    }
    if (registeredTo != null) {
      final toDay = DateTime(
        registeredTo!.year,
        registeredTo!.month,
        registeredTo!.day,
      );
      if (regDay.isAfter(toDay)) return 0.000;
    }

    final raw = discountType == 'percent'
        ? subtotal * (discountValue / 100.0)
        : discountValue;
    final clamped = raw > subtotal ? subtotal : raw;
    return JodFormatter.round3(clamped);
  }

  factory DiscountCouponModel.fromJson(Map<String, dynamic> json) {
    final rawIds = json['target_user_ids'] as List<dynamic>?;
    return DiscountCouponModel(
      id: json['id'] as String,
      code: (json['code'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      discountType: (json['discount_type'] ?? 'percent') as String,
      discountValue:
          JodFormatter.round3(((json['discount_value'] ?? 0) as num).toDouble()),
      minOrderAmount: JodFormatter.round3(
          ((json['min_order_amount'] ?? 0) as num).toDouble()),
      maxUses: (json['max_uses'] as num?)?.toInt(),
      usedCount: ((json['used_count'] ?? 0) as num).toInt(),
      targetRole: json['target_role'] as String?,
      targetCity: json['target_city'] as String?,
      targetCategoryId: json['target_category_id'] as String?,
      targetUserIds: rawIds?.map((e) => e.toString()).toList() ?? const [],
      registeredFrom: json['registered_from'] != null
          ? DateTime.tryParse(json['registered_from'].toString())
          : null,
      registeredTo: json['registered_to'] != null
          ? DateTime.tryParse(json['registered_to'].toString())
          : null,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : null,
      isActive: (json['is_active'] ?? true) as bool,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  DiscountCouponModel copyWith({bool? isActive}) {
    return DiscountCouponModel(
      id: id,
      code: code,
      title: title,
      discountType: discountType,
      discountValue: discountValue,
      minOrderAmount: minOrderAmount,
      maxUses: maxUses,
      usedCount: usedCount,
      targetRole: targetRole,
      targetCity: targetCity,
      targetCategoryId: targetCategoryId,
      targetUserIds: targetUserIds,
      registeredFrom: registeredFrom,
      registeredTo: registeredTo,
      expiresAt: expiresAt,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }
}
