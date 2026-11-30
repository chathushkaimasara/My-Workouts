import 'package:flutter/material.dart';

/// Monochrome theme-matched heart icon with an ECG pulse cutout used across Health Sync surfaces.
class HealthHeartIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const HealthHeartIcon({
    super.key,
    this.size = 24,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final Color resolvedColor = color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _HealthHeartPainter(color: resolvedColor),
        ),
      ),
    );
  }
}

class _HealthHeartPainter extends CustomPainter {
  final Color color;

  const _HealthHeartPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final double scaleX = size.width / 24.0;
    final double scaleY = size.height / 24.0;
    final double scale = scaleX < scaleY ? scaleX : scaleY;

    canvas.save();
    canvas.scale(scale, scale);

    // Offscreen layer so the ECG pulse stroke cleanly punches out of the heart fill
    canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());

    final Path heartPath = Path()
      ..moveTo(12.0, 21.2)
      ..cubicTo(10.4, 20.0, 2.5, 14.5, 2.5, 8.9)
      ..cubicTo(2.5, 5.4, 5.3, 3.2, 8.3, 3.2)
      ..cubicTo(10.2, 3.2, 11.4, 4.3, 12.0, 5.8)
      ..cubicTo(12.6, 4.3, 13.8, 3.2, 15.7, 3.2)
      ..cubicTo(18.7, 3.2, 21.5, 5.4, 21.5, 8.9)
      ..cubicTo(21.5, 14.5, 13.6, 20.0, 12.0, 21.2)
      ..close();

    canvas.drawPath(
      heartPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    final Path pulseCutout = Path()
      ..moveTo(1.2, 12.1)
      ..lineTo(7.4, 12.1)
      ..lineTo(9.3, 8.5)
      ..lineTo(11.6, 15.7)
      ..lineTo(13.9, 10.1)
      ..lineTo(15.4, 12.1)
      ..lineTo(22.8, 12.1);

    canvas.drawPath(
      pulseCutout,
      Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HealthHeartPainter oldDelegate) =>
      oldDelegate.color != color;
}
