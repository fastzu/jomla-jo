import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomla_jo/core/config/supabase_config.dart';
import 'package:jomla_jo/core/utils/jod_formatter.dart';
import 'package:jomla_jo/core/utils/security_validator.dart';
import 'package:jomla_jo/core/utils/whatsapp_helper.dart';
import 'package:jomla_jo/models/ad_banner.dart';
import 'package:jomla_jo/models/category.dart';
import 'package:jomla_jo/models/discount_coupon.dart';
import 'package:jomla_jo/models/driver_invitation.dart';
import 'package:jomla_jo/models/order.dart';
import 'package:jomla_jo/models/subscription.dart';
import 'package:jomla_jo/models/wallet.dart';
import 'package:jomla_jo/services/document_forensics_service.dart';
import 'package:jomla_jo/services/excel_import_service.dart';
import 'package:jomla_jo/services/license_qr_service.dart';
import 'package:jomla_jo/widgets/map_location_picker.dart';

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
      expect(result.validProducts.last.unitType, 'دزينة 12 حبة');
    });

    test('parses Arabic headers with parentheses, typos, and NaN cleanly', () {
      final csv =
          'اسم المنتج (title),وصف المنتج,االقسم,وحدة التعبئة,عدد القطع بالوحدة,سعر الوحدة,اقل كمية MOQ ,المخزون,صورة المنتج\n'
          'سلة,سلة,بياضات و مفروشات,قطعة,24,10,1,20,NaN\n';
      final categories = [
        CategoryModel(
          id: 'cat-linens',
          nameAr: 'بياضات ومفروشات',
          slug: 'linens',
          createdAt: DateTime(2026),
        ),
      ];
      final res = ExcelImportService.parseFile(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'Book1.csv',
        wholesalerId: 'w-1',
        categories: categories,
      );
      expect(res.errors, isEmpty);
      expect(res.validProducts.length, 1);
      final p = res.validProducts.first;
      expect(p.title, 'سلة');
      expect(p.description, 'سلة');
      expect(p.categoryId, 'cat-linens');
      expect(p.unitType, 'قطعة');
      expect(p.unitsPerPack, 24);
      expect(p.pricePerUnit, 10.000);
      expect(p.moq, 1);
      expect(p.stockQuantity, 20);
      expect(p.images, isEmpty);
    });
  });

  group('Wholesaler Wallet, Bank Payouts & Automatic COD Commission Netting', () {
    test('deducts COD 5% commission automatically from Visa earnings in company bank',
        () {
      final visaSub = SubOrderModel(
        id: 'sub-visa',
        parentOrderId: 'ord-1',
        wholesalerId: 'w-1',
        subtotal: 200.000,
        commissionAmount: 10.000,
        wholesalerPayout: 190.000,
        status: 'packed',
        paymentMethod: 'card',
        paymentStatus: 'paid',
        parentOrderStatus: 'processing',
        createdAt: DateTime(2026, 5, 1),
      );
      final codSub = SubOrderModel(
        id: 'sub-cod',
        parentOrderId: 'ord-2',
        wholesalerId: 'w-1',
        subtotal: 100.000,
        commissionAmount: 5.000,
        wholesalerPayout: 95.000,
        status: 'packed',
        paymentMethod: 'cod',
        paymentStatus: 'unpaid',
        parentOrderStatus: 'processing',
        createdAt: DateTime(2026, 5, 2),
      );

      final summary = WalletSummary.compute(
        subOrders: [visaSub, codSub],
        payouts: const [],
        commissionPayments: const [],
      );

      // 190.000 Visa net - 5.000 COD commission = 185.000 withdrawable to bank!
      expect(summary.electronicNetEarnings, 190.000);
      expect(summary.codCommissionOwed, 5.000);
      expect(summary.codCommissionAutoDeducted, 5.000);
      expect(summary.withdrawableBalance, 185.000);
      expect(summary.commissionDue, 0.000);
    });

    test('shows commissionDue when wholesaler has COD orders and no Visa balance',
        () {
      final codSub = SubOrderModel(
        id: 'sub-cod',
        parentOrderId: 'ord-3',
        wholesalerId: 'w-1',
        subtotal: 100.000,
        commissionAmount: 5.000,
        wholesalerPayout: 95.000,
        status: 'packed',
        paymentMethod: 'cod',
        paymentStatus: 'unpaid',
        parentOrderStatus: 'processing',
        createdAt: DateTime(2026, 5, 2),
      );

      final unpaidSummary = WalletSummary.compute(
        subOrders: [codSub],
        payouts: const [],
        commissionPayments: const [],
      );
      expect(unpaidSummary.withdrawableBalance, 0.000);
      expect(unpaidSummary.commissionDue, 5.000);

      // Once wholesaler pays 5.000 JOD commission and admin confirms ('paid')
      final settledSummary = WalletSummary.compute(
        subOrders: [codSub],
        payouts: const [],
        commissionPayments: [
          CommissionPaymentModel(
            id: 'cp-1',
            wholesalerId: 'w-1',
            amount: 5.000,
            paymentMethod: 'cliq',
            status: 'paid',
            createdAt: DateTime(2026, 5, 3),
          ),
        ],
      );
      expect(settledSummary.commissionDue, 0.000);
      expect(settledSummary.withdrawableBalance, 0.000);
    });

    test('defers post-dated cheque commission until cheque due date arrives',
        () {
      final visaSub = SubOrderModel(
        id: 'sub-visa-2',
        parentOrderId: 'ord-v2',
        wholesalerId: 'w-1',
        subtotal: 200.000,
        commissionAmount: 10.000,
        wholesalerPayout: 190.000,
        status: 'packed',
        paymentMethod: 'card',
        paymentStatus: 'paid',
        parentOrderStatus: 'processing',
        createdAt: DateTime(2026, 12, 1),
      );
      final chequeSub = SubOrderModel(
        id: 'sub-chq-1',
        parentOrderId: 'ord-c1',
        wholesalerId: 'w-1',
        subtotal: 400.000,
        commissionAmount: 20.000,
        wholesalerPayout: 380.000,
        status: 'packed',
        paymentMethod: 'cheque',
        paymentStatus: 'pending',
        chequeStatus: 'agreed',
        chequeBankName: 'البنك العربي',
        chequeDueDate: DateTime(2027, 1, 15),
        parentOrderStatus: 'processing',
        createdAt: DateTime(2026, 12, 4),
      );

      // Before cheque due date (Dec 10, 2026): commission is DEFERRED, NOT deducted from Visa!
      final beforeDue = WalletSummary.compute(
        subOrders: [visaSub, chequeSub],
        payouts: const [],
        commissionPayments: const [],
        asOfDate: DateTime(2026, 12, 10),
      );
      expect(beforeDue.deferredChequeCommission, 20.000);
      expect(beforeDue.maturedChequeCommission, 0.000);
      expect(beforeDue.withdrawableBalance, 190.000);
      expect(beforeDue.commissionDue, 0.000);

      // On cheque due date (Jan 15, 2027): 20.000 JOD commission matures & auto-deducts from Visa!
      final onDue = WalletSummary.compute(
        subOrders: [visaSub, chequeSub],
        payouts: const [],
        commissionPayments: const [],
        asOfDate: DateTime(2027, 1, 15),
      );
      expect(onDue.deferredChequeCommission, 0.000);
      expect(onDue.maturedChequeCommission, 20.000);
      expect(onDue.withdrawableBalance, 170.000);
      expect(onDue.commissionDue, 0.000);
    });
  });

  group('Security Regression Suite (OWASP API + MASVS + DevSecOps)', () {
    test('does not hardcode Supabase credentials in Dart source', () {
      expect(SupabaseConfig.url, isEmpty);
      expect(SupabaseConfig.anonKey, isEmpty);
    });

    test('blocks SSRF, localhost, private IPs, and non-HTTPS schemes', () {
      expect(SecurityValidator.isSafeHttpsUrl('javascript:alert(1)'), false);
      expect(SecurityValidator.isSafeHttpsUrl('file:///etc/passwd'), false);
      expect(SecurityValidator.isSafeHttpsUrl('http://example.com/a.jpg'), false);
      expect(SecurityValidator.isSafeHttpsUrl('https://localhost/admin'), false);
      expect(SecurityValidator.isSafeHttpsUrl('https://127.0.0.1/secret'), false);
      expect(
        SecurityValidator.isSafeHttpsUrl('https://169.254.169.254/latest/meta-data'),
        false,
      );
      expect(SecurityValidator.isSafeHttpsUrl('https://192.168.1.10/img.png'), false);
      expect(
        SecurityValidator.isSafeHttpsUrl('https://images.unsplash.com/photo-123'),
        true,
      );
    });

    test('neutralizes Excel/CSV formula injection prefixes', () {
      expect(
        SecurityValidator.sanitizeSpreadsheetText('=CMD|\' /C calc\'!A0'),
        'CMD|\' /C calc\'!A0',
      );
      expect(
        SecurityValidator.sanitizeSpreadsheetText('+SUM(A1:A5)'),
        'SUM(A1:A5)',
      );
      expect(
        SecurityValidator.sanitizeSpreadsheetText('@HYPERLINK("http://evil")'),
        'HYPERLINK("http://evil")',
      );
    });

    test('rejects disguised non-image uploads via magic-byte inspection', () {
      final maliciousScript = Uint8List.fromList(
        '<script>alert("xss")</script>'.codeUnits,
      );
      expect(
        SecurityValidator.validateImageUpload(maliciousScript, 'license.jpg'),
        isNotNull,
      );

      final validPng = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      ]);
      expect(
        SecurityValidator.validateImageUpload(validPng, 'license.png'),
        isNull,
      );

      final validJpeg = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
      ]);
      expect(
        SecurityValidator.validateImageUpload(validJpeg, 'receipt.jpg'),
        isNull,
      );
      expect(
        SecurityValidator.validateImageUpload(validJpeg, 'receipt.jfif'),
        isNull,
      );
      expect(
        SecurityValidator.validateImageUpload(validJpeg, 'web_blob_upload'),
        isNull,
      );
      expect(
        SecurityValidator.validateImageUpload(validJpeg, 'fake.svg'),
        isNotNull,
      );
    });

    test('enforces registration password policy & masks internal errors', () {
      expect(SecurityValidator.validateRegistrationPassword('123456'), isNotNull);
      expect(SecurityValidator.validateRegistrationPassword('abcdefgh'), isNotNull);
      expect(SecurityValidator.validateRegistrationPassword('Jomla2026'), isNull);

      final masked = SecurityValidator.safeUserError(
        Exception('Assertion failed: file:///C:/secret/path/supabase.dart:46:7'),
        'خطأ آمن للمستخدم',
      );
      expect(masked, 'خطأ آمن للمستخدم');
      expect(masked.contains('file:///'), false);
    });
  });

  group('Automatic Jordanian License QR & Expiry Verification', () {
    test('detects official Jordanian government license QR, expiry date & ID',
        () {
      final res = LicenseQrService.analyzeQrPayload(
        'https://services.ammancity.gov.jo/license/verify?id=202698765&exp=31/12/2026',
      );
      expect(res.found, true);
      expect(res.isOfficialJordanSource, true);
      expect(res.extractedLicenseNumber, '202698765');
      expect(res.extractedExpiryDate, DateTime(2026, 12, 31));
    });

    test('rejects invalid short non-official QR payload', () {
      final res = LicenseQrService.analyzeQrPayload('hello');
      expect(res.found, true);
      expect(res.isOfficialJordanSource, false);
      expect(res.extractedExpiryDate, isNull);
    });
  });

  group('Google Maps Location Picker Parser', () {
    test('parses @lat,lng, query=lat,lng, !3d..!4d.., and raw coords', () {
      final atUrl = MapLocationPickerDialog.parseGoogleMapsInput(
        'https://www.google.com/maps/place/Amman/@31.953949,35.910635,15z',
      );
      expect(atUrl, isNotNull);
      expect(atUrl!.latitude, closeTo(31.953949, 0.0001));
      expect(atUrl.longitude, closeTo(35.910635, 0.0001));

      final queryUrl = MapLocationPickerDialog.parseGoogleMapsInput(
        'https://www.google.com/maps/search/?api=1&query=32.556800,35.846900',
      );
      expect(queryUrl, isNotNull);
      expect(queryUrl!.latitude, closeTo(32.5568, 0.0001));
      expect(queryUrl.longitude, closeTo(35.8469, 0.0001));

      final dataUrl = MapLocationPickerDialog.parseGoogleMapsInput(
        'https://www.google.com/maps/place/Test/data=!3d29.5321!4d35.0063',
      );
      expect(dataUrl, isNotNull);
      expect(dataUrl!.latitude, closeTo(29.5321, 0.0001));

      final raw = MapLocationPickerDialog.parseGoogleMapsInput('32.0728, 36.0880');
      expect(raw, isNotNull);
      expect(raw!.googleMapsUrl, contains('32.072800,36.088000'));

      expect(MapLocationPickerDialog.parseGoogleMapsInput('not a map'), isNull);
    });
  });

  group('5-Minute Customer Cancel Window & Subscription Plans', () {
    test('allows customer cancellation only within first 5 minutes while pending',
        () {
      final freshOrder = MasterOrderModel(
        id: 'o-1',
        orderNumber: 'ORD-2026-100001',
        retailerId: 'r-1',
        totalAmount: 50.000,
        shippingFee: 3.000,
        deliveryMethod: 'delivery',
        paymentMethod: 'cod',
        status: 'pending',
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );
      expect(freshOrder.canCustomerCancel, true);
      expect(freshOrder.cancelRemainingDuration.inSeconds, greaterThan(100));

      final expiredOrder = MasterOrderModel(
        id: 'o-2',
        orderNumber: 'ORD-2026-100002',
        retailerId: 'r-1',
        totalAmount: 50.000,
        shippingFee: 3.000,
        deliveryMethod: 'delivery',
        paymentMethod: 'cod',
        status: 'pending',
        createdAt: DateTime.now().subtract(const Duration(minutes: 6)),
      );
      expect(expiredOrder.canCustomerCancel, false);
      expect(expiredOrder.cancelRemainingDuration, Duration.zero);
    });

    test('provides 3 subscription tiers with lower platform commissions', () {
      expect(SubscriptionPlanInfo.allPlans.length, 3);
      expect(SubscriptionPlanInfo.byCode('free').commissionPercent, 5.0);
      expect(SubscriptionPlanInfo.byCode('pro').commissionPercent, 3.5);
      expect(SubscriptionPlanInfo.byCode('enterprise').commissionPercent, 2.5);
    });
  });

  group('Targeted Discount Coupons (Custom Date Range & Specific Users)', () {
    test('enforces custom registration date range, role, and specific user IDs',
        () {
      final coupon = DiscountCouponModel(
        id: 'c-1',
        code: 'DEC2026',
        title: 'خصم لمسجلي 2 ديسمبر',
        discountType: 'percent',
        discountValue: 15,
        minOrderAmount: 50.000,
        targetRole: 'retailer',
        targetUserIds: const ['u-1', 'u-2'],
        registeredFrom: DateTime(2026, 12, 1),
        registeredTo: DateTime(2026, 12, 3),
        createdAt: DateTime(2026, 12, 3),
      );

      // Eligible user registered inside custom date window
      expect(
        coupon.calculateDiscountFor(
          subtotal: 100.000,
          userId: 'u-1',
          userRole: 'retailer',
          userCity: 'عمّان',
          userRegisteredAt: DateTime(2026, 12, 2),
        ),
        15.000,
      );

      // Ineligible: registered outside custom date range
      expect(
        coupon.calculateDiscountFor(
          subtotal: 100.000,
          userId: 'u-1',
          userRole: 'retailer',
          userCity: 'عمّان',
          userRegisteredAt: DateTime(2026, 11, 20),
        ),
        0.000,
      );

      // Ineligible: not in targetUserIds
      expect(
        coupon.calculateDiscountFor(
          subtotal: 100.000,
          userId: 'u-99',
          userRole: 'retailer',
          userCity: 'عمّان',
          userRegisteredAt: DateTime(2026, 12, 2),
        ),
        0.000,
      );
    });
  });

  group('Ad Banners & Live Order Progress Tracking', () {
    test('parses image and video ad banners with 10-second default duration',
        () {
      final imgAd = AdBannerModel.fromJson({
        'id': 'ad-1',
        'title': 'عروض الجملة',
        'media_type': 'image',
        'media_url': 'https://cdn.jomla.jo/banner1.jpg',
        'is_active': true,
      });
      expect(imgAd.isVideo, false);
      expect(imgAd.durationSeconds, 10);

      final videoAd = AdBannerModel.fromJson({
        'id': 'ad-2',
        'title': 'فيديو تعريفي',
        'media_type': 'video',
        'media_url': 'https://cdn.jomla.jo/promo.mp4',
        'duration_seconds': 10,
        'is_active': true,
      });
      expect(videoAd.isVideo, true);
      expect(videoAd.durationSeconds, 10);
    });

    test('computes accurate live progress percentage across order lifecycle',
        () {
      MasterOrderModel buildWithStatus(String st) => MasterOrderModel(
            id: 'ord-$st',
            orderNumber: 'ORD-2026-999',
            retailerId: 'r-1',
            totalAmount: 100.000,
            shippingFee: 3.000,
            deliveryMethod: 'delivery',
            paymentMethod: 'cod',
            status: st,
            createdAt: DateTime(2026, 12, 4),
          );

      expect(buildWithStatus('pending').progressPercent, 25);
      expect(buildWithStatus('pending').isActiveForTracking, true);
      expect(buildWithStatus('processing').progressPercent, 50);
      expect(buildWithStatus('shipped').progressPercent, 75);
      expect(buildWithStatus('delivered').progressPercent, 100);
      expect(buildWithStatus('delivered').isActiveForTracking, false);
      expect(buildWithStatus('cancelled').progressPercent, 0);
      expect(buildWithStatus('cancelled').isActiveForTracking, false);
    });

    test('enforces 5-min wholesaler cancel window, history split, and driver GPS',
        () {
      final freshSub = SubOrderModel(
        id: 's-1',
        parentOrderId: 'o-1',
        wholesalerId: 'w-1',
        subtotal: 120.000,
        commissionAmount: 6.000,
        wholesalerPayout: 114.000,
        status: 'new',
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );
      expect(freshSub.canWholesalerCancel, true);
      expect(freshSub.isCompletedOrArchived, false);

      final expiredSub = SubOrderModel(
        id: 's-2',
        parentOrderId: 'o-2',
        wholesalerId: 'w-1',
        subtotal: 120.000,
        commissionAmount: 6.000,
        wholesalerPayout: 114.000,
        status: 'new',
        createdAt: DateTime.now().subtract(const Duration(minutes: 7)),
      );
      expect(expiredSub.canWholesalerCancel, false);

      final finishedSub = freshSub.copyWith(status: 'handed_to_shipping');
      expect(finishedSub.isCompletedOrArchived, true);

      final trackedOrder = MasterOrderModel(
        id: 'o-3',
        orderNumber: 'ORD-2026-888',
        retailerId: 'r-1',
        totalAmount: 150.000,
        shippingFee: 3.000,
        deliveryMethod: 'delivery',
        paymentMethod: 'cod',
        status: 'shipped',
        driverId: 'd-1',
        driverName: 'أحمد السائق',
        driverLat: 31.9539,
        driverLng: 35.9106,
        createdAt: DateTime(2026, 12, 4),
      );
      expect(trackedOrder.hasLiveDriverLocation, true);
      expect(trackedOrder.driverGoogleMapsUrl, contains('31.953900,35.910600'));

      final inv = DriverInvitationModel.fromJson({
        'id': 'inv-1',
        'order_id': 'o-3',
        'driver_id': 'd-1',
        'invited_by_name': 'مستودع عمّان',
        'order_number': 'ORD-2026-888',
        'shipping_city': 'عمّان',
        'status': 'pending',
        'profiles': {'full_name': 'أحمد السائق', 'phone': '0791234567'},
      });
      expect(inv.isPending, true);
      expect(inv.driverName, 'أحمد السائق');
      expect(inv.copyWith(status: 'accepted').isAccepted, true);
      expect(inv.copyWith(status: 'rejected').isRejected, true);

      final link = CompanyDriverLinkModel.fromJson({
        'id': 'lnk-1',
        'wholesaler_id': 'w-1',
        'driver_id': 'd-1',
        'wholesaler_name': 'شركة عمّان للجملة',
        'driver_name': 'أحمد السائق',
        'driver_phone': '0791234567',
        'status': 'pending',
      });
      expect(link.isPending, true);
      expect(link.copyWith(status: 'accepted').isAccepted, true);
    });
  });

  group('Commercial Registry & Jordanian Cheque Anti-Forgery Forensics', () {
    test('detects Photoshop/Canva editing metadata signatures immediately', () {
      final forgedBytes = Uint8List.fromList(
        utf8.encode('JFIF...Adobe Photoshop 2025...fake'),
      );
      expect(
        DocumentForensicsService.detectEditingSoftwareSignature(forgedBytes),
        'ADOBE PHOTOSHOP',
      );

      final cleanBytes = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
      ]);
      expect(
        DocumentForensicsService.detectEditingSoftwareSignature(cleanBytes),
        isNull,
      );
    });

    test('rejects cheque when bank or due date mismatches or tampering found',
        () {
      final cleanBytes = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
      ]);
      final wrongDate = DocumentForensicsService.inspectJordanianCheque(
        bytes: cleanBytes,
        expectedBankName: 'البنك العربي',
        expectedDueDate: DateTime(2027, 2, 1),
        serverAiResult: {
          'bank_name': 'البنك العربي',
          'due_date': '2027-03-15',
          'has_micr_line': true,
          'tampering_detected': false,
        },
      );
      expect(wrongDate.isRejected, true);
      expect(wrongDate.dueDateMatches, false);

      final wrongBank = DocumentForensicsService.inspectJordanianCheque(
        bytes: cleanBytes,
        expectedBankName: 'البنك العربي',
        expectedDueDate: DateTime(2027, 2, 1),
        serverAiResult: {
          'bank_name': 'بنك الاتحاد',
          'due_date': '2027-02-01',
          'has_micr_line': true,
          'tampering_detected': false,
        },
      );
      expect(wrongBank.isRejected, true);
      expect(wrongBank.bankMatches, false);

      final matched = DocumentForensicsService.inspectJordanianCheque(
        bytes: cleanBytes,
        expectedBankName: 'البنك العربي',
        expectedDueDate: DateTime(2027, 2, 1),
        serverAiResult: {
          'bank_name': 'البنك العربي',
          'due_date': '2027-02-01',
          'has_micr_line': true,
          'tampering_detected': false,
        },
      );
      expect(matched.isRejected, false);
      expect(matched.bankMatches, true);
      expect(matched.dueDateMatches, true);
    });
  });
}
