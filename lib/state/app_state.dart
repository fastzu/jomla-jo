import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/supabase_config.dart';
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
import '../services/live_activity_service.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';

class AppState extends ChangeNotifier {
  static const String _cartStorageKey = 'jomla_jo_cart_v2';

  final SupabaseService _supabase = SupabaseService();
  StreamSubscription<AuthState>? _authSub;
  RealtimeChannel? _notifChannel;
  RealtimeChannel? _ordersChannel;
  RealtimeChannel? _invitationsChannel;
  String? _subscribedNotifUserId;
  void Function(AppNotificationModel notification)? onIncomingNotification;

  bool _isLoading = false;
  bool _hasInitialized = false;
  String? _statusMessage;

  // Authenticated User Profile
  UserProfile? _currentProfile;

  // Live Supabase Catalog & Data
  List<UserProfile> _profiles = [];
  List<CategoryModel> _categories = [];
  List<ProductModel> _products = [];
  List<MasterOrderModel> _orders = [];
  List<SubOrderModel> _wholesalerSubOrders = [];
  List<PayoutRequestModel> _payoutRequests = [];
  List<CommissionPaymentModel> _commissionPayments = [];
  List<UserSubscriptionModel> _subscriptions = [];
  List<AppNotificationModel> _notifications = [];
  List<DiscountCouponModel> _discountCoupons = [];
  List<AdBannerModel> _adBanners = [];
  List<UserProfile> _drivers = [];
  List<DriverInvitationModel> _driverInvitations = [];
  List<CompanyDriverLinkModel> _companyDriverLinks = [];
  AppSettingsModel _appSettings = const AppSettingsModel();

  // Storefront filters
  String _selectedGovernorate = 'عمّان';
  String _searchQuery = '';
  String? _selectedCategoryId;
  String? _selectedWholesalerId;

  // Smart Multi-Vendor Cart (productId -> CartItemModel)
  final Map<String, CartItemModel> _cart = {};

  // Getters
  bool get isLoading => _isLoading;
  bool get isInitializing => !_hasInitialized;
  String? get statusMessage => _statusMessage;
  UserProfile? get currentProfile => _currentProfile;

  /// GOLDEN RULE: Prices and Add-to-Cart are hidden unless logged in AND verified.
  bool get canViewPrices =>
      _currentProfile != null && _currentProfile!.isVerified;

  bool get isLoggedIn =>
      _currentProfile != null ||
      (SupabaseConfig.isConfigured && _supabase.currentAuthUser != null);
  String? get currentAuthEmail =>
      SupabaseConfig.isConfigured ? _supabase.currentAuthUser?.email : null;
  bool get isPendingVerification =>
      isLoggedIn && (_currentProfile == null || !_currentProfile!.isVerified);
  bool get isWholesaler => _currentProfile?.isWholesaler == true;
  bool get isAdmin => _currentProfile?.isAdmin == true;
  bool get isDriver => _currentProfile?.isDriver == true;

  String get selectedGovernorate => _selectedGovernorate;
  String get searchQuery => _searchQuery;
  String? get selectedCategoryId => _selectedCategoryId;
  String? get selectedWholesalerId => _selectedWholesalerId;

  List<CategoryModel> get categories => List.unmodifiable(_categories);
  List<ProductModel> get allProducts => List.unmodifiable(_products);
  List<UserProfile> get allProfiles => List.unmodifiable(_profiles);
  List<MasterOrderModel> get orders => List.unmodifiable(_orders);
  List<PayoutRequestModel> get payoutRequests =>
      List.unmodifiable(_payoutRequests);
  List<CommissionPaymentModel> get commissionPayments =>
      List.unmodifiable(_commissionPayments);

  List<PayoutRequestModel> get pendingPayoutRequests => _payoutRequests
      .where((p) => p.status == 'pending' || p.status == 'processing')
      .toList();

  List<CommissionPaymentModel> get pendingCommissionPayments =>
      _commissionPayments.where((c) => c.status == 'pending').toList();

  List<UserSubscriptionModel> get subscriptions =>
      List.unmodifiable(_subscriptions);

  List<UserSubscriptionModel> get pendingSubscriptions =>
      _subscriptions.where((s) => s.status == 'pending').toList();

  List<AppNotificationModel> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  List<DiscountCouponModel> get discountCoupons =>
      List.unmodifiable(_discountCoupons);

  List<AdBannerModel> get allAdBanners => List.unmodifiable(_adBanners);

  List<AdBannerModel> get activeAdBanners =>
      _adBanners.where((a) => a.isActive).toList();

  List<UserProfile> get availableDrivers => List.unmodifiable(_drivers);

  List<DriverInvitationModel> get driverInvitations =>
      List.unmodifiable(_driverInvitations);

  List<DriverInvitationModel> get pendingDriverInvitationsForMe {
    final uid = _currentProfile?.id;
    if (uid == null) return [];
    return _driverInvitations
        .where((inv) =>
            inv.isPending && (isAdmin || inv.driverId == uid))
        .toList();
  }

  List<DriverInvitationModel> invitationsForOrder(String orderId) {
    return _driverInvitations.where((inv) => inv.orderId == orderId).toList();
  }

  /// Company-linked private drivers for the current wholesaler (or all for admin).
  List<CompanyDriverLinkModel> get myCompanyDrivers {
    final uid = _currentProfile?.id;
    if (uid == null) return [];
    if (isAdmin) return List.unmodifiable(_companyDriverLinks);
    return _companyDriverLinks
        .where((l) => l.wholesalerId == uid)
        .toList();
  }

  /// Pending invitations sent BY companies asking the logged-in user to join as their driver!
  List<CompanyDriverLinkModel> get pendingCompanyInvitesForMe {
    final uid = _currentProfile?.id;
    if (uid == null) return [];
    return _companyDriverLinks
        .where((l) => l.driverId == uid && l.isPending)
        .toList();
  }

  /// Accepted driver IDs belonging to the current wholesaler's private fleet.
  Set<String> get myAcceptedCompanyDriverIds {
    return myCompanyDrivers
        .where((l) => l.isAccepted)
        .map((l) => l.driverId)
        .toSet();
  }

  AppSettingsModel get appSettings => _appSettings;

  WalletSummary get myWalletSummary {
    final uid = _currentProfile?.id;
    final mySubs = isAdmin
        ? _orders.expand((o) => o.subOrders).toList()
        : _wholesalerSubOrders;
    final myPayouts = isAdmin
        ? _payoutRequests
        : _payoutRequests.where((p) => p.wholesalerId == uid).toList();
    final myComms = isAdmin
        ? _commissionPayments
        : _commissionPayments.where((c) => c.wholesalerId == uid).toList();
    return WalletSummary.compute(
      subOrders: mySubs,
      payouts: myPayouts,
      commissionPayments: myComms,
    );
  }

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
    if (_currentProfile!.isAdmin) {
      final byId = <String, SubOrderModel>{};
      for (final s in _wholesalerSubOrders) {
        byId[s.id] = s;
      }
      for (final o in _orders) {
        for (final s in o.subOrders) {
          byId[s.id] = s;
        }
      }
      final list = byId.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    }
    return _wholesalerSubOrders;
  }

  List<MasterOrderModel> get myRetailerOrders {
    if (_currentProfile == null) return [];
    if (_currentProfile!.isAdmin) return _orders;
    return _orders
        .where((o) => o.retailerId == _currentProfile!.id)
        .toList();
  }

  /// Delivery Driver queues: ready shipments + shipments assigned to this driver.
  List<MasterOrderModel> get driverAvailableOrders {
    return _orders
        .where(
          (o) =>
              o.deliveryMethod == 'delivery' &&
              (o.status == 'pending' || o.status == 'processing') &&
              (o.driverId == null || o.driverId!.isEmpty),
        )
        .toList();
  }

  List<MasterOrderModel> get driverActiveShipments {
    final uid = _currentProfile?.id;
    return _orders
        .where(
          (o) =>
              o.status == 'shipped' &&
              (isAdmin || (uid != null && o.driverId == uid)),
        )
        .toList();
  }

  List<MasterOrderModel> get driverCompletedShipments {
    final uid = _currentProfile?.id;
    return _orders
        .where(
          (o) =>
              o.status == 'delivered' &&
              (isAdmin || (uid != null && o.driverId == uid)),
        )
        .toList();
  }
  List<MasterOrderModel> get activeTrackedOrders {
    if (_currentProfile == null) return [];
    final mine = _orders
        .where(
          (o) =>
              o.retailerId == _currentProfile!.id &&
              o.isActiveForTracking &&
              !(o.paymentMethod == 'card' && o.paymentStatus != 'paid'),
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine;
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
      _hasInitialized = true;
      notifyListeners();
      return;
    }

    try {
      _authSub ??= _supabase.onAuthStateChange.listen((data) async {
        if (data.event == AuthChangeEvent.signedIn ||
            data.event == AuthChangeEvent.tokenRefreshed) {
          await _loadLiveSupabaseData();
          notifyListeners();
        } else if (data.event == AuthChangeEvent.signedOut) {
          _currentProfile = null;
          _orders = [];
          _wholesalerSubOrders = [];
          _payoutRequests = [];
          _commissionPayments = [];
          _subscriptions = [];
          _notifications = [];
          _discountCoupons = [];
          await _stopNotificationsSubscription();
          notifyListeners();
        }
      });
      await _loadLiveSupabaseData();
      final prefs = await SharedPreferences.getInstance();
      await _restoreCartFromPrefs(prefs);
    } catch (e) {
      debugPrint('Supabase init/fetch error: $e');
      _statusMessage = 'تعذر تحميل البيانات من الخادم. تأكد من الاتصال بالإنترنت.';
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<void> _loadLiveSupabaseData() async {
    // Run public catalog queries in parallel (cuts initial/refresh load time by ~5x)
    await Future.wait<void>([
      _supabase.fetchAppSettings().then((v) => _appSettings = v).catchError((e) {
        if (kDebugMode) debugPrint('fetchAppSettings error: $e');
        return _appSettings;
      }),
      _supabase.fetchAdBanners().then((v) => _adBanners = v).catchError((e) {
        if (kDebugMode) debugPrint('fetchAdBanners error: $e');
        return _adBanners;
      }),
      _supabase.fetchCategories().then((v) => _categories = v).catchError((e) {
        if (kDebugMode) debugPrint('fetchCategories error: $e');
        return _categories;
      }),
      _supabase.fetchProducts().then((v) => _products = v).catchError((e) {
        if (kDebugMode) debugPrint('fetchProducts error: $e');
        return _products;
      }),
      _supabase
          .fetchVerifiedWholesalers()
          .then((v) => _profiles = v)
          .catchError((e) {
        if (kDebugMode) debugPrint('fetchVerifiedWholesalers error: $e');
        return _profiles;
      }),
    ]);

    final authUser = _supabase.currentAuthUser;
    if (authUser != null) {
      try {
        _currentProfile = await _supabase.fetchProfile(authUser.id);
        // Auto-recover if user exists in auth.users without a public.profiles row
        if (_currentProfile == null) {
          final meta = authUser.userMetadata ?? const <String, dynamic>{};
          final fallbackRole =
              meta['role'] == 'wholesaler' ? 'wholesaler' : 'retailer';
          final recovered = UserProfile(
            id: authUser.id,
            fullName: (meta['full_name']?.toString().trim().isNotEmpty == true)
                ? meta['full_name'].toString()
                : (authUser.email?.split('@').first ?? 'مستخدم'),
            phone: (meta['phone']?.toString().trim().isNotEmpty == true)
                ? meta['phone'].toString()
                : '0790000000',
            role: fallbackRole,
            businessName:
                (meta['business_name']?.toString().trim().isNotEmpty == true)
                    ? meta['business_name'].toString()
                    : 'حساب تجاري',
            city: (meta['city']?.toString().trim().isNotEmpty == true)
                ? meta['city'].toString()
                : 'عمّان',
            addressDetails: meta['address_details']?.toString(),
            isVerified: false,
            createdAt: DateTime.now(),
          );
          _currentProfile = await _supabase.createProfile(recovered);
        }
      } catch (e) {
        if (kDebugMode) debugPrint('fetchProfile/recover error: $e');
      }

      if (_currentProfile?.isAdmin == true) {
        await Future.wait<void>([
          _supabase.fetchAllProfiles().then((v) => _profiles = v).catchError((e) {
            if (kDebugMode) debugPrint('fetchAllProfiles error: $e');
            return _profiles;
          }),
          _supabase.fetchOrders().then((v) {
            _orders = v;
            _wholesalerSubOrders = _orders.expand((o) => o.subOrders).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return v;
          }).catchError((e) {
            if (kDebugMode) debugPrint('fetchOrders (admin) error: $e');
            return _orders;
          }),
          _supabase
              .fetchPayoutRequests()
              .then((v) => _payoutRequests = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchPayoutRequests (admin) error: $e');
            return _payoutRequests;
          }),
          _supabase
              .fetchCommissionPayments()
              .then((v) => _commissionPayments = v)
              .catchError((e) {
            if (kDebugMode) {
              debugPrint('fetchCommissionPayments (admin) error: $e');
            }
            return _commissionPayments;
          }),
          _supabase
              .fetchSubscriptions()
              .then((v) => _subscriptions = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchSubscriptions (admin) error: $e');
            return _subscriptions;
          }),
          _supabase
              .fetchDiscountCoupons()
              .then((v) => _discountCoupons = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchDiscountCoupons (admin) error: $e');
            return _discountCoupons;
          }),
          _supabase
              .fetchNotifications(_currentProfile!.id)
              .then((v) => _notifications = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchNotifications error: $e');
            return _notifications;
          }),
          _supabase
              .fetchActiveDrivers()
              .then((v) => _drivers = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchActiveDrivers error: $e');
            return _drivers;
          }),
          _supabase
              .fetchDriverInvitations()
              .then((v) => _driverInvitations = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchDriverInvitations error: $e');
            return _driverInvitations;
          }),
          _supabase
              .fetchCompanyDriverLinks()
              .then((v) => _companyDriverLinks = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchCompanyDriverLinks error: $e');
            return _companyDriverLinks;
          }),
        ]);
      } else if (_currentProfile?.isWholesaler == true) {
        final uid = _currentProfile!.id;
        await Future.wait<void>([
          _supabase
              .fetchWholesalerSubOrders(uid)
              .then((v) => _wholesalerSubOrders = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchWholesalerSubOrders error: $e');
            return _wholesalerSubOrders;
          }),
          _supabase.fetchOrders().then((v) => _orders = v).catchError((e) {
            if (kDebugMode) debugPrint('fetchOrders (wholesaler) error: $e');
            return _orders;
          }),
          _supabase
              .fetchPayoutRequests(wholesalerId: uid)
              .then((v) => _payoutRequests = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchPayoutRequests error: $e');
            return _payoutRequests;
          }),
          _supabase
              .fetchCommissionPayments(wholesalerId: uid)
              .then((v) => _commissionPayments = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchCommissionPayments error: $e');
            return _commissionPayments;
          }),
          _supabase
              .fetchSubscriptions(userId: uid)
              .then((v) => _subscriptions = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchSubscriptions error: $e');
            return _subscriptions;
          }),
          _supabase
              .fetchNotifications(uid)
              .then((v) => _notifications = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchNotifications error: $e');
            return _notifications;
          }),
          _supabase
              .fetchActiveDrivers()
              .then((v) => _drivers = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchActiveDrivers error: $e');
            return _drivers;
          }),
          _supabase
              .fetchDriverInvitations()
              .then((v) => _driverInvitations = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchDriverInvitations error: $e');
            return _driverInvitations;
          }),
          _supabase
              .fetchCompanyDriverLinks()
              .then((v) => _companyDriverLinks = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchCompanyDriverLinks error: $e');
            return _companyDriverLinks;
          }),
        ]);
      } else if (_currentProfile != null) {
        final uid = _currentProfile!.id;
        await Future.wait<void>([
          _supabase.fetchOrders().then((v) => _orders = v).catchError((e) {
            if (kDebugMode) debugPrint('fetchOrders (retailer) error: $e');
            return _orders;
          }),
          _supabase
              .fetchSubscriptions(userId: uid)
              .then((v) => _subscriptions = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchSubscriptions (retailer) error: $e');
            return _subscriptions;
          }),
          _supabase
              .fetchNotifications(uid)
              .then((v) => _notifications = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchNotifications error: $e');
            return _notifications;
          }),
          if (_currentProfile!.isDriver)
            _supabase
                .fetchDriverInvitations()
                .then((v) => _driverInvitations = v)
                .catchError((e) {
              if (kDebugMode) debugPrint('fetchDriverInvitations error: $e');
              return _driverInvitations;
            }),
          _supabase
              .fetchCompanyDriverLinks()
              .then((v) => _companyDriverLinks = v)
              .catchError((e) {
            if (kDebugMode) debugPrint('fetchCompanyDriverLinks error: $e');
            return _companyDriverLinks;
          }),
        ]);
        _wholesalerSubOrders = [];
        _payoutRequests = [];
        _commissionPayments = [];
        if (!_currentProfile!.isDriver) {
          _drivers = [];
          _driverInvitations = [];
        }
      }
      if (_currentProfile != null) {
        await _ensureNotificationsSubscription(_currentProfile!.id);
        LiveActivityService.syncActiveOrder(
          activeTrackedOrders.isNotEmpty ? activeTrackedOrders.first : null,
        );
      }
    } else {
      _currentProfile = null;
      _orders = [];
      _wholesalerSubOrders = [];
      _payoutRequests = [];
      _commissionPayments = [];
      _subscriptions = [];
      _notifications = [];
      _discountCoupons = [];
      await _stopNotificationsSubscription();
      await LiveActivityService.endActivity();
    }
  }

  Future<void> _ensureNotificationsSubscription(String userId) async {
    if (_subscribedNotifUserId == userId && _notifChannel != null) return;
    await _stopNotificationsSubscription();
    await DeviceNotificationService.initialize();
    _subscribedNotifUserId = userId;
    _notifChannel = _supabase.subscribeToUserNotifications(
      userId: userId,
      onNewNotification: (notif) {
        if (!_notifications.any((n) => n.id == notif.id)) {
          _notifications.insert(0, notif);
          notifyListeners();
          // 1) Fire real Phone/OS notification in notification tray
          DeviceNotificationService.showPhoneNotification(
            title: notif.title,
            body: notif.body,
            payload: notif.couponCode,
          );
          // 2) Fire top in-app toast banner
          onIncomingNotification?.call(notif);
        }
      },
    );
    _ordersChannel = _supabase.subscribeToUserOrders(
      userId: userId,
      onOrdersChanged: () async {
        try {
          _orders = await _supabase.fetchOrders();
          if (_currentProfile?.isAdmin == true) {
            _wholesalerSubOrders = _orders.expand((o) => o.subOrders).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          } else if (_currentProfile?.isWholesaler == true) {
            _wholesalerSubOrders =
                await _supabase.fetchWholesalerSubOrders(_currentProfile!.id);
          }
          notifyListeners();
          await LiveActivityService.syncActiveOrder(
            activeTrackedOrders.isNotEmpty ? activeTrackedOrders.first : null,
          );
        } catch (e) {
          if (kDebugMode) debugPrint('Realtime orders refresh error: $e');
        }
      },
    );
    _invitationsChannel = _supabase.subscribeToDriverInvitations(
      userId: userId,
      onInvitationsChanged: () async {
        try {
          _driverInvitations = await _supabase.fetchDriverInvitations();
          _companyDriverLinks = await _supabase.fetchCompanyDriverLinks();
          _drivers = await _supabase.fetchActiveDrivers();
          _orders = await _supabase.fetchOrders();
          notifyListeners();
        } catch (e) {
          if (kDebugMode) debugPrint('Realtime invitations refresh error: $e');
        }
      },
    );
  }

  Future<void> _stopNotificationsSubscription() async {
    if (_notifChannel != null) {
      await _supabase.unsubscribeChannel(_notifChannel!);
      _notifChannel = null;
    }
    if (_ordersChannel != null) {
      await _supabase.unsubscribeChannel(_ordersChannel!);
      _ordersChannel = null;
    }
    if (_invitationsChannel != null) {
      await _supabase.unsubscribeChannel(_invitationsChannel!);
      _invitationsChannel = null;
    }
    _subscribedNotifUserId = null;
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
    if (!SupabaseConfig.isConfigured) {
      return 'التطبيق شغّال بدون ملف الإعدادات (.env.json). شغّل التطبيق بالأمر: flutter run --dart-define-from-file=.env.json';
    }
    _isLoading = true;
    notifyListeners();
    try {
      final res = await _supabase.signIn(email: email, password: password);
      if (res.user == null) {
        return 'فشل تسجيل الدخول، تأكد من البريد الإلكتروني وكلمة المرور.';
      }
    } catch (e) {
      if (kDebugMode) debugPrint('signIn auth error: $e');
      _isLoading = false;
      notifyListeners();
      return SecurityValidator.safeUserError(
        e,
        'تعذر تسجيل الدخول. تأكد من البريد الإلكتروني وكلمة المرور.',
      );
    }

    try {
      await _loadLiveSupabaseData();
    } catch (e) {
      if (kDebugMode) debugPrint('post-signIn load error: $e');
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
    return null;
  }

  Future<String?> signInWithGoogle() async {
    if (!SupabaseConfig.isConfigured) {
      return 'التطبيق شغّال بدون ملف الإعدادات (.env.json).';
    }
    try {
      await _supabase.signInWithGoogle();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('Google sign-in error: $e');
      return 'تعذر بدء تسجيل الدخول عبر Google. تأكد من تفعيل مزود Google في لوحة Supabase Authentication.';
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _stopNotificationsSubscription();
    super.dispose();
  }

  Future<({String? error, bool autoVerified, String? infoMessage})>
      registerAndOnboard({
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
    String? licenseQrPayload,
    DateTime? licenseExpiryDate,
    String? licenseNumber,
  }) async {
    if (!SupabaseConfig.isConfigured) {
      return (
        error:
            'التطبيق شغّال بدون ملف الإعدادات (.env.json). شغّل التطبيق بالأمر: flutter run --dart-define-from-file=.env.json',
        autoVerified: false,
        infoMessage: null,
      );
    }
    _isLoading = true;
    notifyListeners();
    try {
      final safeRole = role == 'wholesaler' ? 'wholesaler' : 'retailer';
      final safeMinOrder = safeRole == 'wholesaler'
          ? JodFormatter.round3(minOrderAmount)
          : 0.000;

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
        return (
          error: 'لم يتم إنشاء الحساب. تحقق من صحة البريد الإلكتروني.',
          autoVerified: false,
          infoMessage: null,
        );
      }

      if (authRes.session == null) {
        return (
          error: 'EMAIL_CONFIRM_REQUIRED',
          autoVerified: false,
          infoMessage: null,
        );
      }

      // Ensure profile exists before uploading/verifying license
      final existing = await _supabase.fetchProfile(user.id);
      if (existing == null) {
        final profile = UserProfile(
          id: user.id,
          fullName: fullName,
          phone: phone,
          role: safeRole,
          businessName: businessName,
          city: city,
          addressDetails: addressDetails,
          bio: bio,
          minOrderAmount: safeMinOrder,
          isVerified: false,
          createdAt: DateTime.now(),
        );
        await _supabase.createProfile(profile);
      }

      bool verifiedNow = false;
      String? verifyMessage;

      if (licenseBytes != null && licenseFileName != null) {
        final licenseStoragePath = await _supabase.uploadBytes(
          bucket: 'licenses',
          fileName: licenseFileName,
          bytes: licenseBytes,
          isPublicBucket: false,
        );

        final verifyRes = await _supabase.verifyLicenseAutomatically(
          licensePath: licenseStoragePath,
          qrPayload: licenseQrPayload,
          expiryDate: licenseExpiryDate,
          licenseNumber: licenseNumber,
        );

        verifiedNow = verifyRes['verified'] == true;
        verifyMessage = verifyRes['message']?.toString();
      }

      await _loadLiveSupabaseData();
      return (
        error: null,
        autoVerified: verifiedNow,
        infoMessage: verifyMessage,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Register error: $e');
      return (
        error: SecurityValidator.safeUserError(
          e,
          'تعذر حفظ بيانات الحساب أو رفع الرخصة. تأكد من تشغيل ملف supabase_production_setup.sql.',
        ),
        autoVerified: false,
        infoMessage: null,
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  /// Uploads a license photo & runs automatic QR + expiry verification for an already logged-in user.
  Future<({String? error, bool autoVerified, String? infoMessage})>
      uploadAndVerifyLicense({
    required Uint8List licenseBytes,
    required String licenseFileName,
    required String? licenseQrPayload,
    required DateTime? licenseExpiryDate,
    String? licenseNumber,
  }) async {
    if (_currentProfile == null) {
      return (
        error: 'يجب تسجيل الدخول أولاً.',
        autoVerified: false,
        infoMessage: null,
      );
    }
    _isLoading = true;
    notifyListeners();
    try {
      final storagePath = await _supabase.uploadBytes(
        bucket: 'licenses',
        fileName: licenseFileName,
        bytes: licenseBytes,
        isPublicBucket: false,
      );

      final verifyRes = await _supabase.verifyLicenseAutomatically(
        licensePath: storagePath,
        qrPayload: licenseQrPayload,
        expiryDate: licenseExpiryDate,
        licenseNumber: licenseNumber,
      );

      await _loadLiveSupabaseData();
      return (
        error: null,
        autoVerified: verifyRes['verified'] == true,
        infoMessage: verifyRes['message']?.toString(),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('License upload/verify error: $e');
      return (
        error: SecurityValidator.safeUserError(
          e,
          'تعذر رفع صورة الرخصة. تأكد من تشغيل ملف supabase_production_setup.sql في SQL Editor.',
        ),
        autoVerified: false,
        infoMessage: null,
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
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
      if (kDebugMode) debugPrint('Profile update error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تحديث بيانات البروفايل. يرجى المحاولة لاحقاً.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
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
      _hasInitialized = true;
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
    double? shippingLat,
    double? shippingLng,
    String? shippingMapsUrl,
    DateTime? chequeDueDate,
    String? chequeBankName,
    String? chequeNumber,
    String? chequeNotes,
    String? chequeVerificationStatus,
    int? chequeVerificationScore,
    String? chequeVerificationNotes,
  }) async {
    if (_isLoading || _currentProfile == null || !canProceedToCheckout) {
      return null;
    }
    _isLoading = true;
    _statusMessage = null;
    notifyListeners();

    try {
      String? proofStoragePath;
      if (paymentMethod == 'cliq') {
        if (receiptBytes == null || receiptFileName == null) {
          _statusMessage =
              'يرجى رفع صورة إيصال التحويل عبر كليك (CliQ) قبل إرسال الطلب.';
          return null;
        }
        proofStoragePath = await _supabase.uploadBytes(
          bucket: 'receipts',
          fileName: receiptFileName,
          bytes: receiptBytes,
          isPublicBucket: false,
        );
      } else if (paymentMethod == 'cheque' &&
          receiptBytes != null &&
          receiptFileName != null) {
        // Optional cheque photo uploaded safely to receipts bucket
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
        shippingLat: shippingLat,
        shippingLng: shippingLng,
        shippingMapsUrl: shippingMapsUrl,
        chequeDueDate: chequeDueDate,
        chequeBankName: chequeBankName,
        chequeNumber: chequeNumber,
        chequeNotes: chequeNotes,
      );

      if (paymentMethod == 'cheque' &&
          chequeVerificationStatus != null &&
          chequeVerificationScore != null) {
        await _supabase.saveOrderChequeVerification(
          orderId: created.id,
          status: chequeVerificationStatus,
          score: chequeVerificationScore,
          notes: chequeVerificationNotes ?? '',
        );
      }

      // For PayTabs MEPS card orders, do NOT clear the cart or confirm the order
      // until payment_status is verified as 'paid' by the payment webhook.
      if (paymentMethod != 'card') {
        _orders.insert(0, created);
        // Immediately mirror newly created sub-orders into Wholesaler/Admin dashboard
        for (final sub in created.subOrders.reversed) {
          if (_currentProfile!.isAdmin ||
              sub.wholesalerId == _currentProfile!.id) {
            if (!_wholesalerSubOrders.any((existing) => existing.id == sub.id)) {
              _wholesalerSubOrders.insert(0, sub);
            }
          }
        }
        clearCart();
        LiveActivityService.syncActiveOrder(
          activeTrackedOrders.isNotEmpty ? activeTrackedOrders.first : null,
        );
      }
      return created;
    } catch (e) {
      if (kDebugMode) debugPrint('Order submission error: $e');
      _statusMessage = SecurityValidator.safeUserError(
        e,
        'حدث خطأ أثناء إنشاء الطلب. تحقق من الاتصال وصلاحيات الحساب.',
      );
      return null;
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String?> createMepsPaymentUrl(
    String referenceId, {
    String paymentType = 'order',
  }) async {
    try {
      return await _supabase.createMepsPaymentSession(
        referenceId,
        paymentType: paymentType,
      );
    } catch (e) {
      final raw = e.toString().replaceFirst('Exception: ', '');
      if (kDebugMode) debugPrint('MEPS payment session error: $raw');

      if (raw.contains('MEPS_HTTP_401') ||
          raw.toLowerCase().contains('invalid jwt')) {
        _statusMessage =
            'خطأ صلاحية الجلسة (401): أعد تسجيل الدخول، أو أوقف "Verify JWT with legacy secret" في إعدادات create-payment ($raw).';
      } else if (raw.contains('Requested function was not found') ||
          raw.contains('NOT_FOUND')) {
        _statusMessage =
            'دالة create-payment غير منشورة بعد في Supabase Edge Functions ($raw).';
      } else if (raw.contains('MEPS_HTTP_404')) {
        _statusMessage =
            'دالة create-payment شغالة لكنها لم تجد السجل ($raw) — تأكد من تحديث كود create-payment في Supabase وتشغيل supabase_production_setup.sql.';
      } else if (raw.contains('Missing Edge Function secret') ||
          raw.contains('MEPS_PROFILE_ID') ||
          raw.contains('MEPS_SERVER_KEY')) {
        _statusMessage = 'خطأ في مفاتيح الدفع: $raw';
      } else if (raw.contains('PayTabs MEPS')) {
        _statusMessage =
            'بوابة PayTabs MEPS رفضت الطلب ($raw) — تحقق من صحة MEPS_PROFILE_ID و MEPS_SERVER_KEY لحساب الأردن.';
      } else {
        _statusMessage =
            'تعذر فتح بوابة الدفع PayTabs MEPS ولم يتم تأكيد العملية ($raw).';
      }
      notifyListeners();
      return null;
    }
  }

  Future<MasterOrderModel?> refreshOrderById(String orderId) async {
    try {
      final fresh = await _supabase.fetchOrderById(orderId);
      if (fresh != null) {
        final idx = _orders.indexWhere((o) => o.id == orderId);
        if (idx != -1) {
          _orders[idx] = fresh;
          notifyListeners();
        }
      }
      return fresh;
    } catch (e) {
      if (kDebugMode) debugPrint('refreshOrderById error: $e');
      return null;
    }
  }

  Future<void> cancelUnpaidOrder(String orderId) async {
    try {
      await _supabase.cancelUnpaidOrder(orderId);
      _orders.removeWhere((o) => o.id == orderId);
      notifyListeners();
    } catch (e) {
      if (kDebugMode) debugPrint('cancelUnpaidOrder error: $e');
    }
  }

  void markCardOrderPaidAndClearCart(MasterOrderModel paidOrder) {
    final idx = _orders.indexWhere((o) => o.id == paidOrder.id);
    if (idx == -1) {
      _orders.insert(0, paidOrder);
    } else {
      _orders[idx] = paidOrder;
    }
    for (final sub in paidOrder.subOrders.reversed) {
      if (_currentProfile?.isAdmin == true ||
          sub.wholesalerId == _currentProfile?.id) {
        if (!_wholesalerSubOrders.any((existing) => existing.id == sub.id)) {
          _wholesalerSubOrders.insert(0, sub);
        }
      }
    }
    clearCart();
    LiveActivityService.syncActiveOrder(
      activeTrackedOrders.isNotEmpty ? activeTrackedOrders.first : null,
    );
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
      if (kDebugMode) debugPrint('Add product error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر إضافة المنتج. تحقق من البيانات وصلاحيات المستودع.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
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
      _hasInitialized = true;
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
    await LiveActivityService.syncActiveOrder(
      activeTrackedOrders.isNotEmpty ? activeTrackedOrders.first : null,
    );
  }

  Future<void> confirmOrderPayment(String orderId) async {
    await _supabase.confirmOrderPayment(orderId);
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx != -1) {
      _orders[idx] = _orders[idx].copyWith(
        paymentStatus: 'paid',
        status: 'processing',
      );
    }
    notifyListeners();
  }

  // ---- Wallet Actions (Wholesaler Payouts, Commission Settlements & Admin Approval) ----

  Future<void> refreshWalletData() async {
    await _loadLiveSupabaseData();
    notifyListeners();
  }

  Future<String?> requestWholesalerPayout({
    required double amount,
    required String bankName,
    required String accountHolder,
    required String iban,
    String? cliqAlias,
  }) async {
    if (_currentProfile == null) return 'يجب تسجيل الدخول أولاً.';
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.requestWholesalerPayout(
        amount: amount,
        bankName: bankName,
        accountHolder: accountHolder,
        iban: iban,
        cliqAlias: cliqAlias,
      );
      _currentProfile = _currentProfile!.copyWith(
        bankName: bankName,
        bankAccountHolder: accountHolder,
        bankIban: iban.toUpperCase(),
        bankCliqAlias: cliqAlias,
      );
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('requestWholesalerPayout error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر إرسال طلب السحب البنكي. تأكد من الرصيد المتاح ومن تشغيل supabase_production_setup.sql.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String?> submitCommissionPayment({
    required double amount,
    required String paymentMethod,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    if (_currentProfile == null) return 'يجب تسجيل الدخول أولاً.';
    _isLoading = true;
    notifyListeners();
    try {
      String? receiptPath;
      if (paymentMethod == 'cliq') {
        if (receiptBytes == null || receiptFileName == null) {
          return 'يرجى إرفاق صورة إيصال التحويل عبر كليك (CliQ).';
        }
        receiptPath = await _supabase.uploadBytes(
          bucket: 'receipts',
          fileName: receiptFileName,
          bytes: receiptBytes,
          isPublicBucket: false,
        );
      }
      await _supabase.submitCommissionPayment(
        amount: amount,
        paymentMethod: paymentMethod,
        receiptUrl: receiptPath,
      );
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('submitCommissionPayment error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر إرسال سداد العمولة. تأكد من الإيصال ومن تشغيل supabase_production_setup.sql.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String?> adminProcessPayoutRequest({
    required String requestId,
    required String status,
    String? bankReference,
    String? notes,
  }) async {
    try {
      await _supabase.adminProcessPayoutRequest(
        requestId: requestId,
        status: status,
        bankReference: bankReference,
        notes: notes,
      );
      await _loadLiveSupabaseData();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminProcessPayoutRequest error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تحديث حالة طلب السحب البنكي.',
      );
    }
  }

  Future<String?> adminVerifyCommissionPayment({
    required String paymentId,
    required String status,
    String? notes,
  }) async {
    try {
      await _supabase.adminVerifyCommissionPayment(
        paymentId: paymentId,
        status: status,
        notes: notes,
      );
      await _loadLiveSupabaseData();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminVerifyCommissionPayment error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تحديث حالة سداد العمولة.',
      );
    }
  }

  /// Creates a Visa commission settlement + opens PayTabs MEPS URL;
  /// cancels draft automatically if MEPS gateway cannot be reached.
  Future<({String? paymentId, String? paymentUrl, String? error})>
      startVisaCommissionPayment(double amount) async {
    if (_currentProfile == null) {
      return (paymentId: null, paymentUrl: null, error: 'يجب تسجيل الدخول.');
    }
    _isLoading = true;
    notifyListeners();
    try {
      final paymentId = await _supabase.submitCommissionPayment(
        amount: amount,
        paymentMethod: 'card',
      );
      final url = await createMepsPaymentUrl(
        paymentId,
        paymentType: 'commission',
      );
      if (url == null) {
        await _supabase.cancelUnpaidCommissionPayment(paymentId);
        return (
          paymentId: null,
          paymentUrl: null,
          error: _statusMessage ??
              'تعذر فتح بوابة الدفع فيزا (PayTabs MEPS) ولم يتم تأكيد سداد العمولة.',
        );
      }
      return (paymentId: paymentId, paymentUrl: url, error: null);
    } catch (e) {
      if (kDebugMode) debugPrint('startVisaCommissionPayment error: $e');
      return (
        paymentId: null,
        paymentUrl: null,
        error: SecurityValidator.safeUserError(
          e,
          'تعذر بدء دفع العمولة بالفيزا.',
        ),
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String> pollCommissionPaymentStatus(String paymentId) async {
    final st = await _supabase.fetchCommissionPaymentStatus(paymentId);
    if (st == 'paid') {
      await _loadLiveSupabaseData();
      notifyListeners();
    }
    return st;
  }

  Future<void> cancelUnpaidCommissionPayment(String paymentId) async {
    try {
      await _supabase.cancelUnpaidCommissionPayment(paymentId);
      await _loadLiveSupabaseData();
      notifyListeners();
    } catch (_) {}
  }

  // ---- Customer 5-Min Cancel & Wholesaler Cancel / Replacement ----

  Future<String?> cancelOrderWithin5Min(String orderId) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.cancelOrderWithin5Min(orderId);
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('cancelOrderWithin5Min error: $e');
      return SecurityValidator.safeUserError(
        e,
        'انتهت مهلة الإلغاء (أول 5 دقائق) أو تم البدء بتجهيز الطلب بالفعل.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String?> wholesalerCancelSubOrder({
    required String subOrderId,
    required String reason,
    String? parentOrderId,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.wholesalerCancelSubOrder(
        subOrderId: subOrderId,
        reason: reason,
        parentOrderId: parentOrderId,
      );
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('wholesalerCancelSubOrder error: $e');
      return SecurityValidator.safeUserError(
        e,
        'انتهت مهلة الإلغاء للتاجر (أول 5 دقائق فقط) أو تم شحن الطلب بالفعل.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  // ---- Delivery Driver Live GPS Tracking Actions ----

  Future<String?> driverPickupOrder({
    required String orderId,
    double? lat,
    double? lng,
  }) async {
    try {
      await _supabase.driverPickupOrder(
        orderId: orderId,
        lat: lat,
        lng: lng,
      );
      final idx = _orders.indexWhere((o) => o.id == orderId);
      if (idx != -1 && _currentProfile != null) {
        _orders[idx] = _orders[idx].copyWith(
          status: 'shipped',
          driverId: _currentProfile!.id,
          driverName: _currentProfile!.fullName,
          driverPhone: _currentProfile!.phone,
          driverLat: lat,
          driverLng: lng,
          driverLocationUpdatedAt:
              (lat != null && lng != null) ? DateTime.now() : null,
        );
        notifyListeners();
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('driverPickupOrder error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر استلام الشحنة. تأكد من تشغيل تحديث قاعدة البيانات supabase_production_setup.sql.',
      );
    }
  }

  Future<String?> driverUpdateLocation({
    required String orderId,
    required double lat,
    required double lng,
  }) async {
    try {
      await _supabase.driverUpdateLocation(
        orderId: orderId,
        lat: lat,
        lng: lng,
      );
      final idx = _orders.indexWhere((o) => o.id == orderId);
      if (idx != -1) {
        _orders[idx] = _orders[idx].copyWith(
          driverLat: lat,
          driverLng: lng,
          driverLocationUpdatedAt: DateTime.now(),
        );
        notifyListeners();
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('driverUpdateLocation error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تحديث موقع الشاحنة.',
      );
    }
  }

  Future<String?> driverMarkDelivered(String orderId) async {
    try {
      await _supabase.driverMarkDelivered(orderId);
      final idx = _orders.indexWhere((o) => o.id == orderId);
      if (idx != -1) {
        _orders[idx] = _orders[idx].copyWith(status: 'delivered');
        notifyListeners();
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('driverMarkDelivered error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تأكيد تسليم الشحنة.',
      );
    }
  }

  // ---- Driver Assignment Invitations (Invite -> Driver Accepts / Rejects) ----

  Future<String?> inviteDriverToOrder({
    required String orderId,
    required String driverId,
    String? note,
    String? subOrderId,
  }) async {
    try {
      await _supabase.inviteDriverToOrder(
        orderId: orderId,
        driverId: driverId,
        note: note,
        subOrderId: subOrderId,
      );
      _driverInvitations = await _supabase.fetchDriverInvitations();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('inviteDriverToOrder error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر إرسال دعوة تعيين السائق. تأكد من تشغيل آخر تحديث لملف supabase_production_setup.sql.',
      );
    }
  }

  Future<String?> driverRespondInvitation({
    required String invitationId,
    required bool accept,
    double? lat,
    double? lng,
  }) async {
    try {
      await _supabase.driverRespondInvitation(
        invitationId: invitationId,
        accept: accept,
        lat: lat,
        lng: lng,
      );
      final idx = _driverInvitations.indexWhere((i) => i.id == invitationId);
      if (idx != -1) {
        _driverInvitations[idx] = _driverInvitations[idx].copyWith(
          status: accept ? 'accepted' : 'rejected',
          respondedAt: DateTime.now(),
        );
      }
      if (accept) {
        _orders = await _supabase.fetchOrders();
      }
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('driverRespondInvitation error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تسجيل ردك على دعوة التوصيل.',
      );
    }
  }

  Future<String?> wholesalerInviteCompanyDriver(String emailOrPhone) async {
    try {
      await _supabase.wholesalerInviteCompanyDriver(emailOrPhone);
      _companyDriverLinks = await _supabase.fetchCompanyDriverLinks();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('wholesalerInviteCompanyDriver error: $e');
      final raw = e.toString();
      if (raw.contains('لم يتم العثور') || raw.contains('لنفسك') || raw.contains('موقوف')) {
        final match = RegExp(r'message:\s*([^,\}]+)').firstMatch(raw);
        if (match != null) return match.group(1)!.trim();
      }
      return SecurityValidator.safeUserError(
        e,
        'تعذر إرسال الدعوة. تأكد من الإيميل/رقم الهاتف ومن تشغيل آخر نسخة من supabase_production_setup.sql.',
      );
    }
  }

  Future<String?> driverRespondCompanyInvite({
    required String linkId,
    required bool accept,
  }) async {
    try {
      await _supabase.driverRespondCompanyInvite(
        linkId: linkId,
        accept: accept,
      );
      await _loadLiveSupabaseData();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('driverRespondCompanyInvite error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تسجيل ردك على دعوة الشركة.',
      );
    }
  }

  Future<Map<String, dynamic>?> verifyDocumentViaAi({
    required String docType,
    required Uint8List bytes,
    String? expectedBank,
    DateTime? expectedDueDate,
  }) {
    return _supabase.verifyDocumentViaAi(
      docType: docType,
      bytes: bytes,
      expectedBank: expectedBank,
      expectedDueDate: expectedDueDate,
    );
  }

  Future<String?> wholesalerOfferReplacement({
    required String subOrderId,
    required String replacementProductId,
    String? note,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.wholesalerOfferReplacement(
        subOrderId: subOrderId,
        replacementProductId: replacementProductId,
        note: note,
      );
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('wholesalerOfferReplacement error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر إرسال عرض المنتج البديل.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String?> retailerRespondReplacement({
    required String subOrderId,
    required bool accept,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.retailerRespondReplacement(
        subOrderId: subOrderId,
        accept: accept,
      );
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('retailerRespondReplacement error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تسجيل ردك على المنتج البديل.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  // ---- Post-Dated Cheque Mutual Agreement Actions ----

  Future<String?> wholesalerRespondCheque({
    required String orderId,
    required String action,
    DateTime? counterDueDate,
    String? counterNote,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.wholesalerRespondCheque(
        orderId: orderId,
        action: action,
        counterDueDate: counterDueDate,
        counterNote: counterNote,
      );
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('wholesalerRespondCheque error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تحديث حالة اتفاق الشيك.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String?> retailerRespondChequeCounter({
    required String orderId,
    required bool accept,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.retailerRespondChequeCounter(
        orderId: orderId,
        accept: accept,
      );
      await _loadLiveSupabaseData();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('retailerRespondChequeCounter error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر تسجيل ردك على تاريخ الشيك المقترح.',
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  // ---- Subscriptions (Activated ONLY after confirmed payment) ----

  Future<({String? subId, String? paymentUrl, String? error})>
      startSubscriptionCheckout({
    required String planCode,
    required String billingCycle,
    required String paymentMethod,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    if (_currentProfile == null) {
      return (subId: null, paymentUrl: null, error: 'يجب تسجيل الدخول أولاً.');
    }
    _isLoading = true;
    notifyListeners();
    try {
      String? receiptPath;
      if (paymentMethod == 'cliq') {
        if (receiptBytes == null || receiptFileName == null) {
          return (
            subId: null,
            paymentUrl: null,
            error: 'يرجى رفع صورة إيصال كليك (CliQ).',
          );
        }
        receiptPath = await _supabase.uploadBytes(
          bucket: 'receipts',
          fileName: receiptFileName,
          bytes: receiptBytes,
          isPublicBucket: false,
        );
      }

      final subId = await _supabase.createSubscriptionCheckout(
        planCode: planCode,
        billingCycle: billingCycle,
        paymentMethod: paymentMethod,
        receiptUrl: receiptPath,
      );

      if (paymentMethod == 'card') {
        final url = await createMepsPaymentUrl(
          subId,
          paymentType: 'subscription',
        );
        if (url == null) {
          await _supabase.cancelUnpaidSubscription(subId);
          return (
            subId: null,
            paymentUrl: null,
            error: _statusMessage ??
                'تعذر فتح بوابة الدفع فيزا ولم يتم تفعيل الاشتراك.',
          );
        }
        return (subId: subId, paymentUrl: url, error: null);
      }

      await _loadLiveSupabaseData();
      return (subId: subId, paymentUrl: null, error: null);
    } catch (e) {
      if (kDebugMode) debugPrint('startSubscriptionCheckout error: $e');
      return (
        subId: null,
        paymentUrl: null,
        error: SecurityValidator.safeUserError(
          e,
          'تعذر إنشاء طلب الاشتراك. تأكد من تشغيل supabase_production_setup.sql.',
        ),
      );
    } finally {
      _isLoading = false;
      _hasInitialized = true;
      notifyListeners();
    }
  }

  Future<String> pollSubscriptionPaymentStatus(String subId) async {
    final st = await _supabase.fetchSubscriptionPaymentStatus(subId);
    if (st == 'paid') {
      await _loadLiveSupabaseData();
      notifyListeners();
    }
    return st;
  }

  Future<void> cancelUnpaidSubscription(String subId) async {
    try {
      await _supabase.cancelUnpaidSubscription(subId);
      await _loadLiveSupabaseData();
      notifyListeners();
    } catch (_) {}
  }

  Future<String?> adminActivateSubscription({
    required String subId,
    required bool approve,
  }) async {
    try {
      await _supabase.adminActivateSubscription(subId: subId, approve: approve);
      await _loadLiveSupabaseData();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminActivateSubscription error: $e');
      return SecurityValidator.safeUserError(e, 'تعذر تحديث حالة الاشتراك.');
    }
  }

  // ---- Notifications, App Settings, User Control & Targeted Coupons ----

  Future<void> markNotificationRead(String notificationId) async {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      notifyListeners();
    }
    try {
      await _supabase.markNotificationRead(notificationId);
    } catch (_) {}
  }

  Future<void> markAllNotificationsRead() async {
    if (_currentProfile == null) return;
    _notifications =
        _notifications.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
    try {
      await _supabase.markAllNotificationsRead(_currentProfile!.id);
    } catch (_) {}
  }

  Future<String?> deleteNotification(String notificationId) async {
    final backup = List<AppNotificationModel>.from(_notifications);
    _notifications.removeWhere((n) => n.id == notificationId);
    notifyListeners();
    try {
      await _supabase.deleteNotification(notificationId);
      return null;
    } catch (e) {
      _notifications = backup;
      notifyListeners();
      if (kDebugMode) debugPrint('deleteNotification error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر حذف الإشعار. تأكد من تشغيل آخر تحديث لملف supabase_production_setup.sql.',
      );
    }
  }

  Future<String?> deleteAllNotifications() async {
    if (_currentProfile == null) return null;
    final backup = List<AppNotificationModel>.from(_notifications);
    _notifications.clear();
    notifyListeners();
    try {
      await _supabase.deleteAllNotifications(_currentProfile!.id);
      return null;
    } catch (e) {
      _notifications = backup;
      notifyListeners();
      if (kDebugMode) debugPrint('deleteAllNotifications error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر حذف الإشعارات. تأكد من تشغيل آخر تحديث لملف supabase_production_setup.sql.',
      );
    }
  }

  Future<String?> adminClearAnnouncementBanner() async {
    final updated = _appSettings.copyWith(
      announcementEnabled: false,
      announcementBanner: '',
    );
    return adminUpdateAppSettings(updated);
  }

  Future<String?> adminUpdateAppSettings(AppSettingsModel updated) async {
    try {
      await _supabase.adminUpdateAppSettings(updated);
      _appSettings = updated;
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminUpdateAppSettings error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر حفظ إعدادات التطبيق. تأكد من تشغيل supabase_production_setup.sql.',
      );
    }
  }

  Future<String?> adminManageUser({
    required String userId,
    String? role,
    bool? isVerified,
    bool? isSuspended,
  }) async {
    try {
      await _supabase.adminManageUser(
        userId: userId,
        role: role,
        isVerified: isVerified,
        isSuspended: isSuspended,
      );
      await _loadLiveSupabaseData();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminManageUser error: $e');
      return SecurityValidator.safeUserError(e, 'تعذر تحديث بيانات المستخدم.');
    }
  }

  Future<({int sentCount, String? error})> adminSendTargetedNotification({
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
    try {
      final count = await _supabase.adminSendTargetedNotification(
        title: title,
        body: body,
        type: type,
        couponCode: couponCode,
        targetRole: targetRole,
        targetCity: targetCity,
        targetUserIds: targetUserIds,
        registeredFrom: registeredFrom,
        registeredTo: registeredTo,
      );
      return (sentCount: count, error: null);
    } catch (e) {
      if (kDebugMode) debugPrint('adminSendTargetedNotification error: $e');
      return (
        sentCount: 0,
        error: SecurityValidator.safeUserError(
          e,
          'تعذر إرسال الإشعار. تأكد من تشغيل supabase_production_setup.sql.',
        ),
      );
    }
  }

  Future<({int notifiedCount, String? error})> adminCreateDiscountCoupon({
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
    try {
      final res = await _supabase.adminCreateDiscountCoupon(
        code: code,
        title: title,
        discountType: discountType,
        discountValue: discountValue,
        minOrderAmount: minOrderAmount,
        maxUses: maxUses,
        targetRole: targetRole,
        targetCity: targetCity,
        targetCategoryId: targetCategoryId,
        targetUserIds: targetUserIds,
        registeredFrom: registeredFrom,
        registeredTo: registeredTo,
        expiresAt: expiresAt,
        notifyUsers: notifyUsers,
      );
      await _loadLiveSupabaseData();
      notifyListeners();
      return (
        notifiedCount: (res['notified_count'] as num?)?.toInt() ?? 0,
        error: null,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('adminCreateDiscountCoupon error: $e');
      return (
        notifiedCount: 0,
        error: SecurityValidator.safeUserError(
          e,
          'تعذر إنشاء كود الخصم (ربما الكود مستخدم مسبقاً أو القاعدة تحتاج تحديث).',
        ),
      );
    }
  }

  Future<String?> adminToggleCoupon(String couponId, bool isActive) async {
    final idx = _discountCoupons.indexWhere((c) => c.id == couponId);
    final prev = idx != -1 ? _discountCoupons[idx] : null;
    if (idx != -1) {
      _discountCoupons[idx] = _discountCoupons[idx].copyWith(isActive: isActive);
      notifyListeners();
    }
    try {
      await _supabase.adminToggleCoupon(couponId, isActive);
      return null;
    } catch (e) {
      if (idx != -1 && prev != null) {
        _discountCoupons[idx] = prev;
        notifyListeners();
      }
      if (kDebugMode) debugPrint('adminToggleCoupon error: $e');
      return SecurityValidator.safeUserError(e, 'تعذر تحديث حالة كود الخصم.');
    }
  }

  Future<String?> adminDeleteCoupon(String couponId) async {
    final backup = List<DiscountCouponModel>.from(_discountCoupons);
    _discountCoupons.removeWhere((c) => c.id == couponId);
    notifyListeners();
    try {
      await _supabase.adminDeleteCoupon(couponId);
      return null;
    } catch (e) {
      _discountCoupons = backup;
      notifyListeners();
      if (kDebugMode) debugPrint('adminDeleteCoupon error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر حذف كود الخصم. تأكد من تشغيل آخر تحديث لملف supabase_production_setup.sql.',
      );
    }
  }

  // ---- Ad Banners (Admin Management) ----

  Future<String?> adminCreateAdBanner({
    required String title,
    required String mediaType,
    Uint8List? mediaBytes,
    String? mediaFileName,
    String? externalMediaUrl,
    String? linkUrl,
    int durationSeconds = 10,
    bool isActive = true,
  }) async {
    try {
      String finalUrl = externalMediaUrl?.trim() ?? '';
      if (mediaBytes != null && mediaFileName != null) {
        finalUrl = await _supabase.uploadAdMedia(
          mediaType: mediaType,
          fileName: mediaFileName,
          bytes: mediaBytes,
        );
      }
      if (!SecurityValidator.isSafeHttpsUrl(finalUrl)) {
        return 'يرجى رفع ملف (صورة أو فيديو) أو إدخال رابط HTTPS صالح.';
      }
      if (linkUrl != null &&
          linkUrl.trim().isNotEmpty &&
          !SecurityValidator.isSafeHttpsUrl(linkUrl.trim())) {
        return 'رابط الانتقال غير صالح (يجب أن يبدأ بـ https://).';
      }

      await _supabase.adminCreateAdBanner(
        title: title,
        mediaType: mediaType,
        mediaUrl: finalUrl,
        linkUrl: linkUrl?.trim().isNotEmpty == true ? linkUrl!.trim() : null,
        durationSeconds: durationSeconds,
        isActive: isActive,
      );
      _adBanners = await _supabase.fetchAdBanners();
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminCreateAdBanner error: $e');
      return SecurityValidator.safeUserError(
        e,
        'تعذر إضافة الإعلان. تأكد من تشغيل التحديث الأخير لملف supabase_production_setup.sql.',
      );
    }
  }

  Future<String?> adminToggleAdBanner(String adId, bool isActive) async {
    try {
      await _supabase.adminToggleAdBanner(adId, isActive);
      final idx = _adBanners.indexWhere((a) => a.id == adId);
      if (idx != -1) {
        _adBanners[idx] = _adBanners[idx].copyWith(isActive: isActive);
        notifyListeners();
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminToggleAdBanner error: $e');
      return SecurityValidator.safeUserError(e, 'تعذر تحديث حالة الإعلان.');
    }
  }

  Future<String?> adminDeleteAdBanner(String adId) async {
    try {
      await _supabase.adminDeleteAdBanner(adId);
      _adBanners.removeWhere((a) => a.id == adId);
      notifyListeners();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('adminDeleteAdBanner error: $e');
      return SecurityValidator.safeUserError(e, 'تعذر حذف الإعلان.');
    }
  }

  Future<({bool valid, double discountAmount, String message})>
      validateCouponForCart(String code) async {
    try {
      final catIds = _cart.values
          .map((c) => c.product.categoryId)
          .whereType<String>()
          .toSet()
          .toList();
      final res = await _supabase.validateDiscountCoupon(
        code: code,
        subtotal: cartSubtotal,
        categoryIds: catIds,
      );
      return (
        valid: res['valid'] == true,
        discountAmount: JodFormatter.round3(
          ((res['discount_amount'] ?? 0) as num).toDouble(),
        ),
        message: (res['message'] ?? 'كود غير صالح').toString(),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('validateCouponForCart error: $e');
      return (
        valid: false,
        discountAmount: 0.000,
        message: 'تعذر التحقق من كود الخصم حالياً.',
      );
    }
  }
}
