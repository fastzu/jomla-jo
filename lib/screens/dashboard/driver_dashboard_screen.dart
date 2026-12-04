import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/driver_invitation.dart';
import '../../models/order.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/jomla_toast.dart';
import '../../widgets/map_location_picker.dart';

/// Delivery Truck Driver Portal:
/// 1) Incoming Driver Invitations (Accept / Reject) sent by Admin or Wholesaler
/// 2) Ready wholesale delivery orders (`driver_pickup_order`)
/// 3) Active shipments with live GPS broadcast on Google Maps (`driver_update_location`)
/// 4) Completed deliveries history
class DriverDashboardScreen extends StatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _respondInvitation(
    DriverInvitationModel inv, {
    required bool accept,
  }) async {
    double? lat;
    double? lng;
    if (accept) {
      final picked = await showDialog<PickedMapLocation>(
        context: context,
        builder: (_) => MapLocationPickerDialog(
          governorate: inv.shippingCity,
        ),
      );
      if (!mounted) return;
      lat = picked?.latitude ?? 31.9539;
      lng = picked?.longitude ?? 35.9106;
    }

    final err = await context.read<AppState>().driverRespondInvitation(
          invitationId: inv.id,
          accept: accept,
          lat: lat,
          lng: lng,
        );
    if (!mounted) return;
    if (err == null) {
      if (accept) {
        JomlaToast.success(
          context,
          'تم قبول دعوة الطلب #${inv.orderNumber} وبث موقع الشاحنة للعميل ✓',
        );
        _tabController.animateTo(2);
      } else {
        JomlaToast.info(
          context,
          'تم رفض دعوة الطلب #${inv.orderNumber} وإبلاغ المرسل.',
        );
      }
    } else {
      JomlaToast.error(context, err);
    }
  }

  Future<void> _pickupShipment(MasterOrderModel order) async {
    final picked = await showDialog<PickedMapLocation>(
      context: context,
      builder: (_) => MapLocationPickerDialog(
        governorate: order.shippingCity ?? 'عمّان',
      ),
    );
    if (!mounted) return;
    final err = await context.read<AppState>().driverPickupOrder(
          orderId: order.id,
          lat: picked?.latitude ?? 31.9539,
          lng: picked?.longitude ?? 35.9106,
        );
    if (!mounted) return;
    if (err == null) {
      JomlaToast.success(
        context,
        'تم استلام الشحنة #${order.orderNumber} وبث موقع الشاحنة للعميل ✓',
      );
      _tabController.animateTo(2);
    } else {
      JomlaToast.error(context, err);
    }
  }

  Future<void> _updateTruckLocation(MasterOrderModel order) async {
    final initial = order.hasLiveDriverLocation
        ? PickedMapLocation(
            latitude: order.driverLat!,
            longitude: order.driverLng!,
          )
        : null;
    final picked = await showDialog<PickedMapLocation>(
      context: context,
      builder: (_) => MapLocationPickerDialog(
        governorate: order.shippingCity ?? 'عمّان',
        initialLocation: initial,
      ),
    );
    if (picked == null || !mounted) return;
    final err = await context.read<AppState>().driverUpdateLocation(
          orderId: order.id,
          lat: picked.latitude,
          lng: picked.longitude,
        );
    if (!mounted) return;
    if (err == null) {
      JomlaToast.success(
        context,
        'تم تحديث موقع الشاحنة المباشر للطلب #${order.orderNumber} ✓',
      );
    } else {
      JomlaToast.error(context, err);
    }
  }

  Future<void> _markDelivered(MasterOrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'تأكيد تسليم الشحنة للعميل',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'هل تم تسليم الطلب #${order.orderNumber} إلى "${order.retailerBusinessName}" بنجاح؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: JomlaColors.success,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، تم التسليم ✓'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final err = await context.read<AppState>().driverMarkDelivered(order.id);
    if (!mounted) return;
    if (err == null) {
      JomlaToast.success(
        context,
        'تم تأكيد تسليم الطلب #${order.orderNumber} بنجاح ✓',
      );
    } else {
      JomlaToast.error(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final profile = state.currentProfile;

    if (profile == null || (!profile.isDriver && !profile.isAdmin)) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'هذه الصفحة مخصصة لسائقي شاحنات التوصيل المعتمدين وإدارة المنصة.',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    final pendingInvites = state.pendingDriverInvitationsForMe;
    final allMyInvites = state.driverInvitations
        .where((inv) => state.isAdmin || inv.driverId == profile.id)
        .toList();
    final available = state.driverAvailableOrders;
    final active = state.driverActiveShipments;
    final completed = state.driverCompletedShipments;

    final tabBar = TabBar(
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.center,
      labelColor: JomlaColors.oceanBlue,
      unselectedLabelColor: JomlaColors.textSecondary,
      indicatorColor: JomlaColors.oceanBlue,
      tabs: [
        Tab(
          icon: Badge(
            isLabelVisible: pendingInvites.isNotEmpty,
            label: Text('${pendingInvites.length}'),
            child: const Icon(Icons.mark_email_unread_outlined),
          ),
          text: 'الدعوات الواردة (${pendingInvites.length})',
        ),
        Tab(
          icon: const Icon(Icons.inventory_2_outlined),
          text: 'جاهز للاستلام (${available.length})',
        ),
        Tab(
          icon: const Icon(Icons.local_shipping_rounded),
          text: 'قيد التوصيل (${active.length})',
        ),
        Tab(
          icon: const Icon(Icons.check_circle_outline_rounded),
          text: 'تم التسليم (${completed.length})',
        ),
      ],
    );

    return NestedScrollView(
      headerSliverBuilder: (_, _) => [
        SliverToBoxAdapter(
          child: Container(
            color: JomlaColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1060),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundColor: JomlaColors.navyDark,
                      child: Icon(
                        Icons.local_shipping_rounded,
                        color: JomlaColors.skyBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'لوحة سائق الشاحنة — ${profile.fullName}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: JomlaColors.navyDark,
                            ),
                          ),
                          const Text(
                            'اقبل أو ارفض دعوات التوصيل وبث موقع الشاحنة مباشرة ليظهر للعميل على البروجرس',
                            style: TextStyle(
                              fontSize: 12,
                              color: JomlaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'تحديث الشحنات والدعوات',
                      onPressed: () => state.initialize(),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: PinnedTabBarDelegate(tabBar),
        ),
      ],
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInvitationsList(allMyInvites),
          _buildList(
            orders: available,
            emptyMessage: 'لا توجد شحنات جاهزة للاستلام حالياً.',
            mode: 'available',
          ),
          _buildList(
            orders: active,
            emptyMessage: 'لا توجد لديك شحنات قيد التوصيل حالياً.',
            mode: 'active',
          ),
          _buildList(
            orders: completed,
            emptyMessage: 'لم يتم تسليم شحنات بعد.',
            mode: 'completed',
          ),
        ],
      ),
    );
  }

  Widget _buildInvitationsList(List<DriverInvitationModel> invitations) {
    if (invitations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لا توجد دعوات تعيين توصيل واردة حالياً.\nعندما يقوم التاجر أو الإدارة بتعيينك على شحنة ستظهر الدعوة هنا للقبول أو الرفض.',
            textAlign: TextAlign.center,
            style: TextStyle(color: JomlaColors.textSecondary),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: invitations.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final inv = invitations[index];
        final dateStr = DateFormat('yyyy/MM/dd – HH:mm').format(inv.createdAt);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: JomlaCard(
              border: Border.all(
                color: inv.isPending
                    ? JomlaColors.oceanBlue.withValues(alpha: 0.55)
                    : JomlaColors.border,
                width: inv.isPending ? 1.5 : 1,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: JomlaColors.iceTint,
                        child: Icon(Icons.local_shipping_rounded,
                            color: JomlaColors.oceanBlue),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'دعوة توصيل طلب #${inv.orderNumber}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                            Text(
                              'من: ${inv.invitedByName} • الوجهة: ${inv.shippingCity} • $dateStr',
                              style: const TextStyle(
                                fontSize: 12,
                                color: JomlaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(
                        text: inv.statusLabelAr,
                        color: inv.isAccepted
                            ? JomlaColors.success
                            : inv.isRejected
                                ? JomlaColors.danger
                                : JomlaColors.warning,
                      ),
                    ],
                  ),
                  if (inv.shippingAddress != null &&
                      inv.shippingAddress!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '📍 العنوان: ${inv.shippingAddress}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (inv.note != null && inv.note!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: JomlaColors.iceTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'ملاحظة المرسل: ${inv.note}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: JomlaColors.navyDark,
                        ),
                      ),
                    ),
                  ],
                  if (inv.isPending) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () =>
                              _respondInvitation(inv, accept: true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: JomlaColors.success,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.check_circle_rounded,
                              size: 18),
                          label: const Text('قبول الدعوة والانطلاق بالتوصيل'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _respondInvitation(inv, accept: false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: JomlaColors.danger,
                            side: BorderSide(
                              color: JomlaColors.danger.withValues(alpha: 0.6),
                            ),
                          ),
                          icon: const Icon(Icons.cancel_outlined, size: 18),
                          label: const Text('رفض الدعوة'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildList({
    required List<MasterOrderModel> orders,
    required String emptyMessage,
    required String mode,
  }) {
    if (orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            emptyMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(color: JomlaColors.textSecondary),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final order = orders[index];
        final dateStr = DateFormat('yyyy/MM/dd – HH:mm').format(order.createdAt);
        final lastLoc = order.driverLocationUpdatedAt != null
            ? DateFormat('HH:mm:ss')
                .format(order.driverLocationUpdatedAt!.toLocal())
            : null;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: JomlaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'شحنة #${order.orderNumber} — ${order.retailerBusinessName.isNotEmpty ? order.retailerBusinessName : order.retailerName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                            Text(
                              '$dateStr • ${order.shippingCity ?? "عمّان"} • ${order.shippingAddress ?? ""}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: JomlaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(
                        text: order.statusLabelAr,
                        color: order.status == 'delivered'
                            ? JomlaColors.success
                            : order.status == 'shipped'
                                ? JomlaColors.oceanBlue
                                : JomlaColors.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Text(
                        '📞 هاتف العميل: ${order.retailerPhone}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '💰 التحصيل: ${order.paymentMethod == "cod" ? JodFormatter.format(order.totalAmount) : order.paymentLabelAr}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: JomlaColors.oceanBlue,
                        ),
                      ),
                      if (order.hasLiveDriverLocation)
                        Text(
                          '📍 موقع الشاحنة: ${order.driverLat!.toStringAsFixed(4)}, ${order.driverLng!.toStringAsFixed(4)}${lastLoc != null ? " (آخر تحديث $lastLoc)" : ""}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: JomlaColors.success,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (mode == 'available')
                        ElevatedButton.icon(
                          onPressed: () => _pickupShipment(order),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: JomlaColors.oceanBlue,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.local_shipping_rounded,
                              size: 18),
                          label: const Text('استلام الشحنة والانطلاق بالتوصيل'),
                        ),
                      if (mode == 'active') ...[
                        ElevatedButton.icon(
                          onPressed: () => _updateTruckLocation(order),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: JomlaColors.navyDark,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.my_location_rounded, size: 18),
                          label: const Text('تحديث موقع الشاحنة المباشر'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _markDelivered(order),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: JomlaColors.success,
                            foregroundColor: Colors.white,
                          ),
                          icon:
                              const Icon(Icons.check_circle_rounded, size: 18),
                          label: const Text('تأكيد التسليم للعميل'),
                        ),
                      ],
                      if (order.effectiveGoogleMapsUrl != null)
                        OutlinedButton.icon(
                          onPressed: () => launchUrl(
                            Uri.parse(order.effectiveGoogleMapsUrl!),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.map_rounded, size: 17),
                          label: const Text('موقع محل العميل (Google Maps)'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
