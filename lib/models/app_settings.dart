import '../core/utils/jod_formatter.dart';

class AppSettingsModel {
  final bool maintenanceMode;
  final bool announcementEnabled;
  final String announcementBanner;
  final double defaultCommissionRate;
  final double codMaxAmount;
  final double shippingAmman;
  final double shippingGovernorates;
  final bool allowNewRegistrations;
  final bool adsBannerEnabled;

  const AppSettingsModel({
    this.maintenanceMode = false,
    this.announcementEnabled = false,
    this.announcementBanner = '',
    this.defaultCommissionRate = 0.05,
    this.codMaxAmount = 500.000,
    this.shippingAmman = 3.000,
    this.shippingGovernorates = 5.000,
    this.allowNewRegistrations = true,
    this.adsBannerEnabled = true,
  });

  factory AppSettingsModel.fromJson(Map<String, dynamic> json) {
    return AppSettingsModel(
      maintenanceMode: (json['maintenance_mode'] ?? false) as bool,
      announcementEnabled: (json['announcement_enabled'] ?? false) as bool,
      announcementBanner: (json['announcement_banner'] ?? '') as String,
      defaultCommissionRate:
          ((json['default_commission_rate'] ?? 0.05) as num).toDouble(),
      codMaxAmount:
          JodFormatter.round3(((json['cod_max_amount'] ?? 500) as num).toDouble()),
      shippingAmman:
          JodFormatter.round3(((json['shipping_amman'] ?? 3) as num).toDouble()),
      shippingGovernorates: JodFormatter.round3(
          ((json['shipping_governorates'] ?? 5) as num).toDouble()),
      allowNewRegistrations: (json['allow_new_registrations'] ?? true) as bool,
      adsBannerEnabled: (json['ads_banner_enabled'] ?? true) as bool,
    );
  }

  AppSettingsModel copyWith({
    bool? maintenanceMode,
    bool? announcementEnabled,
    String? announcementBanner,
    double? defaultCommissionRate,
    double? codMaxAmount,
    double? shippingAmman,
    double? shippingGovernorates,
    bool? allowNewRegistrations,
    bool? adsBannerEnabled,
  }) {
    return AppSettingsModel(
      maintenanceMode: maintenanceMode ?? this.maintenanceMode,
      announcementEnabled: announcementEnabled ?? this.announcementEnabled,
      announcementBanner: announcementBanner ?? this.announcementBanner,
      defaultCommissionRate:
          defaultCommissionRate ?? this.defaultCommissionRate,
      codMaxAmount: codMaxAmount ?? this.codMaxAmount,
      shippingAmman: shippingAmman ?? this.shippingAmman,
      shippingGovernorates: shippingGovernorates ?? this.shippingGovernorates,
      allowNewRegistrations:
          allowNewRegistrations ?? this.allowNewRegistrations,
      adsBannerEnabled: adsBannerEnabled ?? this.adsBannerEnabled,
    );
  }
}
