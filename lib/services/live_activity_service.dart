import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/order.dart';
import 'notification_service.dart';

/// Bridges live order tracking to:
/// 1) iOS Dynamic Island & Lock Screen Live Activity via `ActivityKit` MethodChannel
///    (automatically active when `JomlaOrderLiveActivity` Widget Extension is signed in Xcode).
/// 2) Native Android/iOS persistent progress notification via `DeviceNotificationService`.
class LiveActivityService {
  static const MethodChannel _channel =
      MethodChannel('jo.jomla.app/live_activity');

  static String? _lastSyncedSignature;

  static Future<void> syncActiveOrder(MasterOrderModel? activeOrder) async {
    if (activeOrder == null || !activeOrder.isActiveForTracking) {
      if (_lastSyncedSignature != null) {
        _lastSyncedSignature = null;
        await endActivity();
      }
      return;
    }

    final signature =
        '${activeOrder.id}:${activeOrder.status}:${activeOrder.paymentStatus}:${activeOrder.chequeStatus}';
    if (_lastSyncedSignature == signature) return;
    _lastSyncedSignature = signature;

    final pct = activeOrder.progressPercent;
    final label = activeOrder.statusLabelAr;
    final subtitle = activeOrder.paymentMethod == 'cheque'
        ? activeOrder.chequeStatusLabelAr
        : '${activeOrder.deliveryLabelAr} • ${activeOrder.shippingCity ?? "عمّان"}';

    // 1) Update OS progress notification (works immediately on Android/iOS)
    await DeviceNotificationService.showOrderProgressNotification(
      orderNumber: activeOrder.orderNumber,
      statusLabel: label,
      progressPercent: pct,
      subtitle: subtitle,
    );

    // 2) Update iOS Dynamic Island (ActivityKit) if native handler is attached
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await _channel.invokeMethod('startOrUpdateOrderActivity', {
          'orderId': activeOrder.id,
          'orderNumber': activeOrder.orderNumber,
          'status': activeOrder.status,
          'statusLabel': label,
          'subtitle': subtitle,
          'progressPercent': pct,
          'stepIndex': activeOrder.progressStepIndex,
        });
      } on MissingPluginException {
        // Native iOS Widget Extension not yet attached — safe no-op
      } catch (e) {
        if (kDebugMode) debugPrint('LiveActivity startOrUpdate skipped: $e');
      }
    }
  }

  static Future<void> endActivity() async {
    await DeviceNotificationService.cancelOrderProgressNotification();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await _channel.invokeMethod('endOrderActivity');
      } catch (_) {}
    }
  }
}
