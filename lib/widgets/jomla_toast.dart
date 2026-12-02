import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';

enum JomlaToastType { success, error, warning, info }

/// Sleek, animated TOP-floating notification & alert banner.
/// Replaces all bottom SnackBars across Jomla.jo so alerts, errors, and
/// notifications slide smoothly from the top with clear icons and actions.
class JomlaToast {
  static OverlayEntry? _currentEntry;
  static Timer? _dismissTimer;

  static void show(
    BuildContext context,
    String message, {
    JomlaToastType type = JomlaToastType.info,
    String? title,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    dismiss();

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _TopToastWidget(
        title: title,
        message: message,
        type: type,
        actionLabel: actionLabel,
        onAction: () {
          dismiss();
          onAction?.call();
        },
        onDismiss: dismiss,
      ),
    );

    _currentEntry = entry;
    overlay.insert(entry);
    _dismissTimer = Timer(duration, dismiss);
  }

  static void success(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        title: title ?? 'تمت العملية بنجاح',
        type: JomlaToastType.success,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void error(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 6),
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        title: title ?? 'تنبيه خطأ',
        type: JomlaToastType.error,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void warning(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 5),
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        title: title ?? 'ملاحظة هامة',
        type: JomlaToastType.warning,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void info(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        title: title ?? 'إشعار جُملة',
        type: JomlaToastType.info,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    try {
      _currentEntry?.remove();
    } catch (_) {}
    _currentEntry = null;
  }
}

class _TopToastWidget extends StatefulWidget {
  final String? title;
  final String message;
  final JomlaToastType type;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  const _TopToastWidget({
    this.title,
    required this.message,
    required this.type,
    this.actionLabel,
    this.onAction,
    required this.onDismiss,
  });

  @override
  State<_TopToastWidget> createState() => _TopToastWidgetState();
}

class _TopToastWidgetState extends State<_TopToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (accent, softBg, icon) = switch (widget.type) {
      JomlaToastType.success => (
          JomlaColors.success,
          const Color(0xFFECFDF5),
          Icons.check_circle_rounded,
        ),
      JomlaToastType.error => (
          JomlaColors.danger,
          const Color(0xFFFEF2F2),
          Icons.error_rounded,
        ),
      JomlaToastType.warning => (
          JomlaColors.warning,
          const Color(0xFFFFFBEB),
          Icons.warning_amber_rounded,
        ),
      JomlaToastType.info => (
          JomlaColors.oceanBlue,
          const Color(0xFFF0F9FF),
          Icons.notifications_active_rounded,
        ),
    };

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SlideTransition(
                position: _slide,
                child: FadeTransition(
                  opacity: _fade,
                  child: Dismissible(
                    key: ValueKey('${widget.message}_${widget.type}'),
                    direction: DismissDirection.up,
                    onDismissed: (_) => widget.onDismiss(),
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: JomlaColors.navyDark.withValues(alpha: 0.14),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: accent, width: 5),
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: softBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(icon, color: accent, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (widget.title != null &&
                                          widget.title!.isNotEmpty)
                                        Text(
                                          widget.title!,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            color: accent,
                                          ),
                                        ),
                                      Text(
                                        widget.message,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: JomlaColors.navyDark,
                                          height: 1.4,
                                        ),
                                      ),
                                      if (widget.actionLabel != null &&
                                          widget.onAction != null) ...[
                                        const SizedBox(height: 6),
                                        TextButton(
                                          onPressed: widget.onAction,
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize:
                                                MaterialTapTargetSize.shrinkWrap,
                                            backgroundColor: softBg,
                                            foregroundColor: accent,
                                          ),
                                          child: Text(
                                            widget.actionLabel!,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: widget.onDismiss,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: JomlaColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
