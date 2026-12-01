import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/jod_formatter.dart';
import '../models/cart_item.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/profile.dart';

class SupabaseService {
  SupabaseClient get _client => Supabase.instance.client;

  User? get currentAuthUser => _client.auth.currentUser;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return _client.auth.signInWithPassword(email: email, password: password);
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

  Future<List<ProductModel>> fetchProducts() async {
    final res = await _client
        .from('products')
        .select(
            '*, profiles!products_wholesaler_id_fkey(business_name, city, address_details, min_order_amount)')
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
        .toList();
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

  /// Uploads binary data to a user-scoped folder (`{userId}/...`) enforcing Storage RLS.
  /// Returns public URL for public buckets (`products`) or storage path for private buckets (`licenses`, `receipts`).
  Future<String> uploadBytes({
    required String bucket,
    required String fileName,
    required Uint8List bytes,
    required bool isPublicBucket,
    String contentType = 'image/jpeg',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw Exception('يجب تسجيل الدخول لرفع الملفات.');
    }
    final cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath =
        '$uid/${DateTime.now().millisecondsSinceEpoch}_$cleanName';

    await _client.storage.from(bucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );

    if (isPublicBucket) {
      return _client.storage.from(bucket).getPublicUrl(storagePath);
    }
    // For private buckets (licenses, receipts), store the private path and resolve via signed URL!
    return storagePath;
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

  /// Creates master order + splits into sub_orders (5% commission) + inserts order_items.
  Future<MasterOrderModel> placeSplitOrder({
    required UserProfile retailer,
    required List<WholesalerCartGroup> groups,
    required double shippingFee,
    required String deliveryMethod,
    required String shippingCity,
    required String shippingAddress,
    required String paymentMethod,
    String? paymentProofUrl,
  }) async {
    final goodsSubtotal = JodFormatter.round3(
      groups.fold<double>(0.0, (sum, g) => sum + g.subtotal),
    );
    final grandTotal = JodFormatter.round3(goodsSubtotal + shippingFee);
    final now = DateTime.now();
    final orderNumber =
        'ORD-${now.year}-${(1000 + (now.millisecondsSinceEpoch % 8999))}';

    final orderRes = await _client
        .from('orders')
        .insert({
          'order_number': orderNumber,
          'retailer_id': retailer.id,
          'total_amount': grandTotal,
          'shipping_fee': JodFormatter.round3(shippingFee),
          'delivery_method': deliveryMethod,
          'shipping_city': shippingCity,
          'shipping_address': shippingAddress,
          'payment_method': paymentMethod,
          'payment_proof_url': paymentProofUrl,
          'status': 'pending',
        })
        .select()
        .single();

    final orderId = orderRes['id'] as String;
    final createdSubOrders = <SubOrderModel>[];

    for (final group in groups) {
      final subtotal = JodFormatter.round3(group.subtotal);
      final commission = JodFormatter.calculateCommission(subtotal);
      final payout = JodFormatter.calculateNetPayout(subtotal);

      final subRes = await _client
          .from('sub_orders')
          .insert({
            'parent_order_id': orderId,
            'wholesaler_id': group.wholesalerId,
            'subtotal': subtotal,
            'commission_amount': commission,
            'wholesaler_payout': payout,
            'status': 'new',
          })
          .select()
          .single();

      final subOrderId = subRes['id'] as String;
      final createdItems = <OrderItemModel>[];

      for (final cartItem in group.items) {
        final itemRes = await _client
            .from('order_items')
            .insert({
              'sub_order_id': subOrderId,
              'product_id': cartItem.product.id,
              'quantity': cartItem.quantity,
              'unit_price': JodFormatter.round3(cartItem.product.pricePerUnit),
            })
            .select()
            .single();

        createdItems.add(OrderItemModel(
          id: itemRes['id'] as String,
          subOrderId: subOrderId,
          productId: cartItem.product.id,
          quantity: cartItem.quantity,
          unitPrice: JodFormatter.round3(cartItem.product.pricePerUnit),
          productTitle: cartItem.product.title,
          unitType: cartItem.product.unitType,
          unitsPerPack: cartItem.product.unitsPerPack,
          skuCode: cartItem.product.skuCode,
        ));
      }

      createdSubOrders.add(SubOrderModel(
        id: subOrderId,
        parentOrderId: orderId,
        wholesalerId: group.wholesalerId,
        subtotal: subtotal,
        commissionAmount: commission,
        wholesalerPayout: payout,
        status: 'new',
        createdAt: now,
        wholesalerName: group.wholesalerName,
        wholesalerCity: group.wholesalerCity,
        parentOrderNumber: orderNumber,
        deliveryMethod: deliveryMethod,
        shippingCity: shippingCity,
        retailerName: retailer.businessName,
        retailerPhone: retailer.phone,
        items: createdItems,
      ));
    }

    return MasterOrderModel(
      id: orderId,
      orderNumber: orderNumber,
      retailerId: retailer.id,
      totalAmount: grandTotal,
      shippingFee: JodFormatter.round3(shippingFee),
      deliveryMethod: deliveryMethod,
      shippingCity: shippingCity,
      shippingAddress: shippingAddress,
      paymentMethod: paymentMethod,
      paymentProofUrl: paymentProofUrl,
      status: 'pending',
      createdAt: now,
      retailerName: retailer.fullName,
      retailerBusinessName: retailer.businessName,
      retailerPhone: retailer.phone,
      subOrders: createdSubOrders,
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
          '*, orders(order_number, delivery_method, shipping_city), profiles!sub_orders_wholesaler_id_fkey(business_name, city, phone), order_items(*, products(title, unit_type, units_per_pack))',
        )
        .eq('wholesaler_id', wholesalerId)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => SubOrderModel.fromJson(e as Map<String, dynamic>))
        .toList();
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
}
