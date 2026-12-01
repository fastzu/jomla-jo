import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';

/// GOLDEN RULE: Renders a clear lock badge/CTA instead of wholesale prices
/// when the user is not logged in OR when profile.isVerified == false.
class PriceGateBadge extends StatelessWidget {
  final bool isLoggedIn;
  final VoidCallback? onTap;
  final bool compact;

  const PriceGateBadge({
    super.key,
    required this.isLoggedIn,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool pending = isLoggedIn;
    final bgColor =
        pending ? JomlaColors.warningSoft : JomlaColors.iceTint;
    final borderColor = pending
        ? JomlaColors.warning.withValues(alpha: 0.45)
        : JomlaColors.oceanBlue.withValues(alpha: 0.30);
    final fgColor = pending ? const Color(0xFF92400E) : JomlaColors.oceanBlue;

    final text = pending
        ? 'الحساب قيد التوثيق - الأسعار تظهر لأصحاب المحلات المعتمدين فقط'
        : 'سجّل كصاحب محل معتمد لكشف أسعار الجملة';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 8 : 12,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(
              pending ? Icons.hourglass_top_rounded : Icons.lock_outline_rounded,
              size: compact ? 16 : 20,
              color: fgColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: compact ? 2 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fgColor,
                  fontSize: compact ? 11.5 : 13,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
            ),
            if (!pending && onTap != null) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 13,
                color: fgColor,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
