import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';

/// Self-contained 5-minute cancel countdown button.
/// Only ticks itself (zero parent-screen rebuilds!) and automatically stops at 00:00.
class LiveCancelCountdownButton extends StatefulWidget {
  final DateTime createdAt;
  final bool isCancelAllowedStatus;
  final VoidCallback onPressed;
  final String labelPrefix;

  const LiveCancelCountdownButton({
    super.key,
    required this.createdAt,
    required this.isCancelAllowedStatus,
    required this.onPressed,
    this.labelPrefix = 'إلغاء الطلب',
  });

  @override
  State<LiveCancelCountdownButton> createState() =>
      _LiveCancelCountdownButtonState();
}

class _LiveCancelCountdownButtonState extends State<LiveCancelCountdownButton> {
  Timer? _timer;
  late Duration _remaining;

  Duration _computeRemaining() {
    final diff = widget.createdAt
        .add(const Duration(minutes: 5))
        .difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  void initState() {
    super.initState();
    _remaining = _computeRemaining();
    _startIfNeeded();
  }

  @override
  void didUpdateWidget(covariant LiveCancelCountdownButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.createdAt != widget.createdAt ||
        oldWidget.isCancelAllowedStatus != widget.isCancelAllowedStatus) {
      _remaining = _computeRemaining();
      _startIfNeeded();
    }
  }

  void _startIfNeeded() {
    _timer?.cancel();
    if (!widget.isCancelAllowedStatus || _remaining <= Duration.zero) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = _computeRemaining();
      setState(() => _remaining = next);
      if (next <= Duration.zero) {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isCancelAllowedStatus || _remaining <= Duration.zero) {
      return const SizedBox.shrink();
    }
    final m = _remaining.inMinutes.toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return OutlinedButton.icon(
      onPressed: widget.onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: JomlaColors.danger,
        side: BorderSide(color: JomlaColors.danger.withValues(alpha: 0.6)),
      ),
      icon: const Icon(Icons.timer_outlined, size: 17),
      label: Text('${widget.labelPrefix} ($m:$s)'),
    );
  }
}
