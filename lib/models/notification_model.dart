class AppNotificationModel {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String type; // 'general' | 'discount' | 'order' | 'wallet' | 'system'
  final String? couponCode;
  final bool isRead;
  final DateTime createdAt;

  const AppNotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    this.type = 'general',
    this.couponCode,
    this.isRead = false,
    required this.createdAt,
  });

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) {
    return AppNotificationModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: (json['title'] ?? '') as String,
      body: (json['body'] ?? '') as String,
      type: (json['type'] ?? 'general') as String,
      couponCode: json['coupon_code'] as String?,
      isRead: (json['is_read'] ?? false) as bool,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  AppNotificationModel copyWith({bool? isRead}) {
    return AppNotificationModel(
      id: id,
      userId: userId,
      title: title,
      body: body,
      type: type,
      couponCode: couponCode,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
