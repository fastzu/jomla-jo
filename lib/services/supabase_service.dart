import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/jod_formatter.dart';
import '../core/utils/security_validator.dart';
import '../models/ad_banner.dart';
import '../models/app_settings.dart';
import '../models/cart_item.dart';
import '../models/category.dart';
import '../models/discount_coupon.dart';
import '../models/driver_invitation.dart';
import '../models/notification_model.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/profile.dart';
import '../models/subscription.dart';
import '../models/wallet.dart';
import 'desktop_oauth_helper.dart';

class SupabaseService {
  SupabaseClient get _client => Supabase.instance.client;

  User? get currentAuthUser => _client.auth.currentUser;

  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  static const String mobileOAuthRedirectUrl = 'jo.jomla.app://login-callback';

  /// Launches Google OAuth sign-in via Supabase Auth:
  /// - Web: redirects back to `Uri.base.origin` (e.g. `http://localhost:3000` or live domain).
  /// - Windows/macOS/Linux Desktop: runs a temporary loopback listener on `http://localhost:3000`
  ///   to capture the PKCE `?code=` and exchange it for a live session automatically.
  /// - Android/iOS: deep-links back into the installed app via `jo.jomla.app://login-callback`.
  Future<bool> signInWithGoogle() async {
    if (kIsWeb) {
      return _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: Uri.base.origin,
        authScreenLaunchMode: LaunchMode.platformDefault,
      );
    }
    return signInWithDesktopLoopbackOAuth(
      client: _client,
      provider: OAuthProvider.google,
    );
  }

  /// Launches Apple OAuth sign-in via Supabase Auth (enabled once Apple Developer account is active).
  Future<bool> signInWithApple() async {
    if (kIsWeb) {
      return _client.auth.signInWithOAuth(
        OAuthProvider.apple,
        redirectTo: Uri.base.origin,
        authScreenLaunchMode: LaunchMode.platformDefault,
      );
    }
    return signInWithDesktopLoopbackOAuth(
      client: _client,
      provider: OAuthProvider.apple,
    );
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? userMetadata,
  }) async {
    return _client.auth.signUp(
      email: email,
      password: password,
      data: userMetadata,
    );
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Permanently deletes the authenticated user's account via SECURITY DEFINER RPC.
  /// Required by Apple App Store Guideline 5.1.1(v).
  Future<void> deleteMyAccount() async {
    await _client.rpc('delete_my_account');
    await _client.auth.signOut();
  }

  Future<UserProfile?> fetchProfile(String userId) async {
    final res = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (res == null) return null;
    return UserProfile.fromJson(res);
  }

  Future<UserProfile> createProfile(UserProfile profile) async {
    final res = await _client
        .from('profiles')
        .upsert(profile.toInsertJson(), onConflict: 'id')
        .select()
        .single();
    return UserProfile.fromJson(res);
  }

  Future<void> updateLicensePath(String userId, String licensePath) async {
    await _client
        .from('profiles')
        .update({'license_image_url': licensePath})
        .eq('id', userId);
  }

  /// Calls the `verify_license_automatically` Postgres RPC to save the uploaded license
  /// image, validate its QR code + expiry date, and automatically verify the account.
  Future<Map<String, dynamic>> verifyLicenseAutomatically({
    required String licensePath,
    required String? qrPayload,
    required DateTime? expiryDate,
    String? licenseNumber,
  }) async {
    final expiryIso = expiryDate != null
        ? '${expiryDate.year.toString().padLeft(4, '0')}-${expiryDate.month.toString().padLeft(2, '0')}-${expiryDate.day.toString().padLeft(2, '0')}'
        : null;

    final res = await _client.rpc(
      'verify_license_automatically',
      params: {
        'p_license_path': licensePath,
        'p_qr_payload': qrPayload ?? '',
        'p_expiry_date': expiryIso,
        'p_license_number': licenseNumber,
      },
    );

    if (res is Map<String, dynamic>) {
      return res;
    }
    return {
      'verified': false,
      'message': 'تم حفظ صورة الرخصة بنجاح وتم تحويلها للمراجعة.',
    };
  }

  /// Updates only safe editable fields (role & is_verified are protected by DB trigger).
  Future<UserProfile> updateOwnProfile({
    required String userId,
    required String fullName,
    required String phone,
    required String businessName,
    required String city,
    String? addressDetails,
    String? bio,
    String? workingHours,
    String? logoUrl,
    double? minOrderAmount,
  }) async {
    final payload = <String, dynamic>{
      'full_name': fullName,
      'phone': phone,
      'business_name': businessName,
      'city': city,
      'address_details': addressDetails,
      'bio': bio,
      'working_hours': workingHours,
      'logo_url': ?logoUrl,
      if (minOrderAmount != null)
        'min_order_amount': JodFormatter.round3(minOrderAmount),
    };

    final res = await _client
        .from('profiles')
        .update(payload)
        .eq('id', userId)
        .select()
        .single();
    return UserProfile.fromJson(res);
  }

  Future<List<UserProfile>> fetchVerifiedWholesalers() async {
    final res = await _client
        .from('profiles')
        .select()
        .eq('role', 'wholesaler')
        .eq('is_verified', true)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<UserProfile>> fetchActiveDrivers() async {
    final res = await _client
        .from('profiles')
        .select()
        .eq('role', 'driver')
        .eq('is_suspended', false)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<UserProfile>> fetchAllProfiles() async {
    final res = await _client
        .from('profiles')
        .select()
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> setProfileVerified(String profileId, bool isVerified) async {
    await _client
        .from('profiles')
        .update({'is_verified': isVerified})
        .eq('id', profileId);
  }

  Future<List<CategoryModel>> fetchCategories() async {
    final res = await _client.from('categories').select().order('created_at');
    return (res as List)
        .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetches catalog products via DB-enforced Golden Rule RPC (`get_catalog_products`),
  /// which masks wholesale prices as NULL for unverified users & guests at the database layer.
  Future<List<ProductModel>> fetchProducts() async {
    try {
      final res = await _client.rpc('get_catalog_products');
      return (res as List)
          .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      final res = await _client
          .from('products')
          .select(
              '*, profiles!products_wholesaler_id_fkey(business_name, city, address_details, min_order_amount)')
          .order('created_at', ascending: false);
      return (res as List)
          .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }
  }

  Future<ProductModel> createProduct(ProductModel product) async {
    final res = await _client
        .from('products')
        .insert(product.toDbInsertJson())
        .select(
            '*, profiles!products_wholesaler_id_fkey(business_name, city, address_details, min_order_amount)')
        .single();
    return ProductModel.fromJson(res);
  }

  /// Bulk inserts products imported from Excel/CSV directly under the wholesaler's profile.
  Future<List<ProductModel>> bulkCreateProducts(
      List<ProductModel> products) async {
    if (products.isEmpty) return [];
    final payload = products.map((p) => p.toDbInsertJson()).toList();
    final res = await _client
        .from('products')
        .insert(payload)
        .select(
            '*, profiles!products_wholesaler_id_fkey(business_name, city, address_details, min_order_amount)');
    return (res as List)
        .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> quickUpdateProduct({
    required String productId,
    required double pricePerUnit,
    required int stockQuantity,
  }) async {
    await _client.from('products').update({
      'price_per_unit': JodFormatter.round3(pricePerUnit),
      'stock_quantity': stockQuantity,
    }).eq('id', productId);
  }

  Future<void> deleteProduct(String productId) async {
    await _client.from('products').delete().eq('id', productId);
  }

  /// Uploads validated binary image data to a user-scoped folder (`{userId}/...`).
  Future<String> uploadBytes({
    required String bucket,
    required String fileName,
    required Uint8List bytes,
    required bool isPublicBucket,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw Exception('يجب تسجيل الدخول لرفع الملفات.');
    }

    final validationError =
        SecurityValidator.validateImageUpload(bytes, fileName);
    if (validationError != null) {
      throw Exception(validationError);
    }

    final detectedMime = SecurityValidator.detectImageMimeType(bytes);
    final defaultExt = detectedMime == 'image/png'
        ? 'png'
        : detectedMime == 'image/webp'
            ? 'webp'
            : 'jpg';

    var cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (cleanName.isEmpty || !cleanName.contains('.')) {
      cleanName = 'upload.$defaultExt';
    }

    final storagePath =
        '$uid/${DateTime.now().millisecondsSinceEpoch}_$cleanName';

    await _client.storage.from(bucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: detectedMime, upsert: false),
        );

    if (isPublicBucket) {
      return _client.storage.from(bucket).getPublicUrl(storagePath);
    }
    return storagePath;
  }

  /// Uploads an Ad Banner media file (image or MP4/MOV/WebM video) to the public `products` bucket under `{uid}/ads/...`.
  Future<String> uploadAdMedia({
    required String mediaType,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw Exception('يجب تسجيل الدخول لرفع الإعلانات.');
    }

    if (mediaType == 'video') {
      final err = SecurityValidator.validateVideoUpload(bytes, fileName);
      if (err != null) throw Exception(err);
      final mime = SecurityValidator.detectVideoMimeType(fileName);
      var cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      if (cleanName.isEmpty || !cleanName.contains('.')) {
        cleanName = 'ad_video.mp4';
      }
      final storagePath =
          '$uid/ads/${DateTime.now().millisecondsSinceEpoch}_$cleanName';
      await _client.storage.from('products').uploadBinary(
            storagePath,
            bytes,
            fileOptions: FileOptions(contentType: mime, upsert: false),
          );
      return _client.storage.from('products').getPublicUrl(storagePath);
    }

    return uploadBytes(
      bucket: 'products',
      fileName: 'ad_$fileName',
      bytes: bytes,
      isPublicBucket: true,
    );
  }

  /// Resolves either an external URL or a private Supabase storage path into a short-lived signed URL.
  Future<String?> resolvePrivateFileUrl({
    required String bucket,
    required String? storedValue,
  }) async {
    if (storedValue == null || storedValue.isEmpty) return null;
    if (storedValue.startsWith('http://') ||
        storedValue.startsWith('https://')) {
      return storedValue;
    }
    return _client.storage.from(bucket).createSignedUrl(storedValue, 3600);
  }

  /// Executes server-side authoritative order splitting via `place_verified_order` RPC:
  /// DB validates prices, MOQ, stock (FOR UPDATE), wholesaler minimums, COD < 500 JOD, & 5% commission.
  Future<MasterOrderModel> placeSplitOrder({
    required UserProfile retailer,
    required List<WholesalerCartGroup> groups,
    required double shippingFee,
    required String deliveryMethod,
    required String shippingCity,
    required String shippingAddress,
    required String paymentMethod,
    String? paymentProofUrl,
    double? shippingLat,
    double? shippingLng,
    String? shippingMapsUrl,
    DateTime? chequeDueDate,
    String? chequeBankName,
    String? chequeNumber,
    String? chequeNotes,
  }) async {
    final payloadItems = <Map<String, dynamic>>[];
    for (final group in groups) {
      for (final item in group.items) {
        payloadItems.add({
          'product_id': item.product.id,
          'quantity': item.quantity,
        });
      }
    }

    final params = <String, dynamic>{
      'p_delivery_method': deliveryMethod,
      'p_shipping_city': shippingCity,
      'p_shipping_address': shippingAddress,
      'p_payment_method': paymentMethod,
      'p_payment_proof_url': paymentProofUrl,
      'p_items': payloadItems,
      'p_shipping_phone': retailer.phone,
    };
    if (shippingLat != null && shippingLng != null) {
      params['p_shipping_lat'] = shippingLat;
      params['p_shipping_lng'] = shippingLng;
      params['p_shipping_maps_url'] = shippingMapsUrl;
    }
    if (paymentMethod == 'cheque' && chequeDueDate != null) {
      params['p_cheque_due_date'] =
          '${chequeDueDate.year.toString().padLeft(4, '0')}-${chequeDueDate.month.toString().padLeft(2, '0')}-${chequeDueDate.day.toString().padLeft(2, '0')}';
      params['p_cheque_bank_name'] = chequeBankName;
      params['p_cheque_number'] = chequeNumber;
      params['p_cheque_notes'] = chequeNotes;
    }

    final orderId = await _client.rpc(
      'place_verified_order',
      params: params,
    ) as String;

    final fetched = await fetchOrderById(orderId);
    if (fetched == null) {
      throw Exception('Order created but could not be reloaded.');
    }
    return fetched;
  }

  Future<MasterOrderModel?> fetchOrderById(String orderId) async {
    final res = await _client
        .from('orders')
        .select(
          '*, profiles!orders_retailer_id_fkey(full_name, business_name, phone), sub_orders(*, profiles!sub_orders_wholesaler_id_fkey(business_name, city, phone), order_items(*, products(title, unit_type, units_per_pack)))',
        )
        .eq('id', orderId)
        .maybeSingle();
    if (res == null) return null;
    return MasterOrderModel.fromJson(res);
  }

  Future<void> cancelUnpaidOrder(String orderId) async {
    await _client.rpc(
      'cancel_unpaid_order',
      params: {'p_order_id': orderId},
    );
  }

  Future<List<MasterOrderModel>> fetchOrders() async {
    final res = await _client
        .from('orders')
        .select(
          '*, profiles!orders_retailer_id_fkey(full_name, business_name, phone), sub_orders(*, profiles!sub_orders_wholesaler_id_fkey(business_name, city, phone), order_items(*, products(title, unit_type, units_per_pack)))',
        )
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => MasterOrderModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<SubOrderModel>> fetchWholesalerSubOrders(
      String wholesalerId) async {
    final res = await _client
        .from('sub_orders')
        .select(
          '*, orders(order_number, delivery_method, shipping_city, shipping_phone, retailer_business_name, shipping_maps_url, payment_method, payment_status, status, cheque_due_date, cheque_bank_name, cheque_number, cheque_notes, cheque_status, cheque_counter_due_date, cheque_counter_note, cheque_verification_status, cheque_verification_score, cheque_verification_notes, driver_name), profiles!sub_orders_wholesaler_id_fkey(business_name, city, phone), order_items(*, products(title, unit_type, units_per_pack))',
        )
        .eq('wholesaler_id', wholesalerId)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => SubOrderModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> wholesalerRespondCheque({
    required String orderId,
    required String action, // 'agree' | 'counter' | 'reject' | 'clear'
    DateTime? counterDueDate,
    String? counterNote,
  }) async {
    String? fmtDate(DateTime? d) => d == null
        ? null
        : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    await _client.rpc(
      'wholesaler_respond_cheque',
      params: {
        'p_order_id': orderId,
        'p_action': action,
        'p_counter_due_date': fmtDate(counterDueDate),
        'p_counter_note': counterNote,
      },
    );
  }

  Future<void> retailerRespondChequeCounter({
    required String orderId,
    required bool accept,
  }) async {
    await _client.rpc(
      'retailer_respond_cheque_counter',
      params: {
        'p_order_id': orderId,
        'p_accept': accept,
      },
    );
  }

  // ---- Wallet: Payout Requests & Commission Settlements ----

  Future<List<PayoutRequestModel>> fetchPayoutRequests(
      {String? wholesalerId}) async {
    var query = _client
        .from('payout_requests')
        .select('*, profiles!payout_requests_wholesaler_id_fkey(business_name, full_name)');
    if (wholesalerId != null) {
      query = query.eq('wholesaler_id', wholesalerId);
    }
    final res = await query.order('created_at', ascending: false);
    return (res as List)
        .map((e) => PayoutRequestModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<CommissionPaymentModel>> fetchCommissionPayments(
      {String? wholesalerId}) async {
    var query = _client
        .from('commission_payments')
        .select('*, profiles!commission_payments_wholesaler_id_fkey(business_name, full_name)');
    if (wholesalerId != null) {
      query = query.eq('wholesaler_id', wholesalerId);
    }
    final res = await query.order('created_at', ascending: false);
    return (res as List)
        .map((e) => CommissionPaymentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Attempts automated payout via `process-payout` Edge Function (which verifies balance
  /// in Postgres and dispatches to Corporate Bank API if configured), falling back to the
  /// direct `request_wholesaler_payout` RPC when `process-payout` is not yet deployed.
  Future<String> requestWholesalerPayout({
    required double amount,
    required String bankName,
    required String accountHolder,
    required String iban,
    String? cliqAlias,
  }) async {
    final rounded = JodFormatter.round3(amount);
    try {
      final res = await _client.functions.invoke(
        'process-payout',
        body: {
          'amount': rounded,
          'bank_name': bankName,
          'account_holder': accountHolder,
          'iban': iban,
          'cliq_alias': cliqAlias,
        },
      );
      if (res.status == 200 && res.data is Map<String, dynamic>) {
        final id = (res.data as Map<String, dynamic>)['payout_request_id']
            ?.toString();
        if (id != null && id.isNotEmpty) return id;
      }
    } on FunctionException catch (e) {
      // Only fall back to direct RPC if Edge Function is not deployed (404)
      if (e.status != 404) {
        final msg = e.details is Map<String, dynamic>
            ? (e.details as Map<String, dynamic>)['error']?.toString()
            : e.details?.toString();
        if (msg != null && msg.isNotEmpty) {
          throw Exception(msg);
        }
      }
    } catch (_) {
      // Network/undeployed fallback to direct verified Postgres RPC
    }

    final id = await _client.rpc(
      'request_wholesaler_payout',
      params: {
        'p_amount': rounded,
        'p_bank_name': bankName,
        'p_account_holder': accountHolder,
        'p_iban': iban,
        'p_cliq_alias': cliqAlias,
      },
    ) as String;
    return id;
  }

  Future<String> submitCommissionPayment({
    required double amount,
    required String paymentMethod,
    String? receiptUrl,
  }) async {
    final id = await _client.rpc(
      'submit_commission_payment',
      params: {
        'p_amount': JodFormatter.round3(amount),
        'p_payment_method': paymentMethod,
        'p_receipt_url': receiptUrl,
      },
    ) as String;
    return id;
  }

  Future<void> adminProcessPayoutRequest({
    required String requestId,
    required String status,
    String? bankReference,
    String? notes,
  }) async {
    await _client.rpc(
      'admin_process_payout_request',
      params: {
        'p_request_id': requestId,
        'p_status': status,
        'p_bank_reference': bankReference,
        'p_notes': notes,
      },
    );
  }

  Future<void> adminVerifyCommissionPayment({
    required String paymentId,
    required String status,
    String? notes,
  }) async {
    await _client.rpc(
      'admin_verify_commission_payment',
      params: {
        'p_payment_id': paymentId,
        'p_status': status,
        'p_notes': notes,
      },
    );
  }

  Future<String> fetchCommissionPaymentStatus(String paymentId) async {
    final res = await _client
        .from('commission_payments')
        .select('status')
        .eq('id', paymentId)
        .maybeSingle();
    final st = res?['status']?.toString() ?? 'pending';
    if (st == 'rejected') return 'failed';
    return st;
  }

  Future<void> cancelUnpaidCommissionPayment(String paymentId) async {
    await _client.rpc(
      'cancel_unpaid_commission_payment',
      params: {'p_payment_id': paymentId},
    );
  }

  // ---- Customer 5-Min Cancellation & Wholesaler Cancel / Replacement ----

  Future<void> cancelOrderWithin5Min(String orderId) async {
    await _client.rpc(
      'cancel_order_within_5_min',
      params: {'p_order_id': orderId},
    );
    await triggerVisaRefundBestEffort(orderId);
  }

  Future<void> triggerVisaRefundBestEffort(String orderId) async {
    try {
      await _client.functions.invoke(
        'refund-payment',
        body: {'order_id': orderId},
      );
    } catch (_) {
      // Edge Function optional if not yet deployed — DB already marks paid card orders refunded
    }
  }

  Future<void> wholesalerCancelSubOrder({
    required String subOrderId,
    required String reason,
    String? parentOrderId,
  }) async {
    await _client.rpc(
      'wholesaler_cancel_sub_order',
      params: {
        'p_sub_order_id': subOrderId,
        'p_reason': reason,
      },
    );
    if (parentOrderId != null && parentOrderId.isNotEmpty) {
      await triggerVisaRefundBestEffort(parentOrderId);
    }
  }

  // ---- Delivery Driver Live GPS Tracking ----

  Future<void> driverPickupOrder({
    required String orderId,
    double? lat,
    double? lng,
  }) async {
    await _client.rpc(
      'driver_pickup_order',
      params: {
        'p_order_id': orderId,
        'p_lat': lat,
        'p_lng': lng,
      },
    );
  }

  Future<void> driverUpdateLocation({
    required String orderId,
    required double lat,
    required double lng,
  }) async {
    await _client.rpc(
      'driver_update_location',
      params: {
        'p_order_id': orderId,
        'p_lat': lat,
        'p_lng': lng,
      },
    );
  }

  Future<void> driverMarkDelivered(String orderId) async {
    await _client.rpc(
      'driver_mark_delivered',
      params: {'p_order_id': orderId},
    );
  }

  // ---- Driver Assignment Invitations (Invite -> Accept / Reject) ----

  Future<List<DriverInvitationModel>> fetchDriverInvitations() async {
    final res = await _client
        .from('driver_invitations')
        .select(
            '*, profiles!driver_invitations_driver_id_fkey(full_name, phone)')
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => DriverInvitationModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<String> inviteDriverToOrder({
    required String orderId,
    required String driverId,
    String? note,
    String? subOrderId,
  }) async {
    final id = await _client.rpc(
      'invite_driver_to_order',
      params: {
        'p_order_id': orderId,
        'p_driver_id': driverId,
        'p_note': note,
        'p_sub_order_id': subOrderId,
      },
    ) as String;
    return id;
  }

  Future<void> driverRespondInvitation({
    required String invitationId,
    required bool accept,
    double? lat,
    double? lng,
  }) async {
    await _client.rpc(
      'driver_respond_invitation',
      params: {
        'p_invitation_id': invitationId,
        'p_accept': accept,
        'p_lat': lat,
        'p_lng': lng,
      },
    );
  }

  RealtimeChannel subscribeToDriverInvitations({
    required String userId,
    required VoidCallback onInvitationsChanged,
  }) {
    final channel = _client.channel('driver-invites-$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'driver_invitations',
          callback: (_) => onInvitationsChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'wholesaler_drivers',
          callback: (_) => onInvitationsChanged(),
        )
        .subscribe();
    return channel;
  }

  // ---- Company Private Fleet Drivers (Wholesaler -> Driver Membership Invite) ----

  Future<List<CompanyDriverLinkModel>> fetchCompanyDriverLinks() async {
    final res = await _client
        .from('wholesaler_drivers')
        .select()
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => CompanyDriverLinkModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<String> wholesalerInviteCompanyDriver(String identifier) async {
    final id = await _client.rpc(
      'wholesaler_invite_company_driver',
      params: {'p_identifier': identifier.trim()},
    ) as String;
    return id;
  }

  Future<void> driverRespondCompanyInvite({
    required String linkId,
    required bool accept,
  }) async {
    await _client.rpc(
      'driver_respond_company_invite',
      params: {
        'p_link_id': linkId,
        'p_accept': accept,
      },
    );
  }

  // ---- Document & Cheque Verification (Optional Gemini Vision Edge Function + DB Save) ----

  Future<Map<String, dynamic>?> verifyDocumentViaAi({
    required String docType, // 'commercial_registry' | 'cheque'
    required Uint8List bytes,
    String? expectedBank,
    DateTime? expectedDueDate,
  }) async {
    try {
      final mime = SecurityValidator.detectImageMimeType(bytes);
      final dueStr = expectedDueDate != null
          ? '${expectedDueDate.year.toString().padLeft(4, '0')}-${expectedDueDate.month.toString().padLeft(2, '0')}-${expectedDueDate.day.toString().padLeft(2, '0')}'
          : null;
      final res = await _client.functions.invoke(
        'verify-document-ai',
        body: {
          'doc_type': docType,
          'image_base64': base64Encode(bytes),
          'mime_type': mime,
          'expected_bank': expectedBank,
          'expected_due_date': dueStr,
        },
      );
      if (res.status == 200 && res.data is Map<String, dynamic>) {
        final map = res.data as Map<String, dynamic>;
        if (map['ai_enabled'] == true) return map;
      }
    } catch (_) {
      // Optional AI Edge Function — gracefully falls back to on-device forensics
    }
    return null;
  }

  Future<void> saveOrderChequeVerification({
    required String orderId,
    required String status,
    required int score,
    required String notes,
  }) async {
    try {
      await _client.rpc(
        'save_order_cheque_verification',
        params: {
          'p_order_id': orderId,
          'p_status': status,
          'p_score': score,
          'p_notes': notes,
        },
      );
    } catch (_) {}
  }

  Future<void> wholesalerOfferReplacement({
    required String subOrderId,
    required String replacementProductId,
    String? note,
  }) async {
    await _client.rpc(
      'wholesaler_offer_replacement',
      params: {
        'p_sub_order_id': subOrderId,
        'p_replacement_product_id': replacementProductId,
        'p_note': note,
      },
    );
  }

  Future<void> retailerRespondReplacement({
    required String subOrderId,
    required bool accept,
  }) async {
    await _client.rpc(
      'retailer_respond_replacement',
      params: {
        'p_sub_order_id': subOrderId,
        'p_accept': accept,
      },
    );
  }

  // ---- Subscriptions (Activated ONLY after verified payment) ----

  Future<List<UserSubscriptionModel>> fetchSubscriptions(
      {String? userId}) async {
    var query = _client
        .from('user_subscriptions')
        .select('*, profiles!user_subscriptions_user_id_fkey(business_name, full_name)');
    if (userId != null) {
      query = query.eq('user_id', userId);
    }
    final res = await query.order('created_at', ascending: false);
    return (res as List)
        .map((e) => UserSubscriptionModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<String> createSubscriptionCheckout({
    required String planCode,
    required String billingCycle,
    required String paymentMethod,
    String? receiptUrl,
  }) async {
    final id = await _client.rpc(
      'create_subscription_checkout',
      params: {
        'p_plan_code': planCode,
        'p_billing_cycle': billingCycle,
        'p_payment_method': paymentMethod,
        'p_receipt_url': receiptUrl,
      },
    ) as String;
    return id;
  }

  Future<String> fetchSubscriptionPaymentStatus(String subId) async {
    final res = await _client
        .from('user_subscriptions')
        .select('payment_status, status')
        .eq('id', subId)
        .maybeSingle();
    if (res == null) return 'pending';
    if (res['payment_status'] == 'paid' || res['status'] == 'active') {
      return 'paid';
    }
    if (res['payment_status'] == 'failed' || res['status'] == 'cancelled') {
      return 'failed';
    }
    return 'pending';
  }

  Future<void> cancelUnpaidSubscription(String subId) async {
    await _client.rpc(
      'cancel_unpaid_subscription',
      params: {'p_sub_id': subId},
    );
  }

  Future<void> adminActivateSubscription({
    required String subId,
    required bool approve,
  }) async {
    await _client.rpc(
      'admin_activate_subscription',
      params: {
        'p_sub_id': subId,
        'p_approve': approve,
      },
    );
  }

  // ---- App Settings, Notifications (Realtime), Targeted Discounts & User Control ----

  Future<AppSettingsModel> fetchAppSettings() async {
    final res = await _client
        .from('app_settings')
        .select()
        .eq('id', 1)
        .maybeSingle();
    if (res == null) return const AppSettingsModel();
    return AppSettingsModel.fromJson(res);
  }

  Future<void> adminUpdateAppSettings(AppSettingsModel s) async {
    await _client.rpc(
      'admin_update_app_settings',
      params: {
        'p_maintenance_mode': s.maintenanceMode,
        'p_announcement_enabled': s.announcementEnabled,
        'p_announcement_banner': s.announcementBanner,
        'p_default_commission_rate': s.defaultCommissionRate,
        'p_cod_max_amount': s.codMaxAmount,
        'p_shipping_amman': s.shippingAmman,
        'p_shipping_governorates': s.shippingGovernorates,
        'p_allow_new_registrations': s.allowNewRegistrations,
        'p_ads_banner_enabled': s.adsBannerEnabled,
      },
    );
  }

  // ---- Ad Banners (Image & Video Carousel) ----

  Future<List<AdBannerModel>> fetchAdBanners() async {
    final res = await _client
        .from('ad_banners')
        .select()
        .order('sort_order', ascending: true)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => AdBannerModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<String> adminCreateAdBanner({
    required String title,
    required String mediaType,
    required String mediaUrl,
    String? linkUrl,
    int durationSeconds = 10,
    bool isActive = true,
  }) async {
    final id = await _client.rpc(
      'admin_create_ad_banner',
      params: {
        'p_title': title,
        'p_media_type': mediaType,
        'p_media_url': mediaUrl,
        'p_link_url': linkUrl,
        'p_duration_seconds': durationSeconds,
        'p_is_active': isActive,
      },
    ) as String;
    return id;
  }

  Future<void> adminToggleAdBanner(String adId, bool isActive) async {
    await _client.rpc(
      'admin_toggle_ad_banner',
      params: {
        'p_ad_id': adId,
        'p_is_active': isActive,
      },
    );
  }

  Future<void> adminDeleteAdBanner(String adId) async {
    await _client.rpc(
      'admin_delete_ad_banner',
      params: {'p_ad_id': adId},
    );
  }

  RealtimeChannel subscribeToUserOrders({
    required String userId,
    required VoidCallback onOrdersChanged,
  }) {
    final channel = _client.channel('user-orders-$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'retailer_id',
            value: userId,
          ),
          callback: (_) => onOrdersChanged(),
        )
        .subscribe();
    return channel;
  }

  Future<void> adminManageUser({
    required String userId,
    String? role,
    bool? isVerified,
    bool? isSuspended,
  }) async {
    await _client.rpc(
      'admin_manage_user',
      params: {
        'p_user_id': userId,
        'p_role': role,
        'p_is_verified': isVerified,
        'p_is_suspended': isSuspended,
      },
    );
  }

  Future<List<AppNotificationModel>> fetchNotifications(String userId) async {
    final res = await _client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(60);
    return (res as List)
        .map((e) => AppNotificationModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  RealtimeChannel subscribeToUserNotifications({
    required String userId,
    required void Function(AppNotificationModel notification) onNewNotification,
  }) {
    final channel = _client.channel('user-notifs-$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isNotEmpty) {
              onNewNotification(AppNotificationModel.fromJson(record));
            }
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  Future<void> markAllNotificationsRead(String userId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<void> deleteNotification(String notificationId) async {
    await _client.from('notifications').delete().eq('id', notificationId);
  }

  Future<void> deleteAllNotifications(String userId) async {
    await _client.from('notifications').delete().eq('user_id', userId);
  }

  Future<int> adminSendTargetedNotification({
    required String title,
    required String body,
    String type = 'general',
    String? couponCode,
    String? targetRole,
    String? targetCity,
    List<String>? targetUserIds,
    DateTime? registeredFrom,
    DateTime? registeredTo,
  }) async {
    String? fmtDate(DateTime? d) => d == null
        ? null
        : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    // Try push Edge Function first (handles both DB insert + external OneSignal phone push if configured)
    try {
      final res = await _client.functions.invoke(
        'send-push-notification',
        body: {
          'title': title,
          'body': body,
          'type': type,
          'coupon_code': couponCode,
          'target_role': targetRole,
          'target_city': targetCity,
          'target_user_ids':
              (targetUserIds != null && targetUserIds.isNotEmpty)
                  ? targetUserIds
                  : null,
          'registered_from': fmtDate(registeredFrom),
          'registered_to': fmtDate(registeredTo),
        },
      );
      if (res.status == 200 && res.data is Map<String, dynamic>) {
        return ((res.data as Map<String, dynamic>)['sent_count'] as num?)
                ?.toInt() ??
            0;
      }
    } catch (_) {
      // Fallback to direct Postgres RPC if Edge Function isn't deployed yet
    }

    final count = await _client.rpc(
      'admin_send_targeted_notification',
      params: {
        'p_title': title,
        'p_body': body,
        'p_type': type,
        'p_coupon_code': couponCode,
        'p_target_role': targetRole,
        'p_target_city': targetCity,
        'p_target_user_ids':
            (targetUserIds != null && targetUserIds.isNotEmpty)
                ? targetUserIds
                : null,
        'p_registered_from': fmtDate(registeredFrom),
        'p_registered_to': fmtDate(registeredTo),
      },
    );
    return (count as num?)?.toInt() ?? 0;
  }

  Future<List<DiscountCouponModel>> fetchDiscountCoupons() async {
    final res = await _client
        .from('discount_coupons')
        .select()
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => DiscountCouponModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> adminCreateDiscountCoupon({
    required String code,
    required String title,
    required String discountType,
    required double discountValue,
    double minOrderAmount = 0.000,
    int? maxUses,
    String? targetRole,
    String? targetCity,
    String? targetCategoryId,
    List<String>? targetUserIds,
    DateTime? registeredFrom,
    DateTime? registeredTo,
    DateTime? expiresAt,
    bool notifyUsers = true,
  }) async {
    String? fmtDate(DateTime? d) => d == null
        ? null
        : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final res = await _client.rpc(
      'admin_create_discount_coupon',
      params: {
        'p_code': code.trim().toUpperCase(),
        'p_title': title.trim(),
        'p_discount_type': discountType,
        'p_discount_value': JodFormatter.round3(discountValue),
        'p_min_order_amount': JodFormatter.round3(minOrderAmount),
        'p_max_uses': maxUses,
        'p_target_role': targetRole,
        'p_target_city': targetCity,
        'p_target_category_id': targetCategoryId,
        'p_target_user_ids':
            (targetUserIds != null && targetUserIds.isNotEmpty)
                ? targetUserIds
                : null,
        'p_registered_from': fmtDate(registeredFrom),
        'p_registered_to': fmtDate(registeredTo),
        'p_expires_at': expiresAt?.toUtc().toIso8601String(),
        'p_notify_users': notifyUsers,
      },
    );
    if (res is Map<String, dynamic>) return res;
    return {'notified_count': 0};
  }

  Future<void> adminToggleCoupon(String couponId, bool isActive) async {
    await _client.rpc(
      'admin_toggle_coupon',
      params: {
        'p_coupon_id': couponId,
        'p_is_active': isActive,
      },
    );
  }

  Future<void> adminDeleteCoupon(String couponId) async {
    await _client.rpc(
      'admin_delete_coupon',
      params: {'p_coupon_id': couponId},
    );
  }

  Future<Map<String, dynamic>> validateDiscountCoupon({
    required String code,
    required double subtotal,
    List<String>? categoryIds,
  }) async {
    final res = await _client.rpc(
      'validate_discount_coupon',
      params: {
        'p_code': code.trim().toUpperCase(),
        'p_subtotal': JodFormatter.round3(subtotal),
        'p_category_ids':
            (categoryIds != null && categoryIds.isNotEmpty) ? categoryIds : null,
      },
    );
    if (res is Map<String, dynamic>) return res;
    return {'valid': false, 'message': 'كود الخصم غير صالح.'};
  }

  Future<void> updateSubOrderStatus(String subOrderId, String status) async {
    await _client
        .from('sub_orders')
        .update({'status': status})
        .eq('id', subOrderId);
  }

  Future<void> updateMasterOrderStatus(String orderId, String status) async {
    await _client.from('orders').update({'status': status}).eq('id', orderId);
  }

  Future<void> confirmOrderPayment(String orderId) async {
    await _client.from('orders').update({
      'payment_status': 'paid',
      'paid_at': DateTime.now().toUtc().toIso8601String(),
      'status': 'processing',
    }).eq('id', orderId);
  }

  /// Calls the `create-payment` Supabase Edge Function to generate a PayTabs Jordan (MEPS)
  /// Hosted Payment Page URL for orders, commission settlements, or subscriptions.
  Future<String> createMepsPaymentSession(
    String referenceId, {
    String paymentType = 'order',
  }) async {
    try {
      final res = await _client.functions.invoke(
        'create-payment',
        body: {
          'payment_type': paymentType,
          'reference_id': referenceId,
          if (paymentType == 'order') 'order_id': referenceId,
        },
      );

      final data = res.data;
      if (res.status != 200 || data is! Map<String, dynamic>) {
        final serverMsg =
            data is Map<String, dynamic> ? data['error']?.toString() : null;
        throw Exception(
          serverMsg ??
              'MEPS_HTTP_${res.status}: Failed to initialize payment gateway.',
        );
      }

      final redirectUrl = data['redirect_url']?.toString();
      if (!SecurityValidator.isSafeHttpsUrl(redirectUrl)) {
        throw Exception('Invalid payment redirect URL returned from gateway.');
      }
      return redirectUrl!;
    } on FunctionException catch (e) {
      String? serverMsg;
      if (e.details is Map<String, dynamic>) {
        serverMsg = (e.details as Map<String, dynamic>)['error']?.toString() ??
            (e.details as Map<String, dynamic>)['message']?.toString();
      } else if (e.details != null) {
        serverMsg = e.details.toString();
      }
      throw Exception(
        'MEPS_HTTP_${e.status}: ${serverMsg ?? e.reasonPhrase ?? "Edge Function error"}',
      );
    }
  }
}
