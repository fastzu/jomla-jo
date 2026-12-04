class DriverInvitationModel {
  final String id;
  final String orderId;
  final String? subOrderId;
  final String driverId;
  final String driverName;
  final String driverPhone;
  final String? invitedBy;
  final String invitedByName;
  final String orderNumber;
  final String shippingCity;
  final String? shippingAddress;
  final String? note;
  final String status; // 'pending' | 'accepted' | 'rejected' | 'cancelled'
  final DateTime createdAt;
  final DateTime? respondedAt;

  const DriverInvitationModel({
    required this.id,
    required this.orderId,
    this.subOrderId,
    required this.driverId,
    this.driverName = '',
    this.driverPhone = '',
    this.invitedBy,
    this.invitedByName = '',
    this.orderNumber = '',
    this.shippingCity = 'عمّان',
    this.shippingAddress,
    this.note,
    this.status = 'pending',
    required this.createdAt,
    this.respondedAt,
  });

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';

  String get statusLabelAr {
    switch (status) {
      case 'accepted':
        return 'قبل السائق الدعوة ✓';
      case 'rejected':
        return 'رفض السائق الدعوة';
      case 'cancelled':
        return 'ملغاة';
      default:
        return 'بانتظار رد السائق';
    }
  }

  factory DriverInvitationModel.fromJson(Map<String, dynamic> json) {
    final drv = json['profiles'] as Map<String, dynamic>?;
    return DriverInvitationModel(
      id: json['id'].toString(),
      orderId: json['order_id'].toString(),
      subOrderId: json['sub_order_id']?.toString(),
      driverId: json['driver_id'].toString(),
      driverName: (drv?['full_name'] ?? json['driver_name'] ?? 'سائق شاحنة')
          .toString(),
      driverPhone: (drv?['phone'] ?? json['driver_phone'] ?? '').toString(),
      invitedBy: json['invited_by']?.toString(),
      invitedByName: (json['invited_by_name'] ?? '').toString(),
      orderNumber: (json['order_number'] ?? '').toString(),
      shippingCity: (json['shipping_city'] ?? 'عمّان').toString(),
      shippingAddress: json['shipping_address']?.toString(),
      note: json['note']?.toString(),
      status: (json['status'] ?? 'pending').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      respondedAt: json['responded_at'] != null
          ? DateTime.tryParse(json['responded_at'].toString())
          : null,
    );
  }

  DriverInvitationModel copyWith({
    String? status,
    DateTime? respondedAt,
  }) {
    return DriverInvitationModel(
      id: id,
      orderId: orderId,
      subOrderId: subOrderId,
      driverId: driverId,
      driverName: driverName,
      driverPhone: driverPhone,
      invitedBy: invitedBy,
      invitedByName: invitedByName,
      orderNumber: orderNumber,
      shippingCity: shippingCity,
      shippingAddress: shippingAddress,
      note: note,
      status: status ?? this.status,
      createdAt: createdAt,
      respondedAt: respondedAt ?? this.respondedAt,
    );
  }
}

/// Company-specific fleet membership linking a Wholesaler to their own private Delivery Drivers.
class CompanyDriverLinkModel {
  final String id;
  final String wholesalerId;
  final String driverId;
  final String wholesalerName;
  final String driverName;
  final String driverPhone;
  final String status; // 'pending' | 'accepted' | 'rejected'
  final DateTime createdAt;
  final DateTime? respondedAt;

  const CompanyDriverLinkModel({
    required this.id,
    required this.wholesalerId,
    required this.driverId,
    this.wholesalerName = '',
    this.driverName = '',
    this.driverPhone = '',
    this.status = 'pending',
    required this.createdAt,
    this.respondedAt,
  });

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';

  String get statusLabelAr {
    switch (status) {
      case 'accepted':
        return 'منضم لفريق الشركة ✓';
      case 'rejected':
        return 'رفض الدعوة';
      default:
        return 'بانتظار قبول السائق';
    }
  }

  factory CompanyDriverLinkModel.fromJson(Map<String, dynamic> json) {
    return CompanyDriverLinkModel(
      id: json['id'].toString(),
      wholesalerId: json['wholesaler_id'].toString(),
      driverId: json['driver_id'].toString(),
      wholesalerName: (json['wholesaler_name'] ?? '').toString(),
      driverName: (json['driver_name'] ?? 'سائق').toString(),
      driverPhone: (json['driver_phone'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      respondedAt: json['responded_at'] != null
          ? DateTime.tryParse(json['responded_at'].toString())
          : null,
    );
  }

  CompanyDriverLinkModel copyWith({String? status, DateTime? respondedAt}) {
    return CompanyDriverLinkModel(
      id: id,
      wholesalerId: wholesalerId,
      driverId: driverId,
      wholesalerName: wholesalerName,
      driverName: driverName,
      driverPhone: driverPhone,
      status: status ?? this.status,
      createdAt: createdAt,
      respondedAt: respondedAt ?? this.respondedAt,
    );
  }
}
