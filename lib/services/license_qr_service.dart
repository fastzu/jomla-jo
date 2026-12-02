import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

class LicenseQrScanResult {
  final bool found;
  final String? rawQr;
  final bool isOfficialJordanSource;
  final DateTime? extractedExpiryDate;
  final String? extractedLicenseNumber;

  const LicenseQrScanResult({
    required this.found,
    this.rawQr,
    this.isOfficialJordanSource = false,
    this.extractedExpiryDate,
    this.extractedLicenseNumber,
  });
}

/// Cross-platform pure-Dart QR decoder for Jordanian Vocational Licenses (رخص المهن).
/// Scans both the full image and the 4 document corners where official QR codes are printed.
class LicenseQrService {
  static const List<String> _officialDomains = [
    'ammancity.gov.jo',
    'gam.gov.jo',
    'mola.gov.jo',
    'mit.gov.jo',
    'ccd.gov.jo',
    'sanad.gov.jo',
    'istd.gov.jo',
    'gov.jo',
    'ammanchamber.org.jo',
    'jci.org.jo',
    'chamber.org.jo',
  ];

  /// Attempts to decode a QR code directly from an uploaded/captured license photo.
  static LicenseQrScanResult scanFromImageBytes(Uint8List bytes) {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        return const LicenseQrScanResult(found: false);
      }

      // Normalize huge camera photos to max 1400px for fast, accurate decoding
      final working = (decoded.width > 1400 || decoded.height > 1400)
          ? img.copyResize(
              decoded,
              width: decoded.width >= decoded.height ? 1400 : null,
              height: decoded.height > decoded.width ? 1400 : null,
            )
          : decoded;

      // 1) Try full image first
      String? text = _decodeRegion(working);

      // 2) Try the 4 corners (where Jordanian municipal licenses print their QR)
      if (text == null) {
        final halfW = (working.width * 0.55).round();
        final halfH = (working.height * 0.55).round();
        final crops = <img.Image>[
          img.copyCrop(working, x: 0, y: 0, width: halfW, height: halfH),
          img.copyCrop(working,
              x: working.width - halfW, y: 0, width: halfW, height: halfH),
          img.copyCrop(working,
              x: 0, y: working.height - halfH, width: halfW, height: halfH),
          img.copyCrop(working,
              x: working.width - halfW,
              y: working.height - halfH,
              width: halfW,
              height: halfH),
        ];

        for (final crop in crops) {
          text = _decodeRegion(crop);
          if (text != null) break;
        }
      }

      if (text == null || text.trim().isEmpty) {
        return const LicenseQrScanResult(found: false);
      }

      return analyzeQrPayload(text.trim());
    } catch (_) {
      return const LicenseQrScanResult(found: false);
    }
  }

  /// Parses & validates a decoded QR string (URL or structured Jordanian license text).
  static LicenseQrScanResult analyzeQrPayload(String rawQr) {
    final trimmed = rawQr.trim();
    if (trimmed.isEmpty) {
      return const LicenseQrScanResult(found: false);
    }

    final lower = trimmed.toLowerCase();
    final isDomainMatch = _officialDomains.any((d) => lower.contains(d));
    final hasOfficialNumericCode =
        trimmed.length >= 8 && RegExp(r'[0-9]{4,}').hasMatch(trimmed);

    return LicenseQrScanResult(
      found: true,
      rawQr: trimmed,
      isOfficialJordanSource: isDomainMatch || hasOfficialNumericCode,
      extractedExpiryDate: extractExpiryDate(trimmed),
      extractedLicenseNumber: extractLicenseNumber(trimmed),
    );
  }

  static String? _decodeRegion(img.Image image) {
    try {
      final abgrBytes = image.convert(numChannels: 4);
      final pixels = Int32List(abgrBytes.width * abgrBytes.height);
      int idx = 0;
      for (int y = 0; y < abgrBytes.height; y++) {
        for (int x = 0; x < abgrBytes.width; x++) {
          final p = abgrBytes.getPixel(x, y);
          final r = p.r.toInt() & 0xFF;
          final g = p.g.toInt() & 0xFF;
          final b = p.b.toInt() & 0xFF;
          final a = p.a.toInt() & 0xFF;
          pixels[idx++] = (a << 24) | (r << 16) | (g << 8) | b;
        }
      }

      final source =
          RGBLuminanceSource(abgrBytes.width, abgrBytes.height, pixels);
      final bitmap = BinaryBitmap(HybridBinarizer(source));
      final reader = QRCodeReader();
      final result = reader.decode(bitmap);
      return result.text;
    } catch (_) {
      return null;
    }
  }

  /// Extracts expiry dates from formats like 2026-12-31, 31/12/2026, 31-12-2026.
  static DateTime? extractExpiryDate(String text) {
    // ISO YYYY-MM-DD or YYYY/MM/DD
    final isoMatch =
        RegExp(r'(20[2-9][0-9])[-/](0?[1-9]|1[0-2])[-/](0?[1-9]|[12][0-9]|3[01])')
            .firstMatch(text);
    if (isoMatch != null) {
      final y = int.parse(isoMatch.group(1)!);
      final m = int.parse(isoMatch.group(2)!);
      final d = int.parse(isoMatch.group(3)!);
      return DateTime(y, m, d);
    }

    // DD/MM/YYYY or DD-MM-YYYY
    final dmyMatch =
        RegExp(r'(0?[1-9]|[12][0-9]|3[01])[-/](0?[1-9]|1[0-2])[-/](20[2-9][0-9])')
            .firstMatch(text);
    if (dmyMatch != null) {
      final d = int.parse(dmyMatch.group(1)!);
      final m = int.parse(dmyMatch.group(2)!);
      final y = int.parse(dmyMatch.group(3)!);
      return DateTime(y, m, d);
    }

    return null;
  }

  /// Extracts license number from query params (`id=`, `lic=`, `license=`, `no=`) or digits.
  static String? extractLicenseNumber(String text) {
    final paramMatch = RegExp(
      r'(?:license|lic|no|number|id|ref)[=:]\s*([A-Za-z0-9\-]{4,24})',
      caseSensitive: false,
    ).firstMatch(text);
    if (paramMatch != null) return paramMatch.group(1);

    final numMatch = RegExp(r'\b([0-9]{5,15})\b').firstMatch(text);
    return numMatch?.group(1);
  }
}
