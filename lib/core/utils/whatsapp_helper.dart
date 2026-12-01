import 'package:url_launcher/url_launcher.dart';
import 'jod_formatter.dart';

class WhatsAppHelper {
  /// Formats Jordanian mobile numbers to international WhatsApp format:
  /// 07XXXXXXXX / +9627XXXXXXXX / 009627XXXXXXXX / 7XXXXXXXX -> 9627XXXXXXXX
  static String normalizeJordanPhone(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00962')) {
      return digits.substring(2);
    }
    if (digits.startsWith('962')) {
      return digits;
    }
    if (digits.startsWith('07') && digits.length >= 10) {
      return '962${digits.substring(1)}';
    }
    if (digits.startsWith('7') && digits.length == 9) {
      return '962$digits';
    }
    return digits;
  }

  static Uri buildUri({required String phone, required String message}) {
    final formattedPhone = normalizeJordanPhone(phone);
    final encoded = Uri.encodeComponent(message);
    return Uri.parse('https://wa.me/$formattedPhone?text=$encoded');
  }

  static Future<bool> openWhatsApp({
    required String phone,
    required String message,
  }) async {
    final uri = buildUri(phone: phone, message: message);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Admin -> Approved Shop / Wholesaler notification
  static Future<bool> sendAccountVerifiedNotification({
    required String phone,
    required String fullName,
    required String businessName,
    required String role,
  }) {
    final roleLabel = role == 'wholesaler' ? 'تاجر جملة معتمد' : 'صاحب محل معتمد';
    final msg = '''مرحباً $fullName 👋
تم اعتماد وتوثيق حساب "$businessName" بنجاح على منصة جُملة (Jomla.jo) بصفة ($roleLabel) ✅

يمكنك الآن الدخول للتطبيق والاطلاع على أسعار الجملة المباشرة وإدارة طلباتك بكل سهولة.
أهلاً بك في جُملة — سوق الجملة الأردني! 📦🇯🇴''';
    return openWhatsApp(phone: phone, message: msg);
  }

  /// Wholesaler -> Operations / Pickup notification
  static Future<bool> sendSubOrderStatusNotification({
    required String phone,
    required String subOrderId,
    required String wholesalerName,
    required String statusLabel,
    required String deliveryMethod,
    required String city,
  }) {
    final deliveryText =
        deliveryMethod == 'pickup' ? 'استلام مباشر من المستودع' : 'توصيل مجمّع إلى $city';
    final msg = '''إشعار تشغيل — منصة جُملة (Jomla.jo) 📦
التاجر: $wholesalerName
رقم الطلب الفرعي: #${subOrderId.substring(0, subOrderId.length > 8 ? 8 : subOrderId.length).toUpperCase()}
الحالة الحالية: $statusLabel
طريقة التسليم: $deliveryText

يرجى التنسيق للاستلام / الشحن في أقرب وقت.''';
    return openWhatsApp(phone: phone, message: msg);
  }

  /// Retailer -> Order Copy via WhatsApp
  static Future<bool> sendRetailerOrderCopy({
    required String phone,
    required String orderNumber,
    required String businessName,
    required double totalAmount,
    required String paymentMethodLabel,
    required String deliveryLabel,
    required int merchantCount,
  }) {
    final msg = '''نسخة طلب من منصة جُملة (Jomla.jo) 🧾
رقم الطلب: $orderNumber
المحل: $businessName
عدد مستودعات التجهيز: $merchantCount
طريقة الاستلام: $deliveryLabel
طريقة الدفع: $paymentMethodLabel
الإجمالي الكلي: ${JodFormatter.format(totalAmount)}

شكراً لتعاملكم مع جُملة (Jomla.jo) 🇯🇴''';
    return openWhatsApp(phone: phone, message: msg);
  }
}
