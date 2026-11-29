import 'package:flutter/material.dart';

/// Crisp side-profile athletic running shoe icon shared across navigation bar,
/// running controls, and progress run history cards.
class RunningShoeIcon extends StatelessWidget {
  final Color color;
  final double size;

  const RunningShoeIcon({
    super.key,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _RunningShoePainter(color),
    );
  }
}

class _RunningShoePainter extends CustomPainter {
  final Color color;
  const _RunningShoePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Paint fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final Path upper = Path()
      ..moveTo(w * 0.10, h * 0.63)
      ..lineTo(w * 0.14, h * 0.34)
      ..quadraticBezierTo(w * 0.18, h * 0.30, w * 0.24, h * 0.36)
      ..quadraticBezierTo(w * 0.33, h * 0.44, w * 0.41, h * 0.34)
      ..lineTo(w * 0.45, h * 0.29)
      ..quadraticBezierTo(w * 0.48, h * 0.27, w * 0.51, h * 0.31)
      ..lineTo(w * 0.67, h * 0.47)
      ..quadraticBezierTo(w * 0.87, h * 0.50, w * 0.92, h * 0.59)
      ..quadraticBezierTo(w * 0.94, h * 0.64, w * 0.88, h * 0.65)
      ..lineTo(w * 0.10, h * 0.65)
      ..close();

    canvas.drawPath(upper, fillPaint);

    final Path sole = Path()
      ..moveTo(w * 0.08, h * 0.70)
      ..lineTo(w * 0.89, h * 0.70)
      ..quadraticBezierTo(w * 0.94, h * 0.70, w * 0.93, h * 0.74)
      ..quadraticBezierTo(w * 0.90, h * 0.79, w * 0.77, h * 0.79)
      ..lineTo(w * 0.13, h * 0.79)
      ..quadraticBezierTo(w * 0.07, h * 0.79, w * 0.08, h * 0.70)
      ..close();

    canvas.drawPath(sole, fillPaint);

    final Paint strokePaint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    canvas.drawLine(
      Offset(w * 0.05, h * 0.50),
      Offset(w * 0.10, h * 0.50),
      strokePaint,
    );
    canvas.drawLine(
      Offset(w * 0.02, h * 0.60),
      Offset(w * 0.07, h * 0.60),
      strokePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RunningShoePainter oldDelegate) =>
      oldDelegate.color != color;
}
