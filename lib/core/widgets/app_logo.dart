import 'package:flutter/widgets.dart';

/// The Planner AI logo: a calendar card with a check mark that ends in a
/// spark. The launcher icons in `assets/logo/` are drawn by this painter.
class AppLogoPainter extends CustomPainter {
  const AppLogoPainter({
    required this.background,
    this.foreground = const Color(0xFFFFFFFF),
    this.radius = 0.24,
  });

  final Color background;
  final Color foreground;

  /// Corner radius as a share of the side. Zero fills the whole square.
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final back = Paint()..color = background;
    final front = Paint()..color = foreground;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        Radius.circular(radius * 100),
      ),
      back,
    );

    // The card, with the two rings of a calendar.
    canvas.drawRRect(
      RRect.fromLTRBR(20, 26, 80, 80, const Radius.circular(10)),
      front,
    );
    for (final x in [35.0, 65.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(x - 3.5, 18, x + 3.5, 31, const Radius.circular(3.5)),
        front,
      );
    }
    canvas.drawRect(const Rect.fromLTRB(20, 37, 80, 40.5), back);

    canvas.drawPath(
      Path()
        ..moveTo(31, 60)
        ..lineTo(40, 69)
        ..lineTo(52, 56),
      Paint()
        ..color = background
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    const center = Offset(63, 54);
    const reach = 10.0;
    const waist = 2.2;
    canvas.drawPath(
      Path()
        ..moveTo(center.dx, center.dy - reach)
        ..quadraticBezierTo(
          center.dx + waist,
          center.dy - waist,
          center.dx + reach,
          center.dy,
        )
        ..quadraticBezierTo(
          center.dx + waist,
          center.dy + waist,
          center.dx,
          center.dy + reach,
        )
        ..quadraticBezierTo(
          center.dx - waist,
          center.dy + waist,
          center.dx - reach,
          center.dy,
        )
        ..quadraticBezierTo(
          center.dx - waist,
          center.dy - waist,
          center.dx,
          center.dy - reach,
        )
        ..close(),
      back,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(AppLogoPainter oldDelegate) =>
      oldDelegate.background != background ||
      oldDelegate.foreground != foreground ||
      oldDelegate.radius != radius;
}
