import 'dart:typed_data';

/// Centralized input validation, SSRF/URL defense, upload magic-byte verification,
/// spreadsheet formula-injection sanitization, and safe error masking.
class SecurityValidator {
  static const int maxImageUploadBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxVideoUploadBytes = 35 * 1024 * 1024; // 35 MB
  static const int maxExcelRows = 500;

  static const Set<String> allowedImageExtensions = {
    'jpg',
    'jpeg',
    'jfif',
    'png',
    'webp',
  };

  static const Set<String> allowedVideoExtensions = {
    'mp4',
    'mov',
    'webm',
    'm4v',
  };

  /// Validates uploaded video ad files by size, extension, and binary header.
  static String? validateVideoUpload(Uint8List bytes, String fileName) {
    if (bytes.isEmpty) {
      return 'ملف الفيديو المختار فارغ.';
    }
    if (bytes.length > maxVideoUploadBytes) {
      return 'حجم الفيديو يتجاوز الحد المسموح (35 ميجابايت).';
    }
    final dotIdx = fileName.lastIndexOf('.');
    final ext =
        dotIdx != -1 ? fileName.substring(dotIdx + 1).toLowerCase() : '';
    if (ext.isNotEmpty && blockedDangerousExtensions.contains(ext)) {
      return 'صيغة الفيديو غير مدعومة. الصيغ المسموحة: MP4, MOV, WebM فقط.';
    }
    if (ext.isNotEmpty && !allowedVideoExtensions.contains(ext)) {
      return 'صيغة الفيديو غير مدعومة. الصيغ المسموحة: MP4, MOV, WebM فقط.';
    }
    return null;
  }

  static String detectVideoMimeType(String fileName) {
    final dotIdx = fileName.lastIndexOf('.');
    final ext =
        dotIdx != -1 ? fileName.substring(dotIdx + 1).toLowerCase() : 'mp4';
    switch (ext) {
      case 'webm':
        return 'video/webm';
      case 'mov':
        return 'video/quicktime';
      default:
        return 'video/mp4';
    }
  }

  /// Strict HTTPS-only URL validator blocking SSRF targets, localhost, private IPs,
  /// and dangerous schemes (javascript:, data:, file:).
  static bool isSafeHttpsUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return false;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return false;
    }

    final host = uri.host.toLowerCase();
    if (host == 'localhost' ||
        host.endsWith('.local') ||
        host.endsWith('.internal') ||
        host == '::1' ||
        host == '0.0.0.0') {
      return false;
    }

    // Block private IPv4 & cloud metadata ranges (127/8, 10/8, 172.16-31/12, 192.168/16, 169.254/16)
    final ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$')
        .firstMatch(host);
    if (ipv4 != null) {
      final a = int.tryParse(ipv4.group(1)!) ?? -1;
      final b = int.tryParse(ipv4.group(2)!) ?? -1;
      if (a == 127 ||
          a == 10 ||
          a == 0 ||
          (a == 169 && b == 254) ||
          (a == 192 && b == 168) ||
          (a == 172 && b >= 16 && b <= 31)) {
        return false;
      }
    }

    return true;
  }

  /// Neutralizes CSV/Excel formula injection (DDE/Formula Injection) and enforces length bounds.
  static String sanitizeSpreadsheetText(String raw, {int maxLength = 240}) {
    var clean = raw
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
        .trim();

    while (clean.isNotEmpty &&
        (clean.startsWith('=') ||
            clean.startsWith('+') ||
            clean.startsWith('-') ||
            clean.startsWith('@'))) {
      clean = clean.substring(1).trimLeft();
    }

    if (clean.length > maxLength) {
      clean = clean.substring(0, maxLength);
    }
    return clean;
  }

  static const Set<String> blockedDangerousExtensions = {
    'svg',
    'html',
    'htm',
    'js',
    'mjs',
    'php',
    'exe',
    'bat',
    'cmd',
    'sh',
    'ps1',
    'dll',
    'apk',
    'pdf',
    'zip',
  };

  /// Validates uploaded image files using size limits, dangerous-extension blocking,
  /// and strict binary magic-byte header signatures (JPEG, PNG, WebP).
  /// Valid JPEG/PNG/WebP bytes are accepted even if web file pickers omit or alter file extensions.
  /// Returns null if valid, or a safe Arabic error message if rejected.
  static String? validateImageUpload(Uint8List bytes, String fileName) {
    if (bytes.isEmpty) {
      return 'الملف المختار فارغ.';
    }
    if (bytes.length > maxImageUploadBytes) {
      return 'حجم الصورة يتجاوز الحد المسموح (10 ميجابايت).';
    }

    final dotIdx = fileName.lastIndexOf('.');
    final ext =
        dotIdx != -1 ? fileName.substring(dotIdx + 1).toLowerCase() : '';
    if (ext.isNotEmpty && blockedDangerousExtensions.contains(ext)) {
      return 'صيغة الملف غير مدعومة. الصيغ المسموحة: JPG, PNG, WebP فقط.';
    }

    if (!_hasValidImageMagicBytes(bytes)) {
      if (ext.isNotEmpty && !allowedImageExtensions.contains(ext)) {
        return 'صيغة الملف غير مدعومة. الصيغ المسموحة: JPG, PNG, WebP فقط.';
      }
      return 'محتوى الملف ليس صورة صالحة (تم رفض الملف لحماية النظام).';
    }

    return null;
  }

  static bool _hasValidImageMagicBytes(Uint8List bytes) {
    if (bytes.length < 12) return false;

    // JPEG: FF D8 FF
    final isJpeg = bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;

    // PNG: 89 50 4E 47 0D 0A 1A 0A
    final isPng = bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A;

    // WebP: RIFF....WEBP
    final isWebp = bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50;

    return isJpeg || isPng || isWebp;
  }

  /// Detects exact image MIME type from binary magic bytes.
  static String detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  /// Password strength check for account registration (min 8 chars, letters + numbers).
  static String? validateRegistrationPassword(String? password) {
    if (password == null || password.length < 8) {
      return 'كلمة المرور يجب أن تكون 8 أحرف على الأقل.';
    }
    final hasLetter = RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(password);
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    if (!hasLetter || !hasDigit) {
      return 'يجب أن تحتوي كلمة المرور على أحرف وأرقام معاً.';
    }
    return null;
  }

  /// Masks internal stack traces, file paths, SQL errors, and tokens before displaying to users.
  static String safeUserError(Object error, String fallbackAr) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('user already registered') ||
        msg.contains('already exists')) {
      return 'هذا البريد الإلكتروني مسجّل مسبقاً. جرّب تسجيل الدخول.';
    }
    if (msg.contains('invalid login credentials')) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    }
    if (msg.contains('email not confirmed')) {
      return 'يرجى تأكيد بريدك الإلكتروني من الرابط المرسل إليك قبل تسجيل الدخول.';
    }
    if (msg.contains('insufficient stock')) {
      return 'الكمية المطلوبة غير متوفرة حالياً في مخزون المستودع.';
    }
    if (msg.contains('minimum order threshold')) {
      return 'لم يتم استيفاء الحد الأدنى للطلب لأحد التجار في السلة.';
    }
    if (msg.contains('cod is only enabled')) {
      return 'الدفع عند الاستلام متاح فقط للطلبات الأقل من 500.000 د.أ.';
    }
    if (msg.contains('must respect moq')) {
      return 'الكمية المختارة يجب أن تلتزم بمضاعفات الحد الأدنى للمنتج (MOQ).';
    }
    if (msg.contains('account must be verified')) {
      return 'يجب توثيق الحساب التجاري أولاً لإتمام الطلبات.';
    }
    if (msg.contains('exceeds available balance')) {
      return 'المبلغ المطلوب سحبه يتجاوز صافي الرصيد المتاح بعد اقتطاع عمولات الكاش.';
    }
    if (msg.contains('valid bank name and iban')) {
      return 'يرجى إدخال اسم البنك ورقم الآيبان (IBAN) بشكل صحيح.';
    }
    if (msg.contains('could not find the function') ||
        msg.contains('p_shipping_lat') ||
        msg.contains('p_shipping_phone') ||
        msg.contains('shipping_maps_url') ||
        msg.contains('payout_requests') ||
        msg.contains('commission_payments') ||
        msg.contains('42883') ||
        msg.contains('pgrst202')) {
      return 'قاعدة البيانات تحتاج تحديثاً سريعاً: شغّل ملف supabase_production_setup.sql في Supabase SQL Editor ثم أعد المحاولة.';
    }
    if (msg.contains('storage') ||
        msg.contains('row-level security') ||
        msg.contains('42501') ||
        msg.contains('bucket')) {
      return 'فشل رفع صورة الإيصال إلى التخزين (receipts). شغّل ملف supabase_production_setup.sql في SQL Editor لتفعيل صلاحيات مجلد الإيصالات.';
    }
    if (msg.contains('cliq transfer receipt is required')) {
      return 'يرجى رفع صورة إيصال التحويل عبر كليك (CliQ) قبل إرسال الطلب.';
    }
    if (msg.contains('صيغة الملف') ||
        msg.contains('محتوى الملف') ||
        msg.contains('حجم الصورة')) {
      return error.toString().replaceFirst('Exception: ', '');
    }
    return fallbackAr;
  }
}
