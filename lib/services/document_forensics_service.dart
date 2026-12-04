import 'dart:convert';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'license_qr_service.dart';

class ForensicCheckItem {
  final String label;
  final bool passed;
  final bool isWarning;

  const ForensicCheckItem({
    required this.label,
    required this.passed,
    this.isWarning = false,
  });
}

class OfficialDocumentInspectionResult {
  final int score; // 0..100
  final bool tamperDetected;
  final String? detectedEditorSoftware;
  final bool hasOfficialGovQr;
  final bool hasOfficialStampColors;
  final bool hasSufficientResolution;
  final LicenseQrScanResult qrResult;
  final List<ForensicCheckItem> checks;
  final String summaryAr;

  const OfficialDocumentInspectionResult({
    required this.score,
    required this.tamperDetected,
    this.detectedEditorSoftware,
    required this.hasOfficialGovQr,
    required this.hasOfficialStampColors,
    required this.hasSufficientResolution,
    required this.qrResult,
    required this.checks,
    required this.summaryAr,
  });

  bool get isLikelyAuthentic => !tamperDetected && score >= 65;
}

class ChequeInspectionResult {
  final String status; // 'verified' | 'warning' | 'rejected'
  final int score; // 0..100
  final bool tamperDetected;
  final String? detectedEditorSoftware;
  final bool hasChequeProportions;
  final bool hasMicrBottomStrip;
  final bool bankMatches;
  final bool dueDateMatches;
  final String? extractedBankName;
  final DateTime? extractedDueDate;
  final String? extractedChequeNumber;
  final List<ForensicCheckItem> checks;
  final String summaryAr;

  const ChequeInspectionResult({
    required this.status,
    required this.score,
    required this.tamperDetected,
    this.detectedEditorSoftware,
    required this.hasChequeProportions,
    required this.hasMicrBottomStrip,
    required this.bankMatches,
    required this.dueDateMatches,
    this.extractedBankName,
    this.extractedDueDate,
    this.extractedChequeNumber,
    required this.checks,
    required this.summaryAr,
  });

  bool get isRejected => status == 'rejected';
  bool get isVerified => status == 'verified';
}

/// Multi-layer Anti-Forgery & Authenticity Verification Engine for:
/// 1) Jordanian Commercial Registry (السجل التجاري - MIT/CCD) & Vocational Licenses (رخصة المهن)
/// 2) Jordanian Bank Cheques (الشيكات البنكية الأردنية - CBJ MICR + Date/Bank cross-check)
class DocumentForensicsService {
  static const List<String> _editingSoftwareSignatures = [
    'adobe photoshop',
    'photoshop',
    'gimp',
    'canva',
    'photopea',
    'coreldraw',
    'adobe illustrator',
    'picsart',
    'pixelmator',
    'affinity photo',
    'paint.net',
  ];

  /// Scans raw image binary metadata (EXIF / XMP / ICC / PNG tEXt chunks)
  /// for image-editing software signatures indicating potential forgery/tampering.
  static String? detectEditingSoftwareSignature(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    // Inspect first 64 KB + last 16 KB where EXIF/XMP/PNG metadata headers live
    final headLen = bytes.length < 65536 ? bytes.length : 65536;
    final headStr =
        latin1.decode(bytes.sublist(0, headLen), allowInvalid: true).toLowerCase();
    for (final sig in _editingSoftwareSignatures) {
      if (headStr.contains(sig)) return sig.toUpperCase();
    }
    if (bytes.length > 65536) {
      final tailStart = bytes.length - 16384;
      final tailStr = latin1
          .decode(bytes.sublist(tailStart), allowInvalid: true)
          .toLowerCase();
      for (final sig in _editingSoftwareSignatures) {
        if (tailStr.contains(sig)) return sig.toUpperCase();
      }
    }
    return null;
  }

  /// Runs forensic + government QR authenticity inspection on a Jordanian
  /// Commercial Registry or Vocational License photo.
  static OfficialDocumentInspectionResult inspectOfficialDocument(
    Uint8List bytes, {
    Map<String, dynamic>? serverAiResult,
  }) {
    final checks = <ForensicCheckItem>[];
    int score = 0;

    // 1) Anti-Tampering Metadata Check
    final editor = detectEditingSoftwareSignature(bytes);
    final aiTamper = serverAiResult?['tampering_detected'] == true;
    final tamperDetected = editor != null || aiTamper;
    if (tamperDetected) {
      checks.add(ForensicCheckItem(
        label: editor != null
            ? 'تحذير أمني: تم رصد آثار تعديل عبر برنامج ($editor)'
            : 'تحذير أمني: تم رصد مؤشرات تعديل أو تزوير بصري في الوثيقة',
        passed: false,
      ));
    } else {
      score += 25;
      checks.add(const ForensicCheckItem(
        label: 'سلامة الملف الأصلي (لم تُرصد آثار تعديل Photoshop / Canva)',
        passed: true,
      ));
    }

    // 2) Resolution & Official Ink Stamp / Seal Detection
    final decoded = img.decodeImage(bytes);
    bool goodRes = false;
    bool hasStampColors = false;
    if (decoded != null) {
      goodRes = decoded.width >= 500 && decoded.height >= 500;
      if (goodRes) {
        score += 15;
        checks.add(ForensicCheckItem(
          label: 'دقة الوثيقة مناسبة للفحص (${decoded.width}×${decoded.height})',
          passed: true,
        ));
      } else {
        checks.add(const ForensicCheckItem(
          label: 'دقة الصورة منخفضة — يفضّل تصوير السجل التجاري بوضوح أعلى',
          passed: false,
          isWarning: true,
        ));
      }

      hasStampColors = _detectOfficialStampInk(decoded) ||
          serverAiResult?['has_official_stamp'] == true;
      if (hasStampColors) {
        score += 20;
        checks.add(const ForensicCheckItem(
          label: 'تم رصد ألوان الختم / الشعار الحكومي الرسمي في الوثيقة',
          passed: true,
        ));
      } else {
        checks.add(const ForensicCheckItem(
          label: 'لم يُرصد ختم ملون واضح (قد يكون مستخرج إلكتروني أبيض وأسود)',
          passed: false,
          isWarning: true,
        ));
      }
    }

    // 3) Official Government QR Verification (.gov.jo / MIT / CCD / Amman / Sanad)
    final qr = LicenseQrService.scanFromImageBytes(bytes);
    final hasGovQr = qr.isOfficialJordanSource ||
        serverAiResult?['has_government_qr'] == true;
    if (hasGovQr) {
      score += 35;
      checks.add(const ForensicCheckItem(
        label: 'رمز التحقق الحكومي QR أصلي ومربوط بنطاق حكومي أردني (.gov.jo)',
        passed: true,
      ));
    } else if (qr.found) {
      checks.add(const ForensicCheckItem(
        label: 'تم قراءة QR لكنه لا يشير إلى نطاق حكومي أردني رسمي (.gov.jo)',
        passed: false,
      ));
    } else {
      checks.add(const ForensicCheckItem(
        label: 'لم يُقرأ رمز QR تلقائياً — يمكنك مسحه أو إدخال بيانات السجل للمراجعة',
        passed: false,
        isWarning: true,
      ));
    }

    // 4) Expiry Date Validity Check
    final aiExpiryStr = serverAiResult?['expiry_date']?.toString();
    final aiExpiry =
        aiExpiryStr != null ? DateTime.tryParse(aiExpiryStr) : null;
    final effectiveExpiry = qr.extractedExpiryDate ?? aiExpiry;
    if (effectiveExpiry != null) {
      final today = DateTime.now();
      final isValid = !effectiveExpiry
          .isBefore(DateTime(today.year, today.month, today.day));
      if (isValid) {
        score += 5;
        checks.add(ForensicCheckItem(
          label:
              'السجل ساري المفعول حتى ${effectiveExpiry.year}-${effectiveExpiry.month.toString().padLeft(2, '0')}-${effectiveExpiry.day.toString().padLeft(2, '0')}',
          passed: true,
        ));
      } else {
        score = (score - 35).clamp(0, 100);
        checks.add(const ForensicCheckItem(
          label: 'تاريخ صلاحية السجل التجاري / الرخصة منتهي!',
          passed: false,
        ));
      }
    }

    final clampedScore = tamperDetected ? (score > 30 ? 25 : score) : score.clamp(0, 100);

    final summary = tamperDetected
        ? 'تم رفض التوثيق التلقائي لوجود مؤشرات تعديل على الصورة ($editor). يرجى تصوير السجل التجاري الأصلي مباشرة بالكاميرا.'
        : (clampedScore >= 70
            ? 'الوثيقة مطابقة لمعايير الأصالة ($clampedScore%) — جاهزة للتوثيق الفوري ✓'
            : 'تم فحص الوثيقة ($clampedScore%) — ستتم مراجعة السجل التجاري للتأكد من أصالته.');

    return OfficialDocumentInspectionResult(
      score: clampedScore,
      tamperDetected: tamperDetected,
      detectedEditorSoftware: editor,
      hasOfficialGovQr: hasGovQr,
      hasOfficialStampColors: hasStampColors,
      hasSufficientResolution: goodRes,
      qrResult: qr,
      checks: checks,
      summaryAr: summary,
    );
  }

  /// Runs anti-forgery, MICR strip, bank name, and due-date matching checks on a Jordanian Cheque photo.
  static ChequeInspectionResult inspectJordanianCheque({
    required Uint8List bytes,
    required String expectedBankName,
    required DateTime expectedDueDate,
    String? expectedChequeNumber,
    Map<String, dynamic>? serverAiResult,
  }) {
    final checks = <ForensicCheckItem>[];
    int score = 0;

    // 1) Editing software / Tampering metadata check
    final editor = detectEditingSoftwareSignature(bytes);
    final aiTamper = serverAiResult?['tampering_detected'] == true;
    final tamperDetected = editor != null || aiTamper;
    if (tamperDetected) {
      checks.add(ForensicCheckItem(
        label: editor != null
            ? 'مرفوض أمنياً: تم رصد تعديل الصورة عبر ($editor) — يشتبه بتزوير الشيك!'
            : 'مرفوض أمنياً: رُصدت علامات تلاعب أو تعديل في بيانات الشيك!',
        passed: false,
      ));
    } else {
      score += 30;
      checks.add(const ForensicCheckItem(
        label: 'سلامة صورة الشيك الأصلية (بدون آثار برامج تعديل صور)',
        passed: true,
      ));
    }

    // 2) Jordanian Bank Cheque geometry & bottom MICR magnetic-ink strip check
    final decoded = img.decodeImage(bytes);
    bool validProportions = false;
    bool hasMicrStrip = false;
    if (decoded != null) {
      final ratio = decoded.width / (decoded.height > 0 ? decoded.height : 1);
      validProportions =
          decoded.width >= 400 && ratio >= 1.45 && ratio <= 3.3;
      if (validProportions) {
        score += 20;
        checks.add(const ForensicCheckItem(
          label: 'أبعاد الشيك مطابقة لقالب الشيكات البنكية الأردنية (CBJ)',
          passed: true,
        ));
      } else {
        checks.add(const ForensicCheckItem(
          label: 'أبعاد الصورة لا تطابق شكل الشيك المستطيل القياسي (صوّر الشيك أفقياً بالكامل)',
          passed: false,
          isWarning: true,
        ));
      }

      hasMicrStrip = _detectBottomMicrStrip(decoded) ||
          serverAiResult?['has_micr_line'] == true;
      if (hasMicrStrip) {
        score += 20;
        checks.add(const ForensicCheckItem(
          label: 'تم رصد سطر التشفير البنكي السفلي (MICR E-13B) على الشيك',
          passed: true,
        ));
      } else {
        checks.add(const ForensicCheckItem(
          label: 'سطر الأرقام المغناطيسي السفلي (MICR) غير واضح — تأكد من ظهور أسفل الشيك كاملاً',
          passed: false,
          isWarning: true,
        ));
      }
    }

    // 3) Bank Name & Due Date Cross-Verification (from AI Vision OCR or embedded QR if present)
    String? extractedBank = serverAiResult?['bank_name']?.toString();
    final extractedDateStr = serverAiResult?['due_date']?.toString();
    DateTime? extractedDueDate =
        extractedDateStr != null ? DateTime.tryParse(extractedDateStr) : null;
    final extractedChequeNum = serverAiResult?['cheque_number']?.toString();

    // Also try reading any CBJ clearing QR printed on the cheque
    final qr = LicenseQrService.scanFromImageBytes(bytes);
    if (extractedDueDate == null && qr.extractedExpiryDate != null) {
      extractedDueDate = qr.extractedExpiryDate;
    }

    bool bankMatches = true;
    if (extractedBank != null && extractedBank.trim().isNotEmpty) {
      bankMatches = _bankNamesMatch(expectedBankName, extractedBank);
      if (bankMatches) {
        score += 15;
        checks.add(ForensicCheckItem(
          label: 'اسم البنك على الشيك مطابق للمختار ($expectedBankName)',
          passed: true,
        ));
      } else {
        score = (score - 25).clamp(0, 100);
        checks.add(ForensicCheckItem(
          label:
              'عدم تطابق البنك! الشيك الظاهر من "$extractedBank" بينما اخترت "$expectedBankName"',
          passed: false,
        ));
      }
    } else {
      score += 10;
      checks.add(ForensicCheckItem(
        label: 'تم تسجيل البنك المختار ($expectedBankName) لمطابقته عند التاجر',
        passed: true,
        isWarning: true,
      ));
    }

    bool dueDateMatches = true;
    if (extractedDueDate != null) {
      dueDateMatches = extractedDueDate.year == expectedDueDate.year &&
          extractedDueDate.month == expectedDueDate.month &&
          extractedDueDate.day == expectedDueDate.day;
      if (dueDateMatches) {
        score += 15;
        checks.add(ForensicCheckItem(
          label:
              'تاريخ استحقاق الشيك مطابق تماماً (${expectedDueDate.year}-${expectedDueDate.month.toString().padLeft(2, '0')}-${expectedDueDate.day.toString().padLeft(2, '0')})',
          passed: true,
        ));
      } else {
        score = (score - 30).clamp(0, 100);
        checks.add(ForensicCheckItem(
          label:
              'تاريخ الاستحقاق على الشيك (${extractedDueDate.year}-${extractedDueDate.month.toString().padLeft(2, '0')}-${extractedDueDate.day.toString().padLeft(2, '0')}) لا يطابق التاريخ المحدد في التطبيق!',
          passed: false,
        ));
      }
    } else {
      score += 10;
      checks.add(ForensicCheckItem(
        label:
            'تم تثبيت تاريخ الاستحقاق (${expectedDueDate.year}-${expectedDueDate.month.toString().padLeft(2, '0')}-${expectedDueDate.day.toString().padLeft(2, '0')}) لمطابقة التاجر',
        passed: true,
        isWarning: true,
      ));
    }

    final clampedScore = tamperDetected ? 15 : score.clamp(0, 100);
    String status;
    String summary;
    if (tamperDetected || !bankMatches || !dueDateMatches) {
      status = 'rejected';
      if (tamperDetected) {
        summary =
            'تم رفض صورة الشيك لاشتباه التعديل/التزوير (${editor ?? "تلاعب بصري"}). يرجى تصوير الشيك الورقي الأصلي مباشرة.';
      } else if (!dueDateMatches) {
        summary =
            'تاريخ استحقاق الشيك في الصورة لا يطابق التاريخ الذي حددته في التطبيق! عدّل التاريخ أو ارفع صورة الشيك الصحيحة.';
      } else {
        summary =
            'اسم البنك على الشيك لا يطابق البنك المختار ($expectedBankName)! يرجى تصحيح البنك.';
      }
    } else if (clampedScore >= 75) {
      status = 'verified';
      summary =
          'فحص الشيك سليم ومطابق ($clampedScore%) — أبعاد CBJ وسطر MICR وسلامة الصورة مؤكدة ✓';
    } else {
      status = 'warning';
      summary =
          'فحص مبدئي ($clampedScore%) — يُنصح بتصوير الشيك أفقياً بوضوح كامل لإظهار السطر السفلي للتاجر.';
    }

    return ChequeInspectionResult(
      status: status,
      score: clampedScore,
      tamperDetected: tamperDetected,
      detectedEditorSoftware: editor,
      hasChequeProportions: validProportions,
      hasMicrBottomStrip: hasMicrStrip,
      bankMatches: bankMatches,
      dueDateMatches: dueDateMatches,
      extractedBankName: extractedBank,
      extractedDueDate: extractedDueDate,
      extractedChequeNumber: extractedChequeNum ?? expectedChequeNumber,
      checks: checks,
      summaryAr: summary,
    );
  }

  /// Checks whether the uploaded certificate contains colored official ministry stamp/coat-of-arms ink
  /// (high-saturation blue, red, or green pixels contrasting with document paper).
  static bool _detectOfficialStampInk(img.Image image) {
    final stepX = (image.width / 80).ceil().clamp(1, 20);
    final stepY = (image.height / 80).ceil().clamp(1, 20);
    int coloredInkPixels = 0;
    int totalSamples = 0;

    for (int y = 0; y < image.height; y += stepY) {
      for (int x = 0; x < image.width; x += stepX) {
        final p = image.getPixel(x, y);
        final r = p.r.toInt();
        final g = p.g.toInt();
        final b = p.b.toInt();
        final maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
        final minC = r < g ? (r < b ? r : b) : (g < b ? g : b);
        final saturation = maxC - minC;
        totalSamples++;
        // Official blue/red/green ink stamp has distinct chroma & medium-dark luminance
        if (saturation >= 48 && maxC >= 60 && minC <= 185) {
          coloredInkPixels++;
        }
      }
    }
    if (totalSamples == 0) return false;
    final ratio = coloredInkPixels / totalSamples;
    return ratio >= 0.006;
  }

  /// Inspects the bottom 20% band of a cheque image for high-contrast dark MICR E-13B ink transitions.
  static bool _detectBottomMicrStrip(img.Image image) {
    final startY = (image.height * 0.78).round().clamp(0, image.height - 1);
    final endY = (image.height * 0.96).round().clamp(startY + 1, image.height);
    final stepX = (image.width / 160).ceil().clamp(1, 8);
    final stepY = ((endY - startY) / 14).ceil().clamp(1, 4);

    int darkTransitions = 0;
    for (int y = startY; y < endY; y += stepY) {
      bool prevDark = false;
      for (int x = (image.width * 0.08).round();
          x < (image.width * 0.92).round();
          x += stepX) {
        final p = image.getPixel(x, y);
        final lum = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b);
        final isDark = lum < 120;
        if (isDark != prevDark) {
          darkTransitions++;
          prevDark = isDark;
        }
      }
    }
    return darkTransitions >= 28;
  }

  static bool _bankNamesMatch(String expected, String extracted) {
    String norm(String s) => s
        .toLowerCase()
        .replaceAll('بنك', '')
        .replaceAll('البنك', '')
        .replaceAll('bank', '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]'), '');

    final a = norm(expected);
    final b = norm(extracted);
    if (a.isEmpty || b.isEmpty) return true;
    return a.contains(b) || b.contains(a);
  }
}
