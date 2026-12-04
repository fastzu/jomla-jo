import 'dart:math' as math;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/jod_formatter.dart';
import '../models/order.dart';
import 'animated_containers.dart';

enum SalesChartPeriod { today, last7Days, last30Days, thisYear, custom }

class SalesBucket {
  final String label;
  final String fullDateLabel;
  final double grossSales;
  final double netPayout;
  final int orderCount;

  const SalesBucket({
    required this.label,
    required this.fullDateLabel,
    required this.grossSales,
    required this.netPayout,
    required this.orderCount,
  });
}

/// Interactive Mouse-Hover & Touch Sales Analytics Chart for Wholesalers:
/// - Supports preset periods (اليوم / آخر 7 أيام / آخر 30 يوماً / السنة) + Custom Date Range picker!
/// - Hovering with the mouse (desktop/web) or tapping/dragging (mobile) highlights any bar
///   and reveals a floating tooltip with exact JOD sales, net payout, and order count.
class WholesalerSalesChart extends StatefulWidget {
  final List<SubOrderModel> subOrders;

  const WholesalerSalesChart({super.key, required this.subOrders});

  @override
  State<WholesalerSalesChart> createState() => _WholesalerSalesChartState();
}

class _WholesalerSalesChartState extends State<WholesalerSalesChart> {
  SalesChartPeriod _period = SalesChartPeriod.last7Days;
  DateTimeRange? _customRange;
  int? _hoveredIndex;

  DateTimeRange _effectiveRange() {
    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    switch (_period) {
      case SalesChartPeriod.today:
        return DateTimeRange(
          start: DateTime(now.year, now.month, now.day),
          end: todayEnd,
        );
      case SalesChartPeriod.last7Days:
        final s = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        return DateTimeRange(start: s, end: todayEnd);
      case SalesChartPeriod.last30Days:
        final s = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 29));
        return DateTimeRange(start: s, end: todayEnd);
      case SalesChartPeriod.thisYear:
        return DateTimeRange(
          start: DateTime(now.year, 1, 1),
          end: todayEnd,
        );
      case SalesChartPeriod.custom:
        if (_customRange != null) {
          return DateTimeRange(
            start: DateTime(
              _customRange!.start.year,
              _customRange!.start.month,
              _customRange!.start.day,
            ),
            end: DateTime(
              _customRange!.end.year,
              _customRange!.end.month,
              _customRange!.end.day,
              23,
              59,
              59,
            ),
          );
        }
        final s = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        return DateTimeRange(start: s, end: todayEnd);
    }
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: now.add(const Duration(days: 1)),
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 14)),
            end: now,
          ),
      helpText: 'اختر الفترة الزمنية لحساب المبيعات',
      saveText: 'تطبيق',
      cancelText: 'إلغاء',
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _period = SalesChartPeriod.custom;
        _hoveredIndex = null;
      });
    }
  }

  List<SalesBucket> _buildBuckets(
    List<SubOrderModel> validOrders,
    DateTimeRange range,
  ) {
    final totalDays = range.end.difference(range.start).inDays + 1;

    // Today -> group into 6 four-hour intervals
    if (_period == SalesChartPeriod.today) {
      final buckets = <SalesBucket>[];
      for (int slot = 0; slot < 6; slot++) {
        final startHour = slot * 4;
        final endHour = startHour + 4;
        final matching = validOrders.where((o) {
          final h = o.createdAt.toLocal().hour;
          return h >= startHour && h < endHour;
        }).toList();
        buckets.add(SalesBucket(
          label: '${startHour.toString().padLeft(2, '0')}:00',
          fullDateLabel:
              'اليوم ${startHour.toString().padLeft(2, '0')}:00 - ${endHour.toString().padLeft(2, '0')}:00',
          grossSales: JodFormatter.round3(
            matching.fold<double>(0.0, (s, o) => s + o.subtotal),
          ),
          netPayout: JodFormatter.round3(
            matching.fold<double>(0.0, (s, o) => s + o.wholesalerPayout),
          ),
          orderCount: matching.length,
        ));
      }
      return buckets;
    }

    // This year or custom range > 60 days -> group by month
    if (_period == SalesChartPeriod.thisYear || totalDays > 60) {
      final buckets = <SalesBucket>[];
      var cursor = DateTime(range.start.year, range.start.month, 1);
      final endMonth = DateTime(range.end.year, range.end.month, 1);
      while (!cursor.isAfter(endMonth)) {
        final y = cursor.year;
        final m = cursor.month;
        final matching = validOrders.where((o) {
          final d = o.createdAt.toLocal();
          return d.year == y && d.month == m;
        }).toList();
        buckets.add(SalesBucket(
          label: '$m/$y',
          fullDateLabel: 'شهر $m / $y',
          grossSales: JodFormatter.round3(
            matching.fold<double>(0.0, (s, o) => s + o.subtotal),
          ),
          netPayout: JodFormatter.round3(
            matching.fold<double>(0.0, (s, o) => s + o.wholesalerPayout),
          ),
          orderCount: matching.length,
        ));
        cursor = DateTime(y, m + 1, 1);
      }
      return buckets;
    }

    // Daily buckets (up to 60 days)
    final buckets = <SalesBucket>[];
    final dayFmt = DateFormat('MM/dd');
    final fullFmt = DateFormat('yyyy/MM/dd');
    for (int i = 0; i < totalDays; i++) {
      final day = DateTime(
        range.start.year,
        range.start.month,
        range.start.day + i,
      );
      final matching = validOrders.where((o) {
        final d = o.createdAt.toLocal();
        return d.year == day.year && d.month == day.month && d.day == day.day;
      }).toList();
      buckets.add(SalesBucket(
        label: dayFmt.format(day),
        fullDateLabel: fullFmt.format(day),
        grossSales: JodFormatter.round3(
          matching.fold<double>(0.0, (s, o) => s + o.subtotal),
        ),
        netPayout: JodFormatter.round3(
          matching.fold<double>(0.0, (s, o) => s + o.wholesalerPayout),
        ),
        orderCount: matching.length,
      ));
    }
    return buckets;
  }

  void _updateHoverFromLocalX(double dx, double chartWidth, int count) {
    if (count <= 0 || chartWidth <= 0) return;
    final usableWidth = chartWidth - 24;
    if (usableWidth <= 0) return;
    final rel = ((dx - 12) / usableWidth).clamp(0.0, 0.9999);
    // Chart draws left-to-right (oldest -> newest)
    final idx = (rel * count).floor().clamp(0, count - 1);
    if (_hoveredIndex != idx) {
      setState(() => _hoveredIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _effectiveRange();
    final inRangeAll = widget.subOrders.where((s) {
      final d = s.createdAt.toLocal();
      return !d.isBefore(range.start) && !d.isAfter(range.end);
    }).toList();

    final validOrders =
        inRangeAll.where((s) => s.status != 'cancelled').toList();
    final cancelledOrders =
        inRangeAll.where((s) => s.status == 'cancelled').toList();

    final totalGross = JodFormatter.round3(
      validOrders.fold<double>(0.0, (sum, s) => sum + s.subtotal),
    );
    final totalNet = JodFormatter.round3(
      validOrders.fold<double>(0.0, (sum, s) => sum + s.wholesalerPayout),
    );
    final avgOrder = validOrders.isEmpty
        ? 0.000
        : JodFormatter.round3(totalGross / validOrders.length);

    final buckets = _buildBuckets(validOrders, range);
    final hovered = (_hoveredIndex != null &&
            _hoveredIndex! >= 0 &&
            _hoveredIndex! < buckets.length)
        ? buckets[_hoveredIndex!]
        : null;
    final fmtRange = DateFormat('yyyy-MM-dd');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1060),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Period selector & Custom Date Range button
                JomlaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bar_chart_rounded,
                              color: JomlaColors.oceanBlue),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'تحليل المبيعات والطلبات التفاعلي',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: JomlaColors.navyDark,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _pickCustomDateRange,
                            icon: const Icon(Icons.date_range_rounded, size: 17),
                            label: Text(
                              _period == SalesChartPeriod.custom &&
                                      _customRange != null
                                  ? '${fmtRange.format(_customRange!.start)} → ${fmtRange.format(_customRange!.end)}'
                                  : 'تاريخ مخصص (Custom Date)',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _periodChip('اليوم', SalesChartPeriod.today),
                          _periodChip('آخر 7 أيام', SalesChartPeriod.last7Days),
                          _periodChip(
                              'آخر 30 يوماً', SalesChartPeriod.last30Days),
                          _periodChip('هذه السنة', SalesChartPeriod.thisYear),
                          if (_customRange != null)
                            _periodChip('فترة مخصصة', SalesChartPeriod.custom),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Period Summary Stats
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _miniMetric(
                      'إجمالي المبيعات',
                      JodFormatter.format(totalGross),
                      Icons.payments_rounded,
                      JomlaColors.oceanBlue,
                    ),
                    _miniMetric(
                      'صافي الأرباح (بعد العمولة)',
                      JodFormatter.format(totalNet),
                      Icons.account_balance_wallet_rounded,
                      JomlaColors.success,
                    ),
                    _miniMetric(
                      'عدد الطلبات الناجحة',
                      '${validOrders.length} طلب',
                      Icons.shopping_bag_rounded,
                      JomlaColors.navyDark,
                    ),
                    _miniMetric(
                      'متوسط قيمة الطلب',
                      JodFormatter.format(avgOrder),
                      Icons.trending_up_rounded,
                      JomlaColors.mediumBlue,
                    ),
                    _miniMetric(
                      'طلبات ملغاة',
                      '${cancelledOrders.length}',
                      Icons.cancel_outlined,
                      JomlaColors.danger,
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Interactive Mouse-Hover & Touch Chart Card
                JomlaCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              hovered != null
                                  ? '📅 ${hovered.fullDateLabel}  •  المبيعات: ${JodFormatter.format(hovered.grossSales)}  •  الصافي: ${JodFormatter.format(hovered.netPayout)}  •  ${hovered.orderCount} طلب'
                                  : 'مرّر الماوس (أو اضغط على أي عمود) لعرض تفاصيل مبيعات اليوم بالدينار الأردني',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: hovered != null
                                    ? JomlaColors.oceanBlue
                                    : JomlaColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 260,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return MouseRegion(
                              onHover: (event) => _updateHoverFromLocalX(
                                event.localPosition.dx,
                                constraints.maxWidth,
                                buckets.length,
                              ),
                              onExit: (_) =>
                                  setState(() => _hoveredIndex = null),
                              child: GestureDetector(
                                onTapDown: (d) => _updateHoverFromLocalX(
                                  d.localPosition.dx,
                                  constraints.maxWidth,
                                  buckets.length,
                                ),
                                onHorizontalDragUpdate: (d) =>
                                    _updateHoverFromLocalX(
                                  d.localPosition.dx,
                                  constraints.maxWidth,
                                  buckets.length,
                                ),
                                child: CustomPaint(
                                  size: Size(constraints.maxWidth, 260),
                                  painter: _InteractiveSalesChartPainter(
                                    buckets: buckets,
                                    hoveredIndex: _hoveredIndex,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _periodChip(String label, SalesChartPeriod value) {
    final selected = _period == value;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
      selected: selected,
      onSelected: (_) => setState(() {
        _period = value;
        _hoveredIndex = null;
      }),
    );
  }

  Widget _miniMetric(String label, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: JomlaColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: JomlaColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: JomlaColors.textSecondary,
                ),
              ),
              Text(
                val,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InteractiveSalesChartPainter extends CustomPainter {
  final List<SalesBucket> buckets;
  final int? hoveredIndex;

  _InteractiveSalesChartPainter({
    required this.buckets,
    required this.hoveredIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    const padLeft = 12.0;
    const padRight = 12.0;
    const padTop = 36.0;
    const padBottom = 30.0;
    final chartW = size.width - padLeft - padRight;
    final chartH = size.height - padTop - padBottom;
    if (chartW <= 0 || chartH <= 0) return;

    final maxVal = math.max(
      1.0,
      buckets.fold<double>(0.0, (m, b) => math.max(m, b.grossSales)),
    );

    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = JomlaColors.border.withValues(alpha: 0.65)
      ..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final y = padTop + chartH * (i / 4.0);
      canvas.drawLine(
        Offset(padLeft, y),
        Offset(size.width - padRight, y),
        gridPaint,
      );
    }

    final count = buckets.length;
    final slotW = chartW / count;
    final barW = (slotW * 0.56).clamp(6.0, 44.0);
    final linePoints = <Offset>[];

    // Label step to prevent overlapping X-axis labels on 30-day ranges
    final labelStep = count > 18 ? 4 : (count > 10 ? 2 : 1);

    for (int i = 0; i < count; i++) {
      final b = buckets[i];
      final ratio = (b.grossSales / maxVal).clamp(0.0, 1.0);
      final barH = math.max(ratio * chartH, b.grossSales > 0 ? 5.0 : 2.0);
      final centerX = padLeft + slotW * i + slotW / 2;
      final topY = padTop + chartH - barH;
      final isHovered = hoveredIndex == i;

      linePoints.add(Offset(centerX, topY));

      if (isHovered) {
        final highlightPaint = Paint()
          ..color = JomlaColors.oceanBlue.withValues(alpha: 0.08);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(padLeft + slotW * i, padTop, slotW, chartH),
            const Radius.circular(8),
          ),
          highlightPaint,
        );
      }

      final barRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(centerX - barW / 2, topY, barW, barH),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );
      final barPaint = Paint()
        ..color = isHovered
            ? JomlaColors.navyDark
            : (b.grossSales > 0
                ? JomlaColors.oceanBlue.withValues(alpha: 0.82)
                : JomlaColors.border);
      canvas.drawRRect(barRect, barPaint);

      // X-axis label
      if (i % labelStep == 0 || isHovered || i == count - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: b.label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isHovered ? FontWeight.w900 : FontWeight.w600,
              color: isHovered
                  ? JomlaColors.navyDark
                  : JomlaColors.textSecondary,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            (centerX - tp.width / 2).clamp(0.0, size.width - tp.width),
            padTop + chartH + 8,
          ),
        );
      }
    }

    // Smooth trend line overlay
    if (linePoints.length > 1) {
      final path = Path()..moveTo(linePoints.first.dx, linePoints.first.dy);
      for (int i = 1; i < linePoints.length; i++) {
        final prev = linePoints[i - 1];
        final curr = linePoints[i];
        final midX = (prev.dx + curr.dx) / 2;
        path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }
      final linePaint = Paint()
        ..color = JomlaColors.skyBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4;
      canvas.drawPath(path, linePaint);
    }

    // Hovered dot + crisp floating callout box
    if (hoveredIndex != null &&
        hoveredIndex! >= 0 &&
        hoveredIndex! < linePoints.length) {
      final pt = linePoints[hoveredIndex!];
      final b = buckets[hoveredIndex!];
      canvas.drawCircle(pt, 6, Paint()..color = JomlaColors.navyDark);
      canvas.drawCircle(pt, 3, Paint()..color = Colors.white);

      final tipText =
          '${b.fullDateLabel} • ${JodFormatter.format(b.grossSales)} (${b.orderCount} طلب)';
      final tp = TextPainter(
        text: TextSpan(
          text: tipText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();

      final boxW = tp.width + 20;
      final boxH = tp.height + 10;
      final boxX = (pt.dx - boxW / 2)
          .clamp(4.0, math.max(4.0, size.width - boxW - 4))
          .toDouble();
      final boxY = math.max(2.0, pt.dy - boxH - 12);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(boxX, boxY, boxW, boxH),
          const Radius.circular(8),
        ),
        Paint()..color = JomlaColors.navyDark,
      );
      tp.paint(canvas, Offset(boxX + 10, boxY + 5));
    }
  }

  @override
  bool shouldRepaint(covariant _InteractiveSalesChartPainter oldDelegate) {
    return oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.buckets != buckets;
  }
}
