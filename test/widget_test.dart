import 'package:flutter_test/flutter_test.dart';
import 'package:jomla_jo/core/config/supabase_config.dart';
import 'package:jomla_jo/core/utils/jod_formatter.dart';
import 'package:jomla_jo/core/utils/whatsapp_helper.dart';
import 'package:jomla_jo/models/category.dart';
import 'package:jomla_jo/services/excel_import_service.dart';

void main() {
  group('JOD 3-Decimal Arithmetic & Formatting', () {
    test('formats JOD strictly to 3 decimal places', () {
      expect(JodFormatter.format(12.5), '12.500 د.أ');
      expect(JodFormatter.format(0.85), '0.850 د.أ');
      expect(JodFormatter.format(100), '100.000 د.أ');
    });

    test('calculates exact 5% commission and net payout using fils math', () {
      expect(JodFormatter.calculateCommission(100.000), 5.000);
      expect(JodFormatter.calculateNetPayout(100.000), 95.000);
      expect(JodFormatter.calculateCommission(120.000), 6.000);
      expect(JodFormatter.calculateNetPayout(120.000), 114.000);
    });

    test('calculates price per single piece inside pack', () {
      expect(JodFormatter.pricePerPiece(20.400, 24), 0.850);
    });
  });

  group('Jordanian WhatsApp Phone Normalizer', () {
    test('normalizes local and international Jordan numbers to 9627XXXXXXXX', () {
      expect(WhatsAppHelper.normalizeJordanPhone('0795123456'), '962795123456');
      expect(
          WhatsAppHelper.normalizeJordanPhone('+962 79 512 3456'), '962795123456');
      expect(WhatsAppHelper.normalizeJordanPhone('00962777112233'),
          '962777112233');
    });
  });

  group('Shipping Fee Calculator', () {
    test('pickup is always free and Amman base shipping is 3.000 JOD', () {
      expect(
        SupabaseConfig.calculateShippingFee(
          deliveryMethod: 'pickup',
          governorate: 'إربد',
          totalPacks: 15,
        ),
        0.000,
      );
      expect(
        SupabaseConfig.calculateShippingFee(
          deliveryMethod: 'delivery',
          governorate: 'عمّان',
          totalPacks: 5,
        ),
        3.000,
      );
      expect(
        SupabaseConfig.calculateShippingFee(
          deliveryMethod: 'delivery',
          governorate: 'إربد',
          totalPacks: 5,
        ),
        5.000,
      );
    });
  });

  group('Excel Bulk Import & Template Round-Trip', () {
    test('generates valid xlsx template and parses all sample products cleanly',
        () {
      final bytes = ExcelImportService.buildTemplateXlsx();
      expect(bytes.isNotEmpty, true);

      final categories = [
        CategoryModel(
          id: 'cat-kitchen',
          nameAr: 'مستلزمات مطبخ',
          slug: 'kitchen',
          createdAt: DateTime(2026),
        ),
        CategoryModel(
          id: 'cat-linens',
          nameAr: 'بياضات ومفروشات',
          slug: 'linens',
          createdAt: DateTime(2026),
        ),
      ];

      final result = ExcelImportService.parseFile(
        bytes: bytes,
        fileName: 'jomla_products_template.xlsx',
        wholesalerId: 'wholesaler-123',
        categories: categories,
      );

      expect(result.errors, isEmpty);
      expect(result.validProducts.length, 2);
      expect(result.validProducts.first.pricePerUnit, 18.500);
      expect(result.validProducts.first.categoryId, 'cat-kitchen');
      expect(result.validProducts.last.categoryId, 'cat-linens');
    });
  });

  group('Security Config Check', () {
    test('does not hardcode Supabase credentials in Dart source', () {
      // Without --dart-define, both must be empty strings (never hardcoded).
      expect(SupabaseConfig.url, isEmpty);
      expect(SupabaseConfig.anonKey, isEmpty);
    });
  });
}
