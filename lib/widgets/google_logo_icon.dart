import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Official 4-color Google "G" brand mark rendered crisply via vector Canvas.
class GoogleLogoIcon extends StatelessWidget {
  final double size;

  const GoogleLogoIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GoogleGPainter(),
      ),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double strokeWidth = w * 0.205;
    final Rect rect = Rect.fromCircle(
      center: Offset(w / 2, h / 2),
      radius: (math.min(w, h) - strokeWidth) / 2,
    );

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red top-left arc
    canvas.drawArc(
      rect,
      _deg(-148),
      _deg(104),
      false,
      arcPaint(const Color(0xFFEA4335)),
    );

    // Yellow left arc
    canvas.drawArc(
      rect,
      _deg(148),
      _deg(64),
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );

    // Green bottom arc
    canvas.drawArc(
      rect,
      _deg(44),
      _deg(106),
      false,
      arcPaint(const Color(0xFF34A853)),
    );

    // Blue right-bottom arc
    canvas.drawArc(
      rect,
      _deg(-8),
      _deg(54),
      false,
      arcPaint(const Color(0xFF4285F4)),
    );

    // Blue horizontal bar of the "G"
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final double barHeight = strokeWidth * 0.96;
    final Rect barRect = Rect.fromLTWH(
      w * 0.50,
      (h - barHeight) / 2,
      w * 0.47,
      barHeight,
    );
    canvas.drawRect(barRect, barPaint);
  }

  double _deg(double degrees) => degrees * math.pi / 180.0;

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
