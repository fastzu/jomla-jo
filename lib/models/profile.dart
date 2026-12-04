class UserProfile {
  final String id;
  final String fullName;
  final String phone;
  final String role; // 'wholesaler' | 'retailer' | 'admin' | 'driver'
  final String businessName;
  final String city;
  final String? addressDetails;
  final String? licenseImageUrl;
  final String? licenseQrRaw;
  final String? licenseNumber;
  final DateTime? licenseExpiryDate;
  final String? verificationMethod;
  final String? bio;
  final String? logoUrl;
  final String? coverUrl;
  final String? workingHours;
  final String? bankName;
  final String? bankAccountHolder;
  final String? bankIban;
  final String? bankCliqAlias;
  final String subscriptionPlan; // 'free' | 'pro' | 'enterprise'
  final DateTime? subscriptionExpiresAt;
  final double minOrderAmount;
  final bool isVerified;
  final bool isSuspended;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.role,
    required this.businessName,
    required this.city,
    this.addressDetails,
    this.licenseImageUrl,
    this.licenseQrRaw,
    this.licenseNumber,
    this.licenseExpiryDate,
    this.verificationMethod,
    this.bio,
    this.logoUrl,
    this.coverUrl,
    this.workingHours,
    this.bankName,
    this.bankAccountHolder,
    this.bankIban,
    this.bankCliqAlias,
    this.subscriptionPlan = 'free',
    this.subscriptionExpiresAt,
    this.minOrderAmount = 0.000,
    this.isVerified = false,
    this.isSuspended = false,
    required this.createdAt,
  });

  bool get isWholesaler => role == 'wholesaler';
  bool get isRetailer => role == 'retailer';
  bool get isAdmin => role == 'admin';
  bool get isDriver => role == 'driver';

  bool get hasActivePaidSubscription =>
      subscriptionPlan != 'free' &&
      subscriptionExpiresAt != null &&
      subscriptionExpiresAt!.isAfter(DateTime.now());

  String get roleLabelAr {
    switch (role) {
      case 'wholesaler':
        return 'تاجر جملة';
      case 'admin':
        return 'مدير المنصة';
      case 'driver':
        return 'سائق شاحنة / توصيل';
      default:
        return 'صاحب محل';
    }
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      fullName: (json['full_name'] ?? '') as String,
      phone: (json['phone'] ?? '') as String,
      role: (json['role'] ?? 'retailer') as String,
      businessName: (json['business_name'] ?? '') as String,
      city: (json['city'] ?? 'عمّان') as String,
      addressDetails: json['address_details'] as String?,
      licenseImageUrl: json['license_image_url'] as String?,
      licenseQrRaw: json['license_qr_raw'] as String?,
      licenseNumber: json['license_number'] as String?,
      licenseExpiryDate: json['license_expiry_date'] != null
          ? DateTime.tryParse(json['license_expiry_date'].toString())
          : null,
      verificationMethod: json['verification_method'] as String?,
      bio: json['bio'] as String?,
      logoUrl: json['logo_url'] as String?,
      coverUrl: json['cover_url'] as String?,
      workingHours: json['working_hours'] as String?,
      bankName: json['bank_name'] as String?,
      bankAccountHolder: json['bank_account_holder'] as String?,
      bankIban: json['bank_iban'] as String?,
      bankCliqAlias: json['bank_cliq_alias'] as String?,
      subscriptionPlan: (json['subscription_plan'] ?? 'free') as String,
      subscriptionExpiresAt: json['subscription_expires_at'] != null
          ? DateTime.tryParse(json['subscription_expires_at'].toString())
          : null,
      minOrderAmount: ((json['min_order_amount'] ?? 0) as num).toDouble(),
      isVerified: (json['is_verified'] ?? false) as bool,
      isSuspended: (json['is_suspended'] ?? false) as bool,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'id': id,
      'full_name': fullName,
      'phone': phone,
      'role': role,
      'business_name': businessName,
      'city': city,
      'address_details': addressDetails,
      'license_image_url': licenseImageUrl,
      'bio': bio,
      'logo_url': logoUrl,
      'cover_url': coverUrl,
      'working_hours': workingHours,
      'min_order_amount': minOrderAmount,
      'is_verified': false, // Strictly false on registration (also enforced by RLS)
    };
  }

  UserProfile copyWith({
    String? fullName,
    String? phone,
    String? role,
    String? businessName,
    String? city,
    String? addressDetails,
    String? licenseImageUrl,
    String? licenseQrRaw,
    String? licenseNumber,
    DateTime? licenseExpiryDate,
    String? verificationMethod,
    String? bio,
    String? logoUrl,
    String? coverUrl,
    String? workingHours,
    String? bankName,
    String? bankAccountHolder,
    String? bankIban,
    String? bankCliqAlias,
    String? subscriptionPlan,
    DateTime? subscriptionExpiresAt,
    double? minOrderAmount,
    bool? isVerified,
    bool? isSuspended,
  }) {
    return UserProfile(
      id: id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      businessName: businessName ?? this.businessName,
      city: city ?? this.city,
      addressDetails: addressDetails ?? this.addressDetails,
      licenseImageUrl: licenseImageUrl ?? this.licenseImageUrl,
      licenseQrRaw: licenseQrRaw ?? this.licenseQrRaw,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      licenseExpiryDate: licenseExpiryDate ?? this.licenseExpiryDate,
      verificationMethod: verificationMethod ?? this.verificationMethod,
      bio: bio ?? this.bio,
      logoUrl: logoUrl ?? this.logoUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      workingHours: workingHours ?? this.workingHours,
      bankName: bankName ?? this.bankName,
      bankAccountHolder: bankAccountHolder ?? this.bankAccountHolder,
      bankIban: bankIban ?? this.bankIban,
      bankCliqAlias: bankCliqAlias ?? this.bankCliqAlias,
      subscriptionPlan: subscriptionPlan ?? this.subscriptionPlan,
      subscriptionExpiresAt:
          subscriptionExpiresAt ?? this.subscriptionExpiresAt,
      minOrderAmount: minOrderAmount ?? this.minOrderAmount,
      isVerified: isVerified ?? this.isVerified,
      isSuspended: isSuspended ?? this.isSuspended,
      createdAt: createdAt,
    );
  }
}
