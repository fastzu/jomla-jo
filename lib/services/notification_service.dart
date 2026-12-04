import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Native Phone & Device Notification Service (Android, iOS, macOS, Linux).
/// Pairs with Supabase Realtime on `public.notifications` so targeted Admin
/// campaigns, discount codes, and order updates arrive directly in the device's
/// notification tray with sound & vibration!
class DeviceNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _plugin.initialize(settings);

      // Request Android 13+ runtime POST_NOTIFICATIONS permission
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();

      // Request iOS permission
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      _initialized = true;
    } catch (e) {
      if (kDebugMode) debugPrint('DeviceNotificationService init skipped: $e');
    }
  }

  static Future<void> showPhoneNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        'jomla_jo_alerts',
        'إشعارات وعروض جُملة',
        channelDescription: 'إشعارات الطلبات والخصومات المستهدفة من منصة جُملة',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000),
        title,
        body,
        details,
        payload: payload,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('showPhoneNotification error: $e');
    }
  }

  static const int _orderProgressNotifId = 77001;

  /// Shows or updates a persistent live order progress notification in the OS status bar.
  static Future<void> showOrderProgressNotification({
    required String orderNumber,
    required String statusLabel,
    required int progressPercent,
    String? subtitle,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return;
    try {
      final clamped = progressPercent.clamp(0, 100);
      final ongoing = clamped > 0 && clamped < 100;
      final androidDetails = AndroidNotificationDetails(
        'jomla_jo_order_progress',
        'تتبع الطلبات المباشر',
        channelDescription: 'شريط تقدم حي لحالة طلباتك في منصة جُملة',
        importance: Importance.low,
        priority: Priority.low,
        onlyAlertOnce: true,
        ongoing: ongoing,
        showProgress: true,
        maxProgress: 100,
        progress: clamped,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: false,
        presentBadge: false,
        presentSound: false,
      );
      final details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );
      await _plugin.show(
        _orderProgressNotifId,
        'طلب جُملة #$orderNumber • $statusLabel ($clamped%)',
        subtitle ?? 'تتبع مباشر لحالة تجهيز وشحن طلبك',
        details,
        payload: orderNumber,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('showOrderProgressNotification error: $e');
    }
  }

  static Future<void> cancelOrderProgressNotification() async {
    if (kIsWeb || !_initialized) return;
    try {
      await _plugin.cancel(_orderProgressNotifId);
    } catch (_) {}
  }
}
