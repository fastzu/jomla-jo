/// Runtime environment configuration — NO secrets or keys are hardcoded in source code.
/// Pass credentials at build/run time via:
///   flutter run --dart-define-from-file=.env.json
/// or:
///   flutter build ipa --dart-define-from-file=.env.json
class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Feature flags for digital wallets — kept false until Apple/Google developer merchant IDs are configured.
  /// Hidden from UI while false to comply with Apple App Store Guideline 2.1 (no broken/disabled placeholders).
  static const bool enableApplePay =
      bool.fromEnvironment('ENABLE_APPLE_PAY', defaultValue: false);
  static const bool enableGooglePay =
      bool.fromEnvironment('ENABLE_GOOGLE_PAY', defaultValue: false);
  static const bool enableAppleSignIn =
      bool.fromEnvironment('ENABLE_APPLE_SIGN_IN', defaultValue: false);

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;

  static const String cliqAlias = 'JOMLAJO';
  static const String cliqBankName = 'بنك الاتحاد — جُملة للتجارة الإلكترونية';
  static const String supportEmail = 'support@jomla.jo';
  static const double platformCommissionRate = 0.05;
  static const double codMaxOrderAmount = 500.000;

  static const List<String> jordanGovernorates = [
    'عمّان',
    'إربد',
    'الزرقاء',
    'العقبة',
    'السلط',
    'المفرق',
    'الكرك',
    'معان',
    'الطفيلة',
    'مادبا',
    'جرش',
    'عجلون',
  ];

  static const List<String> packagingUnitTypes = [
    'كرتونة 24 حبة',
    'كرتونة 12 حبة',
    'دزينة 12 حبة',
    'نصف دزينة 6 حبات',
    'طقم',
    'قطعة',
    'شوال / بالة',
  ];

  static const List<String> jordanBanks = [
    'البنك العربي (Arab Bank)',
    'بنك الاتحاد (Bank al Etihad)',
    'بنك الإسكان (Housing Bank)',
    'البنك الإسلامي الأردني (Jordan Islamic Bank)',
    'بنك القاهرة عمّان (Cairo Amman Bank)',
    'بنك الأردن (Bank of Jordan)',
    'بنك صفوة الإسلامي (Safwa Islamic Bank)',
    'كابيتال بنك (Capital Bank)',
    'البنك الأردني الكويتي (Jordan Kuwait Bank)',
    'البنك الأهلي الأردني (Jordan Ahli Bank)',
    'بنك الاستثمار العربي الأردني (AJIB)',
    'تحويل فوري كليك (CliQ)',
  ];

  /// Calculates consolidated shipping fee in JOD based on governorate & total packs.
  static double calculateShippingFee({
    required String deliveryMethod,
    required String governorate,
    required int totalPacks,
  }) {
    if (deliveryMethod == 'pickup') return 0.000;
    final baseFee = governorate == 'عمّان' ? 3.000 : 5.000;
    final extraPacks = totalPacks > 10 ? totalPacks - 10 : 0;
    final extraFee = extraPacks * 0.250;
    return ((baseFee + extraFee) * 1000).round() / 1000.0;
  }
}
