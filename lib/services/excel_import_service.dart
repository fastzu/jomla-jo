import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import '../core/utils/jod_formatter.dart';
import '../core/utils/security_validator.dart';
import '../models/category.dart';
import '../models/product.dart';

class ExcelImportResult {
  final List<ProductModel> validProducts;
  final List<String> errors;

  const ExcelImportResult({
    required this.validProducts,
    required this.errors,
  });
}

/// Cross-platform Excel (.xlsx) & CSV bulk product importer and template generator.
class ExcelImportService {
  static const List<String> templateHeaders = [
    'title',
    'description',
    'category_slug',
    'unit_type',
    'units_per_pack',
    'price_per_unit',
    'moq',
    'stock_quantity',
    'is_new_arrival',
    'image_url',
  ];

  /// Builds a ready-to-fill .xlsx Excel template with realistic Jordanian wholesale sample rows.
  static Uint8List buildTemplateXlsx() {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Products';
    final sheet = excel[sheetName];

    sheet.appendRow(templateHeaders.map((h) => TextCellValue(h)).toList());
    sheet.appendRow([
      TextCellValue('طقم أكواب شاي زجاج تركي (6 قطع)'),
      TextCellValue('زجاج شفاف عالي الجودة جاهز للعرض في المحلات'),
      TextCellValue('kitchen'),
      TextCellValue('كرتونة 24 حبة'),
      IntCellValue(24),
      DoubleCellValue(18.500),
      IntCellValue(2),
      IntCellValue(120),
      TextCellValue('true'),
      TextCellValue(
          'https://images.unsplash.com/photo-1584568694244-14fbdf83bd30?w=800'),
    ]);
    sheet.appendRow([
      TextCellValue('مناشف قطن تركي فندقي مقاس كبير'),
      TextCellValue('ألوان مشكلة وامتصاص ممتاز'),
      TextCellValue('linens'),
      TextCellValue('دزينة 12 حبة'),
      IntCellValue(12),
      DoubleCellValue(26.400),
      IntCellValue(1),
      IntCellValue(80),
      TextCellValue('true'),
      TextCellValue(''),
    ]);

    final encoded = excel.encode();
    return Uint8List.fromList(encoded ?? []);
  }

  /// Parses either an Excel (.xlsx) or CSV (.csv) file into validated ProductModel items.
  static ExcelImportResult parseFile({
    required Uint8List bytes,
    required String fileName,
    required String wholesalerId,
    required List<CategoryModel> categories,
  }) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.csv')) {
      return _parseCsv(
        bytes: bytes,
        wholesalerId: wholesalerId,
        categories: categories,
      );
    }
    return _parseXlsx(
      bytes: bytes,
      wholesalerId: wholesalerId,
      categories: categories,
    );
  }

  static String _cellToString(CellValue? value) {
    if (value == null) return '';
    return switch (value) {
      TextCellValue() => value.value.text ?? value.value.toString(),
      IntCellValue() => value.value.toString(),
      DoubleCellValue() => value.value.toString(),
      BoolCellValue() => value.value.toString(),
      FormulaCellValue() => value.formula,
      DateCellValue() => value.asDateTimeLocal().toIso8601String(),
      DateTimeCellValue() => value.asDateTimeLocal().toIso8601String(),
      TimeCellValue() => value.toString(),
    };
  }

  static ExcelImportResult _parseXlsx({
    required Uint8List bytes,
    required String wholesalerId,
    required List<CategoryModel> categories,
  }) {
    final errors = <String>[];
    final products = <ProductModel>[];

    try {
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) {
        return const ExcelImportResult(
          validProducts: [],
          errors: ['ملف الإكسل فارغ ولا يحتوي على أي ورقة عمل.'],
        );
      }

      // Pick the first non-empty sheet
      Sheet? sheet;
      for (final candidate in excel.tables.values) {
        if (candidate.rows.isNotEmpty) {
          sheet = candidate;
          break;
        }
      }
      if (sheet == null || sheet.rows.length < 2) {
        return const ExcelImportResult(
          validProducts: [],
          errors: [
            'يجب أن يحتوي الملف على صف العناوين وصف واحد على الأقل من المنتجات.'
          ],
        );
      }

      // Find the header row (first non-empty row)
      int headerRowIdx = 0;
      while (headerRowIdx < sheet.rows.length &&
          sheet.rows[headerRowIdx]
              .every((c) => _cellToString(c?.value).trim().isEmpty)) {
        headerRowIdx++;
      }
      if (headerRowIdx >= sheet.rows.length - 1) {
        return const ExcelImportResult(
          validProducts: [],
          errors: [
            'يجب أن يحتوي الملف على صف العناوين وصف واحد على الأقل من المنتجات.'
          ],
        );
      }

      final headers = sheet.rows[headerRowIdx]
          .map((cell) => _normalizeHeader(_cellToString(cell?.value)))
          .toList();

      final maxRows =
          sheet.rows.length > headerRowIdx + SecurityValidator.maxExcelRows + 1
              ? headerRowIdx + SecurityValidator.maxExcelRows + 1
              : sheet.rows.length;
      if (sheet.rows.length >
          headerRowIdx + SecurityValidator.maxExcelRows + 1) {
        errors.add(
            'تم تحديد الحد الأقصى بـ ${SecurityValidator.maxExcelRows} منتج لكل ملف إكسل لحماية الأداء.');
      }

      for (int i = headerRowIdx + 1; i < maxRows; i++) {
        final row = sheet.rows[i];
        final values =
            row.map((cell) => _cleanCellValue(_cellToString(cell?.value))).toList();
        if (values.every((v) => v.isEmpty)) continue;

        final parsed = _parseRowMap(
          rowNumber: i + 1,
          headers: headers,
          values: values,
          wholesalerId: wholesalerId,
          categories: categories,
          errors: errors,
        );
        if (parsed != null) products.add(parsed);
      }
    } catch (e) {
      errors.add('تعذر قراءة ملف الإكسل (.xlsx): تأكد أنه بصيغة Excel صحيحة.');
    }

    return ExcelImportResult(validProducts: products, errors: errors);
  }

  static ExcelImportResult _parseCsv({
    required Uint8List bytes,
    required String wholesalerId,
    required List<CategoryModel> categories,
  }) {
    final errors = <String>[];
    final products = <ProductModel>[];

    final content = utf8.decode(bytes, allowMalformed: true);
    final lines = const LineSplitter()
        .convert(content)
        .where((l) => l.trim().isNotEmpty)
        .toList();

    if (lines.length < 2) {
      return const ExcelImportResult(
        validProducts: [],
        errors: ['ملف CSV يجب أن يحتوي على صف العناوين وصف منتج واحد على الأقل.'],
      );
    }

    final headers =
        _splitCsvLine(lines.first).map(_normalizeHeader).toList();

    for (int i = 1; i < lines.length; i++) {
      final values = _splitCsvLine(lines[i]).map(_cleanCellValue).toList();
      if (values.every((v) => v.isEmpty)) continue;
      final parsed = _parseRowMap(
        rowNumber: i + 1,
        headers: headers,
        values: values,
        wholesalerId: wholesalerId,
        categories: categories,
        errors: errors,
      );
      if (parsed != null) products.add(parsed);
    }

    return ExcelImportResult(validProducts: products, errors: errors);
  }

  static ProductModel? _parseRowMap({
    required int rowNumber,
    required List<String> headers,
    required List<String> values,
    required String wholesalerId,
    required List<CategoryModel> categories,
    required List<String> errors,
  }) {
    String field(List<String> aliases, {List<String> excludeTokens = const []}) {
      final normAliases = aliases.map(_normalizeHeader).toList();
      final normExclude = excludeTokens.map(_normalizeHeader).toList();

      // Pass 1: exact normalized match
      for (final alias in normAliases) {
        final idx = headers.indexOf(alias);
        if (idx != -1 && idx < values.length) {
          return values[idx].trim();
        }
      }

      // Pass 2: flexible substring match (handles e.g. "اسم المنتج (title)", "اقل كمية MOQ", "االقسم")
      for (int idx = 0; idx < headers.length && idx < values.length; idx++) {
        final h = headers[idx];
        if (h.isEmpty) continue;
        if (normExclude.any((ex) => h.contains(ex))) continue;
        for (final alias in normAliases) {
          if (alias.length >= 2 && h.contains(alias)) {
            return values[idx].trim();
          }
        }
      }
      return '';
    }

    final title = SecurityValidator.sanitizeSpreadsheetText(
      field(
        ['title', 'product_name', 'name', 'اسم المنتج', 'المنتج', 'الصنف'],
        excludeTokens: ['وصف', 'صوره', 'صورة', 'image', 'desc', 'سعر', 'price'],
      ),
      maxLength: 160,
    );
    if (title.isEmpty) {
      errors.add('الصف $rowNumber: اسم المنتج (title) مفقود.');
      return null;
    }

    final rawPrice = field(
      ['price_per_unit', 'price', 'jod', 'سعر الوحدة', 'سعر الوحده', 'السعر', 'سعر'],
    );
    final normalizedPriceStr = _arabicDigitsToWestern(rawPrice)
        .replaceAll(RegExp(r'[^0-9.,]'), '')
        .replaceAll(',', '.');
    final price = double.tryParse(normalizedPriceStr);
    if (price == null || price <= 0 || price > 100000) {
      errors.add('الصف $rowNumber ("$title"): سعر غير صالح "$rawPrice".');
      return null;
    }

    final description = SecurityValidator.sanitizeSpreadsheetText(
      field(['description', 'desc', 'وصف المنتج', 'الوصف', 'وصف', 'تفاصيل']),
      maxLength: 600,
    );
    final rawCategory = field(
      ['category_slug', 'category', 'القسم', 'قسم', 'التصنيف', 'تصنيف', 'الفئه', 'الفئة'],
    );
    final categoryId = _matchCategoryId(rawCategory, categories);

    var unitType = SecurityValidator.sanitizeSpreadsheetText(
      field(
        ['unit_type', 'unit', 'وحدة التعبئة', 'وحده التعبئه', 'التعبئه', 'الوحدة', 'الوحده'],
        excludeTokens: ['سعر', 'price', 'عدد', 'count', 'قطع'],
      ),
      maxLength: 60,
    );
    // Normalize legacy 'درزن' -> 'دزينة'
    unitType = unitType.replaceAll('درزن', 'دزينة');

    final rawUnitsPerPack = _arabicDigitsToWestern(
      field(['units_per_pack', 'pack', 'عدد القطع بالوحدة', 'عدد القطع بالوحده', 'عدد القطع', 'قطع']),
    );
    final unitsPerPack =
        int.tryParse(rawUnitsPerPack.split('.').first.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;

    final rawMoq = _arabicDigitsToWestern(
      field(['moq', 'الحد الأدنى', 'الحد الادنى', 'أقل كمية', 'اقل كمية', 'اقل كميه']),
    );
    final moq =
        int.tryParse(rawMoq.split('.').first.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;

    final rawStock = _arabicDigitsToWestern(
      field(
        ['stock_quantity', 'stock', 'المخزون', 'مخزون', 'الكمية', 'الكميه'],
        excludeTokens: ['اقل', 'أقل', 'moq', 'ادنى', 'أدنى'],
      ),
    );
    final stock =
        int.tryParse(rawStock.split('.').first.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

    final rawNew = field(['is_new_arrival', 'new_arrival', 'حاوية جديدة', 'جديد'])
        .toLowerCase();
    final isNewArrival = rawNew.isEmpty ||
        rawNew == 'true' ||
        rawNew == '1' ||
        rawNew == 'yes' ||
        rawNew == 'نعم';

    final imageUrl = field(
      ['image_url', 'image', 'صورة المنتج', 'صوره المنتج', 'رابط الصورة', 'رابط الصوره', 'الصورة', 'الصوره'],
    );
    final images = SecurityValidator.isSafeHttpsUrl(imageUrl)
        ? [imageUrl]
        : <String>[];

    return ProductModel(
      id: '',
      wholesalerId: wholesalerId,
      categoryId: categoryId,
      title: title,
      description: description.isNotEmpty ? description : null,
      images: images,
      unitType: unitType.isNotEmpty ? unitType : 'كرتونة 24 حبة',
      unitsPerPack: unitsPerPack < 1 ? 1 : unitsPerPack,
      pricePerUnit: JodFormatter.round3(price),
      moq: moq < 1 ? 1 : moq,
      stockQuantity: stock < 0 ? 0 : stock,
      isNewArrival: isNewArrival,
      createdAt: DateTime.now(),
    );
  }

  static String? _matchCategoryId(
      String input, List<CategoryModel> categories) {
    if (categories.isEmpty) return null;
    if (input.isEmpty) return categories.first.id;
    final normInput = _normalizeArabicLoose(input);
    final compactInput = normInput.replaceAll(' ', '');

    for (final cat in categories) {
      final normName = _normalizeArabicLoose(cat.nameAr);
      final compactName = normName.replaceAll(' ', '');
      if (cat.slug.toLowerCase() == normInput ||
          normName == normInput ||
          compactName == compactInput ||
          compactName.contains(compactInput) ||
          compactInput.contains(compactName)) {
        return cat.id;
      }
    }
    return categories.first.id;
  }

  /// Cleans placeholder empty values exported by Excel/Pandas (NaN, null, none, N/A).
  static String _cleanCellValue(String raw) {
    final trimmed = raw.replaceAll('\uFEFF', '').trim();
    final lower = trimmed.toLowerCase();
    if (lower == 'nan' || lower == 'null' || lower == 'none' || lower == 'n/a') {
      return '';
    }
    return trimmed;
  }

  static String _normalizeArabicLoose(String raw) {
    return raw
        .replaceAll('\uFEFF', '')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0640]'), '') // tashkeel & tatweel
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'ا{2,}'), 'ا') // handles typos like "االقسم" -> "القسم"
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  static String _normalizeHeader(String raw) {
    return _normalizeArabicLoose(raw)
        .replaceAll(RegExp(r'[()\[\]{}:*#]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _arabicDigitsToWestern(String input) {
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = input;
    for (int i = 0; i < arabic.length; i++) {
      out = out.replaceAll(arabic[i], '$i');
    }
    return out;
  }

  static List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ',' && !inQuotes) {
        result.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    result.add(buf.toString().trim());
    return result;
  }
}
