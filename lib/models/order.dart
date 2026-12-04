import '../core/utils/jod_formatter.dart';

class OrderItemModel {
  final String id;
  final String subOrderId;
  final String productId;
  final int quantity;
  final double unitPrice;

  // Hydrated fields for display, invoices, and packing slips
  final String productTitle;
  final String unitType;
  final int unitsPerPack;
  final String skuCode;

  const OrderItemModel({
    required this.id,
    required this.subOrderId,
    required this.productId,
    required this.quantity,
    required this.unitPrice,
    this.productTitle = '',
    this.unitType = 'كرتونة',
    this.unitsPerPack = 1,
    this.skuCode = '',
  });

  double get lineTotal => JodFormatter.round3(quantity * unitPrice);

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    final prod = json['products'] as Map<String, dynamic>?;
    final pid = json['product_id'] as String;
    final cleanId = pid.replaceAll('-', '');
    final defaultSku =
        'JML-${cleanId.substring(0, cleanId.length >= 6 ? 6 : cleanId.length).toUpperCase()}';

    return OrderItemModel(
      id: json['id'] as String,
      subOrderId: json['sub_order_id'] as String,
      productId: pid,
      quantity: ((json['quantity'] ?? 1) as num).toInt(),
      unitPrice:
          JodFormatter.round3(((json['unit_price'] ?? 0) as num).toDouble()),
      productTitle: (prod?['title'] ?? json['product_title'] ?? 'منتج جملة')
          as String,
      unitType:
          (prod?['unit_type'] ?? json['unit_type'] ?? 'كرتونة') as String,
      unitsPerPack:
          ((prod?['units_per_pack'] ?? json['units_per_pack'] ?? 1) as num)
              .toInt(),
      skuCode: (json['sku_code'] ?? defaultSku) as String,
    );
  }
}

class SubOrderModel {
  final String id;
  final String parentOrderId;
  final String wholesalerId;
  final double subtotal;
  final double commissionAmount; // 5% platform fee
  final double wholesalerPayout; // subtotal - commission
  final String status; // 'new' | 'packed' | 'handed_to_shipping' | 'cancelled' | 'replacement_offered'
  final String? cancellationReason;
  final String? replacementProductId;
  final String? replacementProductTitle;
  final String? replacementNote;
  final String? replacementStatus; // 'pending' | 'accepted' | 'rejected'
  final DateTime createdAt;

  // Hydrated fields
  final String wholesalerName;
  final String wholesalerCity;
  final String wholesalerPhone;
  final String parentOrderNumber;
  final String deliveryMethod;
  final String shippingCity;
  final String retailerName;
  final String retailerPhone;
  final String paymentMethod; // 'cod' | 'cliq' | 'card' | 'cheque'
  final String paymentStatus; // 'unpaid' | 'pending' | 'paid' | 'failed'
  final String parentOrderStatus; // 'pending' | 'processing' | 'shipped' | 'delivered' | 'cancelled'
  final String? shippingMapsUrl;
  final DateTime? chequeDueDate;
  final String? chequeBankName;
  final String? chequeNumber;
  final String? chequeNotes;
  final String? chequeStatus; // 'proposed' | 'counter_proposed' | 'agreed' | 'cleared' | 'rejected'
  final DateTime? chequeCounterDueDate;
  final String? chequeCounterNote;
  final String? chequeVerificationStatus; // 'verified' | 'warning' | 'rejected' | 'unverified'
  final int? chequeVerificationScore;
  final String? chequeVerificationNotes;
  final String? driverName;
  final List<OrderItemModel> items;

  const SubOrderModel({
    required this.id,
    required this.parentOrderId,
    required this.wholesalerId,
    required this.subtotal,
    required this.commissionAmount,
    required this.wholesalerPayout,
    required this.status,
    this.cancellationReason,
    this.replacementProductId,
    this.replacementProductTitle,
    this.replacementNote,
    this.replacementStatus,
    required this.createdAt,
    this.wholesalerName = '',
    this.wholesalerCity = 'عمّان',
    this.wholesalerPhone = '',
    this.parentOrderNumber = '',
    this.deliveryMethod = 'delivery',
    this.shippingCity = 'عمّان',
    this.retailerName = '',
    this.retailerPhone = '',
    this.paymentMethod = 'cod',
    this.paymentStatus = 'unpaid',
    this.parentOrderStatus = 'pending',
    this.shippingMapsUrl,
    this.chequeDueDate,
    this.chequeBankName,
    this.chequeNumber,
    this.chequeNotes,
    this.chequeStatus,
    this.chequeCounterDueDate,
    this.chequeCounterNote,
    this.chequeVerificationStatus,
    this.chequeVerificationScore,
    this.chequeVerificationNotes,
    this.driverName,
    this.items = const [],
  });

  String get shortCode =>
      'SUB-${id.replaceAll('-', '').substring(0, id.replaceAll('-', '').length >= 6 ? 6 : id.replaceAll('-', '').length).toUpperCase()}';

  /// Wholesaler can cancel within the first 5 minutes only (while not yet packed/handed to shipping).
  Duration get cancelRemainingDuration {
    final deadline = createdAt.add(const Duration(minutes: 5));
    final diff = deadline.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool get canWholesalerCancel =>
      (status == 'new' || status == 'replacement_offered') &&
      cancelRemainingDuration > Duration.zero;

  /// Moves from "Incoming Orders" to "Order History" once handed to shipping or cancelled.
  bool get isCompletedOrArchived =>
      status == 'handed_to_shipping' || status == 'cancelled';

  String get statusLabelAr {
    switch (status) {
      case 'packed':
        return 'تم التجهيز';
      case 'handed_to_shipping':
        return 'سُلم لشركة الشحن';
      case 'cancelled':
        return 'ملغي من التاجر';
      case 'replacement_offered':
        return 'بانتظار رد الزبون على المنتج البديل';
      default:
        return 'طلب جديد';
    }
  }

  factory SubOrderModel.fromJson(Map<String, dynamic> json) {
    final wholesaler = json['profiles'] as Map<String, dynamic>?;
    final parentOrder = json['orders'] as Map<String, dynamic>?;
    final rawItems = json['order_items'] as List<dynamic>? ?? [];

    return SubOrderModel(
      id: json['id'] as String,
      parentOrderId: json['parent_order_id'] as String,
      wholesalerId: json['wholesaler_id'] as String,
      subtotal:
          JodFormatter.round3(((json['subtotal'] ?? 0) as num).toDouble()),
      commissionAmount: JodFormatter.round3(
          ((json['commission_amount'] ?? 0) as num).toDouble()),
      wholesalerPayout: JodFormatter.round3(
          ((json['wholesaler_payout'] ?? 0) as num).toDouble()),
      status: (json['status'] ?? 'new') as String,
      cancellationReason: json['cancellation_reason'] as String?,
      replacementProductId: json['replacement_product_id'] as String?,
      replacementProductTitle: json['replacement_product_title'] as String?,
      replacementNote: json['replacement_note'] as String?,
      replacementStatus: json['replacement_status'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      wholesalerName: (wholesaler?['business_name'] ??
          json['wholesaler_name'] ??
          'تاجر جملة') as String,
      wholesalerCity:
          (wholesaler?['city'] ?? json['wholesaler_city'] ?? 'عمّان') as String,
      wholesalerPhone:
          (wholesaler?['phone'] ?? json['wholesaler_phone'] ?? '') as String,
      parentOrderNumber: (parentOrder?['order_number'] ??
          json['parent_order_number'] ??
          '') as String,
      deliveryMethod: (parentOrder?['delivery_method'] ??
          json['delivery_method'] ??
          'delivery') as String,
      shippingCity: (parentOrder?['shipping_city'] ??
          json['shipping_city'] ??
          'عمّان') as String,
      retailerName: (parentOrder?['retailer_business_name'] ??
          json['retailer_name'] ??
          '') as String,
      retailerPhone: (parentOrder?['shipping_phone'] ??
          json['retailer_phone'] ??
          '') as String,
      paymentMethod: (parentOrder?['payment_method'] ??
          json['payment_method'] ??
          'cod') as String,
      paymentStatus: (parentOrder?['payment_status'] ??
          json['payment_status'] ??
          'unpaid') as String,
      parentOrderStatus: (parentOrder?['status'] ??
          json['parent_order_status'] ??
          'pending') as String,
      shippingMapsUrl: (parentOrder?['shipping_maps_url'] ??
          json['shipping_maps_url']) as String?,
      chequeDueDate: parentOrder?['cheque_due_date'] != null
          ? DateTime.tryParse(parentOrder!['cheque_due_date'].toString())
          : (json['cheque_due_date'] != null
              ? DateTime.tryParse(json['cheque_due_date'].toString())
              : null),
      chequeBankName: (parentOrder?['cheque_bank_name'] ??
          json['cheque_bank_name']) as String?,
      chequeNumber:
          (parentOrder?['cheque_number'] ?? json['cheque_number']) as String?,
      chequeNotes:
          (parentOrder?['cheque_notes'] ?? json['cheque_notes']) as String?,
      chequeStatus:
          (parentOrder?['cheque_status'] ?? json['cheque_status']) as String?,
      chequeCounterDueDate: parentOrder?['cheque_counter_due_date'] != null
          ? DateTime.tryParse(
              parentOrder!['cheque_counter_due_date'].toString())
          : null,
      chequeCounterNote: (parentOrder?['cheque_counter_note'] ??
          json['cheque_counter_note']) as String?,
      chequeVerificationStatus: (parentOrder?['cheque_verification_status'] ??
          json['cheque_verification_status']) as String?,
      chequeVerificationScore:
          ((parentOrder?['cheque_verification_score'] ??
                  json['cheque_verification_score']) as num?)
              ?.toInt(),
      chequeVerificationNotes: (parentOrder?['cheque_verification_notes'] ??
          json['cheque_verification_notes']) as String?,
      driverName: (parentOrder?['driver_name'] ?? json['driver_name']) as String?,
      items: rawItems
          .map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  SubOrderModel copyWith({
    String? status,
    String? cancellationReason,
    String? replacementProductId,
    String? replacementProductTitle,
    String? replacementNote,
    String? replacementStatus,
    List<OrderItemModel>? items,
    String? parentOrderNumber,
    String? deliveryMethod,
    String? shippingCity,
    String? retailerName,
    String? retailerPhone,
    String? paymentMethod,
    String? paymentStatus,
    String? parentOrderStatus,
    String? shippingMapsUrl,
    DateTime? chequeDueDate,
    String? chequeBankName,
    String? chequeNumber,
    String? chequeNotes,
    String? chequeStatus,
    DateTime? chequeCounterDueDate,
    String? chequeCounterNote,
    String? chequeVerificationStatus,
    int? chequeVerificationScore,
    String? chequeVerificationNotes,
    String? driverName,
  }) {
    return SubOrderModel(
      id: id,
      parentOrderId: parentOrderId,
      wholesalerId: wholesalerId,
      subtotal: subtotal,
      commissionAmount: commissionAmount,
      wholesalerPayout: wholesalerPayout,
      status: status ?? this.status,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      replacementProductId: replacementProductId ?? this.replacementProductId,
      replacementProductTitle:
          replacementProductTitle ?? this.replacementProductTitle,
      replacementNote: replacementNote ?? this.replacementNote,
      replacementStatus: replacementStatus ?? this.replacementStatus,
      createdAt: createdAt,
      wholesalerName: wholesalerName,
      wholesalerCity: wholesalerCity,
      wholesalerPhone: wholesalerPhone,
      parentOrderNumber: parentOrderNumber ?? this.parentOrderNumber,
      deliveryMethod: deliveryMethod ?? this.deliveryMethod,
      shippingCity: shippingCity ?? this.shippingCity,
      retailerName: retailerName ?? this.retailerName,
      retailerPhone: retailerPhone ?? this.retailerPhone,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      parentOrderStatus: parentOrderStatus ?? this.parentOrderStatus,
      shippingMapsUrl: shippingMapsUrl ?? this.shippingMapsUrl,
      chequeDueDate: chequeDueDate ?? this.chequeDueDate,
      chequeBankName: chequeBankName ?? this.chequeBankName,
      chequeNumber: chequeNumber ?? this.chequeNumber,
      chequeNotes: chequeNotes ?? this.chequeNotes,
      chequeStatus: chequeStatus ?? this.chequeStatus,
      chequeCounterDueDate: chequeCounterDueDate ?? this.chequeCounterDueDate,
      chequeCounterNote: chequeCounterNote ?? this.chequeCounterNote,
      chequeVerificationStatus:
          chequeVerificationStatus ?? this.chequeVerificationStatus,
      chequeVerificationScore:
          chequeVerificationScore ?? this.chequeVerificationScore,
      chequeVerificationNotes:
          chequeVerificationNotes ?? this.chequeVerificationNotes,
      driverName: driverName ?? this.driverName,
      items: items ?? this.items,
    );
  }
}

class MasterOrderModel {
  final String id;
  final String orderNumber;
  final String retailerId;
  final double totalAmount;
  final double shippingFee;
  final String deliveryMethod; // 'delivery' | 'pickup'
  final String? shippingCity;
  final String? shippingAddress;
  final String paymentMethod; // 'cod' | 'cliq' | 'card'
  final String paymentStatus; // 'unpaid' | 'pending' | 'paid' | 'failed' | 'refunded'
  final String? paymentProofUrl;
  final double? shippingLat;
  final double? shippingLng;
  final String? shippingMapsUrl;
  final DateTime? chequeDueDate;
  final String? chequeBankName;
  final String? chequeNumber;
  final String? chequeNotes;
  final String? chequeStatus; // 'proposed' | 'counter_proposed' | 'agreed' | 'cleared' | 'rejected'
  final DateTime? chequeCounterDueDate;
  final String? chequeCounterNote;
  final String? chequeVerificationStatus;
  final int? chequeVerificationScore;
  final String? chequeVerificationNotes;
  final String? driverId;
  final String? driverName;
  final String? driverPhone;
  final double? driverLat;
  final double? driverLng;
  final DateTime? driverLocationUpdatedAt;
  final String status; // 'pending' | 'processing' | 'shipped' | 'delivered' | 'cancelled'
  final DateTime createdAt;

  // Hydrated fields
  final String retailerName;
  final String retailerBusinessName;
  final String retailerPhone;
  final List<SubOrderModel> subOrders;

  const MasterOrderModel({
    required this.id,
    required this.orderNumber,
    required this.retailerId,
    required this.totalAmount,
    required this.shippingFee,
    required this.deliveryMethod,
    this.shippingCity,
    this.shippingAddress,
    required this.paymentMethod,
    this.paymentStatus = 'unpaid',
    this.paymentProofUrl,
    this.shippingLat,
    this.shippingLng,
    this.shippingMapsUrl,
    this.chequeDueDate,
    this.chequeBankName,
    this.chequeNumber,
    this.chequeNotes,
    this.chequeStatus,
    this.chequeCounterDueDate,
    this.chequeCounterNote,
    this.chequeVerificationStatus,
    this.chequeVerificationScore,
    this.chequeVerificationNotes,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.driverLat,
    this.driverLng,
    this.driverLocationUpdatedAt,
    required this.status,
    required this.createdAt,
    this.retailerName = '',
    this.retailerBusinessName = '',
    this.retailerPhone = '',
    this.subOrders = const [],
  });

  double get goodsSubtotal => JodFormatter.round3(totalAmount - shippingFee);

  /// Customer can cancel their own order within the first 5 minutes while pending.
  Duration get cancelRemainingDuration {
    final deadline = createdAt.add(const Duration(minutes: 5));
    final diff = deadline.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool get canCustomerCancel =>
      status == 'pending' && cancelRemainingDuration > Duration.zero;

  double get totalPlatformCommission => JodFormatter.round3(
      subOrders.fold<double>(0.0, (sum, s) => sum + s.commissionAmount));

  String get deliveryLabelAr => deliveryMethod == 'pickup'
      ? 'استلام من المستودع مباشرة'
      : 'توصيل مجمّع للمحافظات';

  String get paymentLabelAr {
    switch (paymentMethod) {
      case 'cliq':
        return 'تحويل فوري عبر كليك (CliQ)';
      case 'card':
        return 'بطاقة ائتمانية / PayTabs MEPS';
      case 'cheque':
        return 'شيك بنكي مؤجّل (باتفاق التاجر)';
      default:
        return 'الدفع عند الاستلام (COD)';
    }
  }

  String get chequeStatusLabelAr {
    switch (chequeStatus) {
      case 'agreed':
        return 'تم الاتفاق على الشيك ✓';
      case 'counter_proposed':
        return 'التاجر اقترح تاريخ استحقاق جديد';
      case 'cleared':
        return 'تم صرف الشيك ✓';
      case 'rejected':
        return 'مرفوض / ملغي';
      default:
        return 'بانتظار موافقة التاجر على الشيك';
    }
  }

  String get paymentStatusLabelAr {
    if (paymentMethod == 'cheque') {
      return chequeStatusLabelAr;
    }
    switch (paymentStatus) {
      case 'paid':
        return 'تم تأكيد الدفع';
      case 'pending':
        return paymentMethod == 'cliq'
            ? 'بانتظار مراجعة إيصال كليك'
            : 'بانتظار تأكيد الدفع الإلكتروني';
      case 'failed':
        return 'فشل الدفع / ملغي';
      case 'refunded':
        return 'مسترد';
      default:
        return paymentMethod == 'cod' ? 'الدفع عند الاستلام' : 'غير مدفوع';
    }
  }

  String? get effectiveGoogleMapsUrl {
    if (shippingMapsUrl != null && shippingMapsUrl!.trim().isNotEmpty) {
      return shippingMapsUrl!.trim();
    }
    if (shippingLat != null && shippingLng != null) {
      return 'https://www.google.com/maps/search/?api=1&query=${shippingLat!.toStringAsFixed(6)},${shippingLng!.toStringAsFixed(6)}';
    }
    return null;
  }

  bool get hasLiveDriverLocation => driverLat != null && driverLng != null;

  String? get driverGoogleMapsUrl => hasLiveDriverLocation
      ? 'https://www.google.com/maps/search/?api=1&query=${driverLat!.toStringAsFixed(6)},${driverLng!.toStringAsFixed(6)}'
      : null;

  String get statusLabelAr {
    switch (status) {
      case 'processing':
        return 'قيد التجهيز';
      case 'shipped':
        return 'تم الشحن';
      case 'delivered':
        return 'تم التسليم';
      case 'cancelled':
        return 'ملغي';
      default:
        return 'بانتظار التأكيد';
    }
  }

  /// 0..100 progress percentage for the Home tracker, OS notification, and Dynamic Island.
  int get progressPercent {
    switch (status) {
      case 'processing':
        return 50;
      case 'shipped':
        return 75;
      case 'delivered':
        return 100;
      case 'cancelled':
        return 0;
      default:
        return 25;
    }
  }

  /// 0..3 active step index (0=received, 1=processing, 2=shipped, 3=delivered)
  int get progressStepIndex {
    switch (status) {
      case 'processing':
        return 1;
      case 'shipped':
        return 2;
      case 'delivered':
        return 3;
      default:
        return 0;
    }
  }

  bool get isActiveForTracking =>
      status == 'pending' || status == 'processing' || status == 'shipped';

  factory MasterOrderModel.fromJson(Map<String, dynamic> json) {
    final retailer = json['profiles'] as Map<String, dynamic>?;
    final rawSubs = json['sub_orders'] as List<dynamic>? ?? [];
    final orderNumber = (json['order_number'] ?? '') as String;
    final deliveryMethod = (json['delivery_method'] ?? 'delivery') as String;
    final shippingCity = (json['shipping_city'] ?? 'عمّان') as String;
    final retailerBusiness = (retailer?['business_name'] ??
        json['retailer_business_name'] ??
        '') as String;
    final retailerPhone = (json['shipping_phone'] ??
        retailer?['phone'] ??
        json['retailer_phone'] ??
        '') as String;
    final paymentMethod = (json['payment_method'] ?? 'cod') as String;
    final paymentStatus = (json['payment_status'] ?? 'unpaid') as String;
    final status = (json['status'] ?? 'pending') as String;
    final shippingMapsUrl = json['shipping_maps_url'] as String?;
    final chequeDueDate = json['cheque_due_date'] != null
        ? DateTime.tryParse(json['cheque_due_date'].toString())
        : null;
    final chequeBankName = json['cheque_bank_name'] as String?;
    final chequeNumber = json['cheque_number'] as String?;
    final chequeNotes = json['cheque_notes'] as String?;
    final chequeStatus = json['cheque_status'] as String?;
    final chequeCounterDueDate = json['cheque_counter_due_date'] != null
        ? DateTime.tryParse(json['cheque_counter_due_date'].toString())
        : null;
    final chequeCounterNote = json['cheque_counter_note'] as String?;

    return MasterOrderModel(
      id: json['id'] as String,
      orderNumber: orderNumber,
      retailerId: json['retailer_id'] as String,
      totalAmount:
          JodFormatter.round3(((json['total_amount'] ?? 0) as num).toDouble()),
      shippingFee:
          JodFormatter.round3(((json['shipping_fee'] ?? 0) as num).toDouble()),
      deliveryMethod: deliveryMethod,
      shippingCity: json['shipping_city'] as String?,
      shippingAddress: json['shipping_address'] as String?,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus,
      paymentProofUrl: json['payment_proof_url'] as String?,
      shippingLat: (json['shipping_lat'] as num?)?.toDouble(),
      shippingLng: (json['shipping_lng'] as num?)?.toDouble(),
      shippingMapsUrl: shippingMapsUrl,
      chequeDueDate: chequeDueDate,
      chequeBankName: chequeBankName,
      chequeNumber: chequeNumber,
      chequeNotes: chequeNotes,
      chequeStatus: chequeStatus,
      chequeCounterDueDate: chequeCounterDueDate,
      chequeCounterNote: chequeCounterNote,
      chequeVerificationStatus: json['cheque_verification_status'] as String?,
      chequeVerificationScore:
          (json['cheque_verification_score'] as num?)?.toInt(),
      chequeVerificationNotes: json['cheque_verification_notes'] as String?,
      driverId: json['driver_id'] as String?,
      driverName: json['driver_name'] as String?,
      driverPhone: json['driver_phone'] as String?,
      driverLat: (json['driver_lat'] as num?)?.toDouble(),
      driverLng: (json['driver_lng'] as num?)?.toDouble(),
      driverLocationUpdatedAt: json['driver_location_updated_at'] != null
          ? DateTime.tryParse(json['driver_location_updated_at'].toString())
          : null,
      status: status,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      retailerName:
          (retailer?['full_name'] ?? json['retailer_name'] ?? '') as String,
      retailerBusinessName: retailerBusiness,
      retailerPhone: retailerPhone,
      subOrders: rawSubs
          .map((e) => SubOrderModel.fromJson(e as Map<String, dynamic>)
              .copyWith(
                parentOrderNumber: orderNumber,
                deliveryMethod: deliveryMethod,
                shippingCity: shippingCity,
                retailerName: retailerBusiness,
                retailerPhone: retailerPhone,
                paymentMethod: paymentMethod,
                paymentStatus: paymentStatus,
                parentOrderStatus: status,
                shippingMapsUrl: shippingMapsUrl,
                chequeDueDate: chequeDueDate,
                chequeBankName: chequeBankName,
                chequeNumber: chequeNumber,
                chequeNotes: chequeNotes,
                chequeStatus: chequeStatus,
                chequeCounterDueDate: chequeCounterDueDate,
                chequeCounterNote: chequeCounterNote,
                chequeVerificationStatus:
                    json['cheque_verification_status'] as String?,
                chequeVerificationScore:
                    (json['cheque_verification_score'] as num?)?.toInt(),
                chequeVerificationNotes:
                    json['cheque_verification_notes'] as String?,
                driverName: json['driver_name'] as String?,
              ))
          .toList(),
    );
  }

  MasterOrderModel copyWith({
    String? status,
    String? paymentStatus,
    String? driverId,
    String? driverName,
    String? driverPhone,
    double? driverLat,
    double? driverLng,
    DateTime? driverLocationUpdatedAt,
    List<SubOrderModel>? subOrders,
  }) {
    return MasterOrderModel(
      id: id,
      orderNumber: orderNumber,
      retailerId: retailerId,
      totalAmount: totalAmount,
      shippingFee: shippingFee,
      deliveryMethod: deliveryMethod,
      shippingCity: shippingCity,
      shippingAddress: shippingAddress,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentProofUrl: paymentProofUrl,
      shippingLat: shippingLat,
      shippingLng: shippingLng,
      shippingMapsUrl: shippingMapsUrl,
      chequeDueDate: chequeDueDate,
      chequeBankName: chequeBankName,
      chequeNumber: chequeNumber,
      chequeNotes: chequeNotes,
      chequeStatus: chequeStatus,
      chequeCounterDueDate: chequeCounterDueDate,
      chequeCounterNote: chequeCounterNote,
      chequeVerificationStatus: chequeVerificationStatus,
      chequeVerificationScore: chequeVerificationScore,
      chequeVerificationNotes: chequeVerificationNotes,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      driverLat: driverLat ?? this.driverLat,
      driverLng: driverLng ?? this.driverLng,
      driverLocationUpdatedAt:
          driverLocationUpdatedAt ?? this.driverLocationUpdatedAt,
      status: status ?? this.status,
      createdAt: createdAt,
      retailerName: retailerName,
      retailerBusinessName: retailerBusinessName,
      retailerPhone: retailerPhone,
      subOrders: subOrders ?? this.subOrders,
    );
  }
}
