import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/jod_formatter.dart';
import '../models/order.dart';

/// Dynamic-Island-inspired live order progress tracker shown at the top of Home
/// whenever the customer has one or more active orders (`pending` -> `processing` -> `shipped`).
/// When a Delivery Driver picks up the shipment, embeds a live Arabic Google Maps mini-map
/// showing the truck's real-time location + destination shop!
class ActiveOrderTrackerBanner extends StatefulWidget {
  final List<MasterOrderModel> orders;
  final VoidCallback? onOpenOrders;

  const ActiveOrderTrackerBanner({
    super.key,
    required this.orders,
    this.onOpenOrders,
  });

  @override
  State<ActiveOrderTrackerBanner> createState() =>
      _ActiveOrderTrackerBannerState();
}

class _ActiveOrderTrackerBannerState extends State<ActiveOrderTrackerBanner> {
  int _selectedIdx = 0;
  bool _showLiveMap = true;

  static const _steps = [
    (label: 'تم الاستلام', icon: Icons.receipt_long_rounded),
    (label: 'قيد التجهيز', icon: Icons.inventory_2_rounded),
    (label: 'تم الشحن', icon: Icons.local_shipping_rounded),
    (label: 'تم التسليم', icon: Icons.check_circle_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    if (widget.orders.isEmpty) return const SizedBox.shrink();

    final safeIdx = _selectedIdx.clamp(0, widget.orders.length - 1);
    final order = widget.orders[safeIdx];
    final stepIdx = order.progressStepIndex;
    final pct = order.progressPercent;
    final hasDriver =
        order.driverName != null && order.driverName!.trim().isNotEmpty;
    final hasLiveGps = order.hasLiveDriverLocation;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0A1628), JomlaColors.navyDark],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: JomlaColors.skyBlue.withValues(alpha: 0.38),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: JomlaColors.navyDark.withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dynamic Island compact status pill header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: JomlaColors.oceanBlue.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: JomlaColors.skyBlue.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.sensors_rounded,
                        size: 14,
                        color: JomlaColors.skyBlue,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'تتبع مباشر • $pct%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'طلب #${order.orderNumber} — ${order.statusLabelAr}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                if (widget.onOpenOrders != null)
                  TextButton(
                    onPressed: widget.onOpenOrders,
                    style: TextButton.styleFrom(
                      foregroundColor: JomlaColors.skyBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text(
                      'التفاصيل',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 10),

            // Animated linear progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: pct / 100.0),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (_, val, _) => LinearProgressIndicator(
                  value: val,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    JomlaColors.skyBlue,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // 4-Stage Milestone Stepper
            Row(
              children: List.generate(_steps.length, (i) {
                final done = i <= stepIdx;
                final current = i == stepIdx;
                final step = _steps[i];
                return Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done
                              ? (current
                                  ? JomlaColors.skyBlue
                                  : JomlaColors.success)
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                        child: Icon(
                          step.icon,
                          size: 14,
                          color: done
                              ? (current ? JomlaColors.navyDark : Colors.white)
                              : Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              current ? FontWeight.w900 : FontWeight.w600,
                          color: done
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),

            // Live Delivery Driver Location + Embedded Google Maps Tracker
            if (hasDriver || hasLiveGps) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: JomlaColors.skyBlue.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.local_shipping_rounded,
                          color: JomlaColors.skyBlue,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '🚛 السائق: ${order.driverName ?? "مندوب جُملة"}'
                            '${order.driverLocationUpdatedAt != null ? " • آخر تحديث: ${DateFormat('HH:mm').format(order.driverLocationUpdatedAt!.toLocal())}" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (hasLiveGps) ...[
                          TextButton(
                            onPressed: () =>
                                setState(() => _showLiveMap = !_showLiveMap),
                            style: TextButton.styleFrom(
                              foregroundColor: JomlaColors.skyBlue,
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(_showLiveMap ? 'إخفاء الخريطة' : 'عرض الخريطة'),
                          ),
                          IconButton(
                            tooltip: 'فتح موقع الشاحنة في Google Maps',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => launchUrl(
                              Uri.parse(order.driverGoogleMapsUrl!),
                              mode: LaunchMode.externalApplication,
                            ),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              color: JomlaColors.skyBlue,
                              size: 17,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (hasLiveGps && _showLiveMap) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          height: 150,
                          child: _DriverLiveMiniMap(
                            driverPoint:
                                LatLng(order.driverLat!, order.driverLng!),
                            shopPoint: (order.shippingLat != null &&
                                    order.shippingLng != null)
                                ? LatLng(order.shippingLat!, order.shippingLng!)
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 8),

            // Compact meta line (payment / cheque status + total + multi-order switcher)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${order.paymentStatusLabelAr} • الإجمالي: ${JodFormatter.format(order.totalAmount)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (widget.orders.length > 1) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => setState(() {
                      _selectedIdx = (safeIdx + 1) % widget.orders.length;
                    }),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'طلب ${safeIdx + 1} من ${widget.orders.length} ⇄',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DriverLiveMiniMap extends StatelessWidget {
  final LatLng driverPoint;
  final LatLng? shopPoint;

  const _DriverLiveMiniMap({
    required this.driverPoint,
    this.shopPoint,
  });

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      key: ValueKey(
        '${driverPoint.latitude.toStringAsFixed(4)}_${driverPoint.longitude.toStringAsFixed(4)}',
      ),
      options: MapOptions(
        initialCenter: driverPoint,
        initialZoom: 13.5,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate:
              'https://mt{s}.google.com/vt/lyrs=m&hl=ar&gl=JO&x={x}&y={y}&z={z}',
          subdomains: const ['0', '1', '2', '3'],
          userAgentPackageName: 'jo.jomla.app',
        ),
        if (shopPoint != null)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [driverPoint, shopPoint!],
                color: JomlaColors.oceanBlue,
                strokeWidth: 3.5,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            Marker(
              point: driverPoint,
              width: 44,
              height: 44,
              child: Container(
                decoration: BoxDecoration(
                  color: JomlaColors.navyDark,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                child: const Icon(
                  Icons.local_shipping_rounded,
                  color: JomlaColors.skyBlue,
                  size: 22,
                ),
              ),
            ),
            if (shopPoint != null)
              Marker(
                point: shopPoint!,
                width: 38,
                height: 38,
                child: const Icon(
                  Icons.storefront_rounded,
                  color: JomlaColors.danger,
                  size: 32,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
