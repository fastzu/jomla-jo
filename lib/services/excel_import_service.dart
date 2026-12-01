import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import '../core/utils/jod_formatter.dart';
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
      TextCellValue('درزن 12 حبة'),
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

      final sheet = excel.tables.values.first;
      if (sheet.rows.length < 2) {
        return const ExcelImportResult(
          validProducts: [],
          errors: [
            'يجب أن يحتوي الملف على صف العناوين وصف واحد على الأقل من المنتجات.'
          ],
        );
      }

      final headers = sheet.rows.first
          .map((cell) => _normalizeHeader(cell?.value?.toString() ?? ''))
          .toList();

      for (int i = 1; i < sheet.rows.length; i++) {
        final row = sheet.rows[i];
        final values =
            row.map((cell) => cell?.value?.toString().trim() ?? '').toList();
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
      final values = _splitCsvLine(lines[i]);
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
    String field(List<String> aliases) {
      for (final alias in aliases) {
        final idx = headers.indexOf(alias);
        if (idx != -1 && idx < values.length) {
          return values[idx].trim();
        }
      }
      return '';
    }

    final title = field(['title', 'name', 'product', 'اسم المنتج', 'المنتج']);
    if (title.isEmpty) {
      errors.add('الصف $rowNumber: اسم المنتج (title) مفقود.');
      return null;
    }

    final rawPrice = field(
        ['price_per_unit', 'price', 'jod', 'السعر', 'سعر الوحدة']);
    final price = double.tryParse(rawPrice.replaceAll(',', '.'));
    if (price == null || price <= 0) {
      errors.add('الصف $rowNumber ("$title"): سعر غير صالح "$rawPrice".');
      return null;
    }

    final description = field(['description', 'desc', 'الوصف']);
    final rawCategory =
        field(['category_slug', 'category', 'القسم', 'التصنيف']);
    final categoryId = _matchCategoryId(rawCategory, categories);

    final unitType = field(['unit_type', 'unit', 'وحدة التعبئة', 'الوحدة']);
    final unitsPerPack =
        int.tryParse(field(['units_per_pack', 'pack', 'عدد القطع'])) ?? 1;
    final moq = int.tryParse(field(['moq', 'الحد الأدنى', 'أقل كمية'])) ?? 1;
    final stock =
        int.tryParse(field(['stock_quantity', 'stock', 'المخزون', 'الكمية'])) ??
            0;

    final rawNew =
        field(['is_new_arrival', 'new_arrival', 'حاوية جديدة', 'جديد'])
            .toLowerCase();
    final isNewArrival = rawNew.isEmpty ||
        rawNew == 'true' ||
        rawNew == '1' ||
        rawNew == 'yes' ||
        rawNew == 'نعم';

    final imageUrl = field(['image_url', 'image', 'الصورة', 'رابط الصورة']);
    final images = (imageUrl.startsWith('http://') ||
            imageUrl.startsWith('https://'))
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
    final lower = input.toLowerCase().trim();
    for (final cat in categories) {
      if (cat.slug.toLowerCase() == lower ||
          cat.nameAr.toLowerCase() == lower ||
          cat.nameAr.contains(input)) {
        return cat.id;
      }
    }
    return categories.first.id;
  }

  static String _normalizeHeader(String raw) {
    return raw
        .replaceAll('\uFEFF', '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '_');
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
