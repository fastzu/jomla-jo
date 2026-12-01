import 'package:material_ui/material_ui.dart';

class JomlaLogo extends StatelessWidget {
  final double iconSize;
  final bool showWordmark;
  final double wordmarkWidth;

  const JomlaLogo({
    super.key,
    this.iconSize = 36,
    this.showWordmark = true,
    this.wordmarkWidth = 92,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/logo/logo_open.png',
          width: iconSize,
          height: iconSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
        if (showWordmark) ...[
          const SizedBox(width: 8),
          Image.asset(
            'assets/logo/wordmark.png',
            width: wordmarkWidth,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ],
      ],
    );
  }
}
