import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/workout_models.dart';

/// Draws a GPS route polyline onto a clean dark/light canvas with zero network usage.
class RoutePreviewCanvas extends StatelessWidget {
  final List<RunPoint> points;
  final Color routeColor;
  final Color gridColor;
  final bool showGrid;
  final double strokeWidth;
  final EdgeInsets padding;

  const RoutePreviewCanvas({
    super.key,
    required this.points,
    required this.routeColor,
    required this.gridColor,
    this.showGrid = true,
    this.strokeWidth = 3.5,
    this.padding = const EdgeInsets.all(24),
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _RoutePreviewPainter(
          points: points,
          routeColor: routeColor,
          gridColor: gridColor,
          showGrid: showGrid,
          strokeWidth: strokeWidth,
          padding: padding,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _RoutePreviewPainter extends CustomPainter {
  final List<RunPoint> points;
  final Color routeColor;
  final Color gridColor;
  final bool showGrid;
  final double strokeWidth;
  final EdgeInsets padding;

  _RoutePreviewPainter({
    required this.points,
    required this.routeColor,
    required this.gridColor,
    required this.showGrid,
    required this.strokeWidth,
    required this.padding,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final Paint gridPaint = Paint()
        ..color = gridColor
        ..strokeWidth = 0.8;

      const double step = 36.0;
      for (double x = 0; x <= size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = 0; y <= size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }

    if (points.isEmpty) return;

    final Rect drawRect = Rect.fromLTWH(
      padding.left,
      padding.top,
      (size.width - padding.horizontal).clamp(1.0, size.width),
      (size.height - padding.vertical).clamp(1.0, size.height),
    );

    if (points.length == 1) {
      final Offset center = drawRect.center;
      canvas.drawCircle(
        center,
        strokeWidth * 3.0,
        Paint()..color = routeColor.withValues(alpha: 0.22),
      );
      canvas.drawCircle(
        center,
        strokeWidth * 1.3,
        Paint()..color = routeColor,
      );
      return;
    }

    double minLat = points.first.lat;
    double maxLat = points.first.lat;
    double minLng = points.first.lng;
    double maxLng = points.first.lng;

    for (final p in points) {
      if (p.lat < minLat) minLat = p.lat;
      if (p.lat > maxLat) maxLat = p.lat;
      if (p.lng < minLng) minLng = p.lng;
      if (p.lng > maxLng) maxLng = p.lng;
    }

    final double latSpan = (maxLat - minLat).abs();
    final double lngSpan = (maxLng - minLng).abs();
    final double midLatRad = ((minLat + maxLat) * 0.5) * math.pi / 180.0;
    final double cosLat = math.cos(midLatRad).abs().clamp(0.2, 1.0);

    final double adjLngSpan = lngSpan * cosLat;
    final double effectiveLatSpan = latSpan < 0.00015 ? 0.00015 : latSpan;
    final double effectiveLngSpan = adjLngSpan < 0.00015 ? 0.00015 : adjLngSpan;

    final double scaleX = drawRect.width / effectiveLngSpan;
    final double scaleY = drawRect.height / effectiveLatSpan;
    final double scale = math.min(scaleX, scaleY);

    final double contentW = adjLngSpan * scale;
    final double contentH = latSpan * scale;
    final double offsetX = drawRect.left + (drawRect.width - contentW) / 2.0;
    final double offsetY = drawRect.top + (drawRect.height - contentH) / 2.0;

    Offset project(RunPoint p) {
      final double x = offsetX + ((p.lng - minLng) * cosLat) * scale;
      final double y = offsetY + (maxLat - p.lat) * scale;
      return Offset(x, y);
    }

    final Path path = Path();
    final Offset first = project(points.first);
    path.moveTo(first.dx, first.dy);
    const int maxDrawnPoints = 140;
    if (points.length <= maxDrawnPoints) {
      for (int i = 1; i < points.length; i++) {
        final Offset pt = project(points[i]);
        path.lineTo(pt.dx, pt.dy);
      }
    } else {
      final double step = (points.length - 1) / (maxDrawnPoints - 1);
      for (int i = 1; i < maxDrawnPoints - 1; i++) {
        final int idx = (i * step).round().clamp(1, points.length - 2);
        final Offset pt = project(points[idx]);
        path.lineTo(pt.dx, pt.dy);
      }
      final Offset endPt = project(points.last);
      path.lineTo(endPt.dx, endPt.dy);
    }

    // Outer glow
    canvas.drawPath(
      path,
      Paint()
        ..color = routeColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    // Core path
    canvas.drawPath(
      path,
      Paint()
        ..color = routeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    // Start marker
    canvas.drawCircle(
      first,
      strokeWidth * 1.1,
      Paint()..color = routeColor.withValues(alpha: 0.7),
    );

    // End / current marker
    final Offset last = project(points.last);
    canvas.drawCircle(
      last,
      strokeWidth * 2.4,
      Paint()..color = routeColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      last,
      strokeWidth * 1.25,
      Paint()..color = routeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _RoutePreviewPainter oldDelegate) {
    if (identical(oldDelegate.points, points) &&
        oldDelegate.routeColor == routeColor &&
        oldDelegate.gridColor == gridColor &&
        oldDelegate.showGrid == showGrid &&
        oldDelegate.strokeWidth == strokeWidth &&
        oldDelegate.padding == padding) {
      return false;
    }
    return oldDelegate.points.length != points.length ||
        oldDelegate.routeColor != routeColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.padding != padding;
  }
}
