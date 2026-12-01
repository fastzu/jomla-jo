import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/supabase_config.dart';
import '../core/utils/jod_formatter.dart';
import '../models/cart_item.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/profile.dart';
import '../services/supabase_service.dart';

class AppState extends ChangeNotifier {
  static const String _cartStorageKey = 'jomla_jo_cart_v2';

  final SupabaseService _supabase = SupabaseService();

  bool _isLoading = false;
  String? _statusMessage;

  // Authenticated User Profile
  UserProfile? _currentProfile;

  // Live Supabase Catalog & Data
  List<UserProfile> _profiles = [];
  List<CategoryModel> _categories = [];
  List<ProductModel> _products = [];
  List<MasterOrderModel> _orders = [];
  List<SubOrderModel> _wholesalerSubOrders = [];

  // Storefront filters
  String _selectedGovernorate = 'عمّان';
  String _searchQuery = '';
  String? _selectedCategoryId;
  String? _selectedWholesalerId;

  // Smart Multi-Vendor Cart (productId -> CartItemModel)
  final Map<String, CartItemModel> _cart = {};

  // Getters
  bool get isLoading => _isLoading;
  String? get statusMessage => _statusMessage;
  UserProfile? get currentProfile => _currentProfile;

  /// GOLDEN RULE: Prices and Add-to-Cart are hidden unless logged in AND verified.
  bool get canViewPrices =>
      _currentProfile != null && _currentProfile!.isVerified;

  bool get isLoggedIn => _currentProfile != null;
  bool get isPendingVerification =>
      _currentProfile != null && !_currentProfile!.isVerified;
  bool get isWholesaler => _currentProfile?.isWholesaler == true;
  bool get isAdmin => _currentProfile?.isAdmin == true;

  String get selectedGovernorate => _selectedGovernorate;
  String get searchQuery => _searchQuery;
  String? get selectedCategoryId => _selectedCategoryId;
  String? get selectedWholesalerId => _selectedWholesalerId;

  List<CategoryModel> get categories => List.unmodifiable(_categories);
  List<ProductModel> get allProducts => List.unmodifiable(_products);
  List<UserProfile> get allProfiles => List.unmodifiable(_profiles);
  List<MasterOrderModel> get orders => List.unmodifiable(_orders);

  List<UserProfile> get verifiedWholesalers => _profiles
      .where((p) => p.role == 'wholesaler' && p.isVerified)
      .toList();

  List<UserProfile> get pendingVerificationProfiles =>
      _profiles.where((p) => !p.isVerified && p.role != 'admin').toList();

  List<ProductModel> get newArrivals =>
      _products.where((p) => p.isNewArrival).toList();

  UserProfile? wholesalerById(String wholesalerId) {
    return _profiles.where((p) => p.id == wholesalerId).firstOrNull;
  }

  List<ProductModel> productsForWholesaler(String wholesalerId) {
    return _products.where((p) => p.wholesalerId == wholesalerId).toList();
  }

  List<ProductModel> get filteredProducts {
    return _products.where((p) {
      if (_selectedCategoryId != null && p.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_selectedWholesalerId != null &&
          p.wholesalerId != _selectedWholesalerId) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final matchesTitle = p.title.toLowerCase().contains(q);
        final matchesDesc = (p.description ?? '').toLowerCase().contains(q);
        final matchesMerchant =
            (p.wholesalerName ?? '').toLowerCase().contains(q);
        final matchesUnit = p.unitType.toLowerCase().contains(q);
        if (!matchesTitle && !matchesDesc && !matchesMerchant && !matchesUnit) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  // Cart getters
  List<CartItemModel> get cartItems => _cart.values.toList();
  int get cartItemCount =>
      _cart.values.fold<int>(0, (sum, item) => sum + item.quantity);
  int get cartDistinctCount => _cart.length;
  double get cartSubtotal => JodFormatter.round3(
      _cart.values.fold<double>(0.0, (sum, item) => sum + item.lineTotal));

  List<WholesalerCartGroup> get cartGroups {
    final grouped = <String, List<CartItemModel>>{};
    for (final item in _cart.values) {
      grouped.putIfAbsent(item.product.wholesalerId, () => []).add(item);
    }

    return grouped.entries.map((entry) {
      final wId = entry.key;
      final items = entry.value;
      final profile = wholesalerById(wId);
      final firstProd = items.first.product;
      return WholesalerCartGroup(
        wholesalerId: wId,
        wholesalerName:
            profile?.businessName ?? firstProd.wholesalerName ?? 'مستودع جملة',
        wholesalerCity: profile?.city ?? firstProd.wholesalerCity ?? 'عمّان',
        wholesalerWarehouse:
            profile?.addressDetails ?? firstProd.wholesalerWarehouse ?? '',
        minOrderAmount:
            profile?.minOrderAmount ?? firstProd.wholesalerMinOrder ?? 0.000,
        items: items,
      );
    }).toList();
  }

  bool get canProceedToCheckout =>
      cartGroups.isNotEmpty && cartGroups.every((g) => g.meetsMinimumOrder);

  /// Wholesaler-specific views
  List<ProductModel> get myWholesalerProducts {
    if (_currentProfile == null) return [];
    return _products
        .where((p) => p.wholesalerId == _currentProfile!.id)
        .toList();
  }

  List<SubOrderModel> get myWholesalerSubOrders {
    if (_currentProfile == null) return [];
    return _wholesalerSubOrders;
  }

  List<MasterOrderModel> get myRetailerOrders {
    if (_currentProfile == null) return [];
    if (_currentProfile!.isAdmin) return _orders;
    return _orders
        .where((o) => o.retailerId == _currentProfile!.id)
        .toList();
  }

  /// Initialization — 100% Live Supabase
  Future<void> initialize() async {
    _isLoading = true;
    _statusMessage = null;
    notifyListeners();

    if (!SupabaseConfig.isConfigured) {
      _statusMessage =
          'لم يتم تمرير متغيرات البيئة SUPABASE_URL و SUPABASE_ANON_KEY عند التشغيل.';
      _isLoading = false;
      notifyListeners();
      return;
    }

    try {
      await _loadLiveSupabaseData();
      final prefs = await SharedPreferences.getInstance();
      await _restoreCartFromPrefs(prefs);
    } catch (e) {
      debugPrint('Supabase init/fetch error: $e');
      _statusMessage = 'تعذر تحميل البيانات من الخادم. تأكد من الاتصال بالإنترنت.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadLiveSupabaseData() async {
    final fetchedCats = await _supabase.fetchCategories();
    final fetchedProds = await _supabase.fetchProducts();
    final fetchedWholesalers = await _supabase.fetchVerifiedWholesalers();

    _categories = fetchedCats;
    _products = fetchedProds;
    _profiles = fetchedWholesalers;

    final authUser = _supabase.currentAuthUser;
    if (authUser != null) {
      _currentProfile = await _supabase.fetchProfile(authUser.id);
      if (_currentProfile?.isAdmin == true) {
        _profiles = await _supabase.fetchAllProfiles();
        _orders = await _supabase.fetchOrders();
      } else if (_currentProfile?.isWholesaler == true) {
        _wholesalerSubOrders =
            await _supabase.fetchWholesalerSubOrders(_currentProfile!.id);
        _orders = await _supabase.fetchOrders();
      } else if (_currentProfile != null) {
        _orders = await _supabase.fetchOrders();
        _wholesalerSubOrders = [];
      }
    } else {
      _currentProfile = null;
      _orders = [];
      _wholesalerSubOrders = [];
    }
  }

  // Filters
  void setGovernorate(String city) {
    _selectedGovernorate = city;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void selectCategory(String? categoryId) {
    _selectedCategoryId =
        _selectedCategoryId == categoryId ? null : categoryId;
    notifyListeners();
  }

  void selectWholesaler(String? wholesalerId) {
    _selectedWholesalerId =
        _selectedWholesalerId == wholesalerId ? null : wholesalerId;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategoryId = null;
    _selectedWholesalerId = null;
    notifyListeners();
  }

  // Auth & Onboarding
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final res = await _supabase.signIn(email: email, password: password);
      if (res.user == null) {
        return 'فشل تسجيل الدخول، تأكد من البريد الإلكتروني وكلمة المرور.';
      }
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      return 'بيانات الدخول غير صحيحة أو الحساب غير مفعّل.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> registerAndOnboard({
    required String email,
    required String password,
    required String role,
    required String fullName,
    required String phone,
    required String businessName,
    required String city,
    required String addressDetails,
    String? bio,
    double minOrderAmount = 0.000,
    Uint8List? licenseBytes,
    String? licenseFileName,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final safeRole = role == 'wholesaler' ? 'wholesaler' : 'retailer';
      final safeMinOrder = safeRole == 'wholesaler'
          ? JodFormatter.round3(minOrderAmount)
          : 0.000;

      // Pass full profile metadata to auth.users so the DB trigger `handle_new_user()`
      // inserts the row into `public.profiles` even when Email Confirmation is ON!
      final authRes = await _supabase.signUp(
        email: email,
        password: password,
        userMetadata: {
          'full_name': fullName,
          'phone': phone,
          'role': safeRole,
          'business_name': businessName,
          'city': city,
          'address_details': addressDetails,
          'bio': bio ?? '',
          'min_order_amount': safeMinOrder.toStringAsFixed(3),
        },
      );
      final user = authRes.user;
      if (user == null) {
        return 'لم يتم إنشاء الحساب. تحقق من صحة البريد الإلكتروني.';
      }

      // If Email Confirmation is ON in Supabase, session will be null until confirmed.
      // The DB trigger already inserted the profile row in `public.profiles`!
      if (authRes.session == null) {
        return 'EMAIL_CONFIRM_REQUIRED';
      }

      String? licenseStoragePath;
      if (licenseBytes != null && licenseFileName != null) {
        licenseStoragePath = await _supabase.uploadBytes(
          bucket: 'licenses',
          fileName: licenseFileName,
          bytes: licenseBytes,
          isPublicBucket: false,
        );
      }

      // Ensure profile exists and has license_image_url saved
      final existing = await _supabase.fetchProfile(user.id);
      if (existing != null) {
        if (licenseStoragePath != null) {
          await _supabase.updateLicensePath(user.id, licenseStoragePath);
        }
        _currentProfile = await _supabase.fetchProfile(user.id);
      } else {
        final profile = UserProfile(
          id: user.id,
          fullName: fullName,
          phone: phone,
          role: safeRole,
          businessName: businessName,
          city: city,
          addressDetails: addressDetails,
          licenseImageUrl: licenseStoragePath,
          bio: bio,
          minOrderAmount: safeMinOrder,
          isVerified: false,
          createdAt: DateTime.now(),
        );
        _currentProfile = await _supabase.createProfile(profile);
      }

      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      debugPrint('Register error: $e');
      return 'تعذر حفظ بيانات الحساب: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> updateMyProfile({
    required String fullName,
    required String phone,
    required String businessName,
    required String city,
    String? addressDetails,
    String? bio,
    String? workingHours,
    double? minOrderAmount,
    Uint8List? logoBytes,
    String? logoFileName,
  }) async {
    if (_currentProfile == null) return 'يجب تسجيل الدخول أولاً.';
    _isLoading = true;
    notifyListeners();
    try {
      String? uploadedLogoUrl;
      if (logoBytes != null && logoFileName != null) {
        uploadedLogoUrl = await _supabase.uploadBytes(
          bucket: 'products',
          fileName: 'logo_$logoFileName',
          bytes: logoBytes,
          isPublicBucket: true,
        );
      }

      final updated = await _supabase.updateOwnProfile(
        userId: _currentProfile!.id,
        fullName: fullName,
        phone: phone,
        businessName: businessName,
        city: city,
        addressDetails: addressDetails,
        bio: bio,
        workingHours: workingHours,
        logoUrl: uploadedLogoUrl,
        minOrderAmount: minOrderAmount,
      );
      _currentProfile = updated;
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      debugPrint('Profile update error: $e');
      return 'تعذر تحديث بيانات البروفايل: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _supabase.signOut();
    _currentProfile = null;
    _orders = [];
    _wholesalerSubOrders = [];
    notifyListeners();
  }

  /// Apple App Store Guideline 5.1.1(v) — Permanent Self-Service Account Deletion.
  Future<String?> deleteMyAccount() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.deleteMyAccount();
      _currentProfile = null;
      _orders = [];
      _wholesalerSubOrders = [];
      clearCart();
      return null;
    } catch (e) {
      debugPrint('Delete account error: $e');
      return 'تعذر حذف الحساب. تأكد من تشغيل دالة delete_my_account في Supabase SQL Editor.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Resolves private signed URLs for licenses and CliQ receipts.
  Future<String?> resolveSignedDocumentUrl({
    required String bucket,
    required String? storedValue,
  }) {
    return _supabase.resolvePrivateFileUrl(
      bucket: bucket,
      storedValue: storedValue,
    );
  }

  // Cart Operations (strictly respecting MOQ)
  void addToCart(ProductModel product, {int? quantity}) {
    if (!canViewPrices) return;
    final step = product.moq > 0 ? product.moq : 1;
    final qtyToAdd = quantity ?? step;
    final existing = _cart[product.id];
    if (existing != null) {
      _cart[product.id] =
          existing.copyWith(quantity: existing.quantity + qtyToAdd);
    } else {
      _cart[product.id] = CartItemModel(
        product: product,
        quantity: qtyToAdd < step ? step : qtyToAdd,
      );
    }
    _persistCart();
    notifyListeners();
  }

  void incrementCartItem(String productId) {
    final existing = _cart[productId];
    if (existing == null) return;
    final step = existing.product.moq > 0 ? existing.product.moq : 1;
    _cart[productId] = existing.copyWith(quantity: existing.quantity + step);
    _persistCart();
    notifyListeners();
  }

  void decrementCartItem(String productId) {
    final existing = _cart[productId];
    if (existing == null) return;
    final step = existing.product.moq > 0 ? existing.product.moq : 1;
    final nextQty = existing.quantity - step;
    if (nextQty < step) {
      _cart.remove(productId);
    } else {
      _cart[productId] = existing.copyWith(quantity: nextQty);
    }
    _persistCart();
    notifyListeners();
  }

  void removeCartItem(String productId) {
    _cart.remove(productId);
    _persistCart();
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    _persistCart();
    notifyListeners();
  }

  Future<void> _persistCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _cart.values.map((e) => e.toStorageJson()).toList(),
      );
      await prefs.setString(_cartStorageKey, encoded);
    } catch (_) {}
  }

  Future<void> _restoreCartFromPrefs(SharedPreferences prefs) async {
    final raw = prefs.getString(_cartStorageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _cart.clear();
      for (final entry in decoded) {
        final map = entry as Map<String, dynamic>;
        final pid = map['product_id'] as String?;
        final qty = (map['quantity'] as num?)?.toInt() ?? 1;
        final product = _products.where((p) => p.id == pid).firstOrNull;
        if (product != null) {
          _cart[product.id] = CartItemModel(product: product, quantity: qty);
        }
      }
    } catch (_) {}
  }

  // Checkout & Split Order Creation
  Future<MasterOrderModel?> submitOrder({
    required String phone,
    required String city,
    required String address,
    required String deliveryMethod,
    required double shippingFee,
    required String paymentMethod,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    if (_currentProfile == null || !canProceedToCheckout) return null;
    _isLoading = true;
    notifyListeners();

    try {
      String? proofStoragePath;
      if (paymentMethod == 'cliq' &&
          receiptBytes != null &&
          receiptFileName != null) {
        proofStoragePath = await _supabase.uploadBytes(
          bucket: 'receipts',
          fileName: receiptFileName,
          bytes: receiptBytes,
          isPublicBucket: false,
        );
      }

      final created = await _supabase.placeSplitOrder(
        retailer: _currentProfile!.copyWith(phone: phone),
        groups: cartGroups,
        shippingFee: shippingFee,
        deliveryMethod: deliveryMethod,
        shippingCity: city,
        shippingAddress: address,
        paymentMethod: paymentMethod,
        paymentProofUrl: proofStoragePath,
      );
      _orders.insert(0, created);
      clearCart();
      return created;
    } catch (e) {
      debugPrint('Order submission error: $e');
      _statusMessage = 'حدث خطأ أثناء إنشاء الطلب. تحقق من الاتصال وصلاحيات الحساب.';
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Wholesaler Dashboard Actions
  Future<String?> addProduct({
    required String title,
    required String description,
    required String? categoryId,
    required String unitType,
    required int unitsPerPack,
    required double pricePerUnit,
    required int moq,
    required int stockQuantity,
    required bool isNewArrival,
    List<Uint8List> imageBytesList = const [],
    List<String> imageFileNames = const [],
    String? fallbackImageUrl,
  }) async {
    if (_currentProfile == null) return 'يجب تسجيل الدخول.';
    _isLoading = true;
    notifyListeners();

    try {
      final uploadedUrls = <String>[];
      for (int i = 0; i < imageBytesList.length; i++) {
        final url = await _supabase.uploadBytes(
          bucket: 'products',
          fileName: i < imageFileNames.length
              ? imageFileNames[i]
              : 'product_$i.jpg',
          bytes: imageBytesList[i],
          isPublicBucket: true,
        );
        uploadedUrls.add(url);
      }
      if (uploadedUrls.isEmpty &&
          fallbackImageUrl != null &&
          fallbackImageUrl.isNotEmpty) {
        uploadedUrls.add(fallbackImageUrl);
      }

      final newProd = ProductModel(
        id: '',
        wholesalerId: _currentProfile!.id,
        categoryId: categoryId,
        title: title,
        description: description,
        images: uploadedUrls,
        unitType: unitType,
        unitsPerPack: unitsPerPack,
        pricePerUnit: JodFormatter.round3(pricePerUnit),
        moq: moq,
        stockQuantity: stockQuantity,
        isNewArrival: isNewArrival,
        createdAt: DateTime.now(),
      );

      final saved = await _supabase.createProduct(newProd);
      _products.insert(0, saved);
      return null;
    } catch (e) {
      debugPrint('Add product error: $e');
      return 'تعذر إضافة المنتج: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// One-click bulk import from Excel/CSV directly into the wholesaler's profile.
  Future<int> bulkImportProducts(List<ProductModel> products) async {
    if (_currentProfile == null || products.isEmpty) return 0;
    _isLoading = true;
    notifyListeners();
    try {
      final scoped = products
          .map((p) => ProductModel(
                id: '',
                wholesalerId: _currentProfile!.id,
                categoryId: p.categoryId,
                title: p.title,
                description: p.description,
                images: p.images,
                videoUrl: p.videoUrl,
                unitType: p.unitType,
                unitsPerPack: p.unitsPerPack,
                pricePerUnit: JodFormatter.round3(p.pricePerUnit),
                moq: p.moq < 1 ? 1 : p.moq,
                stockQuantity: p.stockQuantity < 0 ? 0 : p.stockQuantity,
                isNewArrival: p.isNewArrival,
                createdAt: DateTime.now(),
              ))
          .toList();

      final saved = await _supabase.bulkCreateProducts(scoped);
      _products.insertAll(0, saved);
      return saved.length;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> quickUpdateProduct({
    required String productId,
    required double pricePerUnit,
    required int stockQuantity,
  }) async {
    final rounded = JodFormatter.round3(pricePerUnit);
    await _supabase.quickUpdateProduct(
      productId: productId,
      pricePerUnit: rounded,
      stockQuantity: stockQuantity,
    );
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx != -1) {
      _products[idx] = _products[idx].copyWith(
        pricePerUnit: rounded,
        stockQuantity: stockQuantity,
      );
      if (_cart.containsKey(productId)) {
        _cart[productId] = _cart[productId]!.copyWith(product: _products[idx]);
      }
      notifyListeners();
    }
  }

  Future<void> deleteProduct(String productId) async {
    await _supabase.deleteProduct(productId);
    _products.removeWhere((p) => p.id == productId);
    _cart.remove(productId);
    notifyListeners();
  }

  Future<void> updateSubOrderStatus(String subOrderId, String newStatus) async {
    await _supabase.updateSubOrderStatus(subOrderId, newStatus);
    final wIdx = _wholesalerSubOrders.indexWhere((s) => s.id == subOrderId);
    if (wIdx != -1) {
      _wholesalerSubOrders[wIdx] =
          _wholesalerSubOrders[wIdx].copyWith(status: newStatus);
    }
    for (int i = 0; i < _orders.length; i++) {
      final subs = _orders[i].subOrders;
      final sIdx = subs.indexWhere((s) => s.id == subOrderId);
      if (sIdx != -1) {
        final updatedSubs = List<SubOrderModel>.from(subs);
        updatedSubs[sIdx] = updatedSubs[sIdx].copyWith(status: newStatus);
        _orders[i] = _orders[i].copyWith(subOrders: updatedSubs);
        break;
      }
    }
    notifyListeners();
  }

  // Super Admin Actions
  Future<void> approveProfile(String profileId) async {
    await _supabase.setProfileVerified(profileId, true);
    final idx = _profiles.indexWhere((p) => p.id == profileId);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(isVerified: true);
    }
    notifyListeners();
  }

  Future<void> rejectProfile(String profileId) async {
    await _supabase.setProfileVerified(profileId, false);
    final idx = _profiles.indexWhere((p) => p.id == profileId);
    if (idx != -1) {
      _profiles[idx] = _profiles[idx].copyWith(isVerified: false);
    }
    notifyListeners();
  }

  Future<void> updateMasterOrderStatus(String orderId, String status) async {
    await _supabase.updateMasterOrderStatus(orderId, status);
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx != -1) {
      _orders[idx] = _orders[idx].copyWith(status: status);
    }
    notifyListeners();
  }
}
