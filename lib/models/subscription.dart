import '../core/utils/jod_formatter.dart';

class SubscriptionPlanInfo {
  final String code; // 'free' | 'pro' | 'enterprise'
  final String nameAr;
  final String taglineAr;
  final double monthlyPrice;
  final double yearlyPrice;
  final double commissionPercent;
  final List<String> featuresAr;
  final bool highlighted;

  const SubscriptionPlanInfo({
    required this.code,
    required this.nameAr,
    required this.taglineAr,
    required this.monthlyPrice,
    required this.yearlyPrice,
    required this.commissionPercent,
    required this.featuresAr,
    this.highlighted = false,
  });

  static const List<SubscriptionPlanInfo> allPlans = [
    SubscriptionPlanInfo(
      code: 'free',
      nameAr: 'الباقة الأساسية (مجانية)',
      taglineAr: 'مثالية للبدء في سوق جُملة الأردني',
      monthlyPrice: 0.000,
      yearlyPrice: 0.000,
      commissionPercent: 5.0,
      featuresAr: [
        'عمولة المنصة القياسية 5% على الطلبات',
        'نشر حتى 50 منتج جملة على بروفايلك',
        'استقبال الطلبات وإصدار بوليصات التجهيز',
        'محفظة مالية وسحب أرباح بنكي',
      ],
    ),
    SubscriptionPlanInfo(
      code: 'pro',
      nameAr: 'باقة تاجر برو (Pro)',
      taglineAr: 'تخفيض العمولة وظهور مميز لتجار الجملة النشطين',
      monthlyPrice: 29.000,
      yearlyPrice: 290.000,
      commissionPercent: 3.5,
      highlighted: true,
      featuresAr: [
        'تخفيض عمولة المنصة تلقائياً من 5% إلى 3.5%',
        'منتجات غير محدودة + استيراد إكسل بلا حدود',
        'شارة «تاجر مميز ⭐» وأولوية في نتائج البحث',
        'إشعارات وتقارير مبيعات متقدمة',
      ],
    ),
    SubscriptionPlanInfo(
      code: 'enterprise',
      nameAr: 'باقة المستودعات الكبرى',
      taglineAr: 'أقل عمولة في الأردن وأولوية تحويل بنكي فوري',
      monthlyPrice: 79.000,
      yearlyPrice: 790.000,
      commissionPercent: 2.5,
      featuresAr: [
        'أقل عمولة منصة: 2.5% فقط على جميع الطلبات',
        'ظهور حصري في الواجهة الرئيسية للمتجر',
        'أولوية فورية لتحويل أرباح الفيزا للبنك',
        'دعم فني وحساب مدير مستودعات مخصص',
      ],
    ),
  ];

  static SubscriptionPlanInfo byCode(String? code) {
    return allPlans.firstWhere(
      (p) => p.code == code,
      orElse: () => allPlans.first,
    );
  }
}

class UserSubscriptionModel {
  final String id;
  final String userId;
  final String userBusinessName;
  final String planCode;
  final String billingCycle; // 'monthly' | 'yearly'
  final double amount;
  final String paymentMethod; // 'card' | 'cliq'
  final String paymentStatus; // 'pending' | 'paid' | 'failed'
  final String? receiptUrl;
  final String status; // 'pending' | 'active' | 'cancelled' | 'expired'
  final DateTime? startsAt;
  final DateTime? expiresAt;
  final DateTime createdAt;

  const UserSubscriptionModel({
    required this.id,
    required this.userId,
    this.userBusinessName = '',
    required this.planCode,
    required this.billingCycle,
    required this.amount,
    required this.paymentMethod,
    required this.paymentStatus,
    this.receiptUrl,
    required this.status,
    this.startsAt,
    this.expiresAt,
    required this.createdAt,
  });

  String get planNameAr => SubscriptionPlanInfo.byCode(planCode).nameAr;

  String get cycleLabelAr => billingCycle == 'yearly' ? 'سنوي' : 'شهري';

  String get statusLabelAr {
    switch (status) {
      case 'active':
        return 'فعّال ومؤكّد ✓';
      case 'cancelled':
        return 'ملغي';
      case 'expired':
        return 'منتهي';
      default:
        return paymentMethod == 'card'
            ? 'بانتظار تأكيد دفع الفيزا'
            : 'بانتظار مراجعة إيصال كليك';
    }
  }

  factory UserSubscriptionModel.fromJson(Map<String, dynamic> json) {
    final prof = json['profiles'] as Map<String, dynamic>?;
    return UserSubscriptionModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      userBusinessName: (prof?['business_name'] ??
          prof?['full_name'] ??
          json['user_business_name'] ??
          'تاجر') as String,
      planCode: (json['plan_code'] ?? 'free') as String,
      billingCycle: (json['billing_cycle'] ?? 'monthly') as String,
      amount: JodFormatter.round3(((json['amount'] ?? 0) as num).toDouble()),
      paymentMethod: (json['payment_method'] ?? 'card') as String,
      paymentStatus: (json['payment_status'] ?? 'pending') as String,
      receiptUrl: json['receipt_url'] as String?,
      status: (json['status'] ?? 'pending') as String,
      startsAt: json['starts_at'] != null
          ? DateTime.tryParse(json['starts_at'].toString())
          : null,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
