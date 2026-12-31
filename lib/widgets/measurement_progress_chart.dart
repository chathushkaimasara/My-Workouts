import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/workout_models.dart';

/// Lightweight interactive progress chart for body and muscle measurements.
/// Avoids heavyweight animation controllers per list item and disposes its own
/// [ValueNotifier] cleanly so scrubbing causes minimal repaints.
class MeasurementProgressChart extends StatefulWidget {
  final List<MeasurementRecord> records;
  final String unit;
  final Color accentColor;
  final Color textColor;
  final Color subTextColor;
  final Color surfaceColor;
  final double height;
  final String emptyHint;

  const MeasurementProgressChart({
    super.key,
    required this.records,
    required this.unit,
    required this.accentColor,
    required this.textColor,
    required this.subTextColor,
    required this.surfaceColor,
    this.height = 112,
    this.emptyHint = 'Log measurements to chart progress',
  });

  @override
  State<MeasurementProgressChart> createState() =>
      _MeasurementProgressChartState();
}

class _MeasurementProgressChartState extends State<MeasurementProgressChart> {
  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  final ValueNotifier<int?> _selectedIndex = ValueNotifier<int?>(null);

  @override
  void didUpdateWidget(covariant MeasurementProgressChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex.value != null &&
        _selectedIndex.value! >= widget.records.length) {
      _selectedIndex.value = null;
    }
  }

  @override
  void dispose() {
    _selectedIndex.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) =>
      '${_months[date.month - 1]} ${date.day}';

  String _formatValue(double v) {
    final double rounded = (v * 10.0).round() / 10.0;
    if ((rounded - rounded.roundToDouble()).abs() < 0.001) {
      return rounded.round().toString();
    }
    return rounded.toStringAsFixed(1);
  }

  void _updateScrub(double localX, double width) {
    final int count = widget.records.length;
    if (count == 0) return;
    if (count == 1) {
      _selectedIndex.value = 0;
      return;
    }
    const double padH = 10.0;
    final double usable = math.max(1.0, width - padH * 2);
    final double t = ((localX - padH) / usable).clamp(0.0, 1.0);
    final int idx = (t * (count - 1)).round().clamp(0, count - 1);
    if (_selectedIndex.value != idx) {
      HapticFeedback.selectionClick();
      _selectedIndex.value = idx;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<MeasurementRecord> records = widget.records;
    if (records.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: widget.surfaceColor.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.show_chart_rounded,
                size: 16,
                color: widget.subTextColor.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  widget.emptyHint,
                  style: TextStyle(
                    color: widget.subTextColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }

    double minVal = records.first.value;
    double maxVal = records.first.value;
    for (final rec in records) {
      if (rec.value < minVal) minVal = rec.value;
      if (rec.value > maxVal) maxVal = rec.value;
    }
    final double netDiff = records.last.value - records.first.value;
    final String netSign = netDiff >= 0 ? '+' : '';
    final String netLabel = records.length >= 2
        ? 'Net $netSign${_formatValue(netDiff)} ${widget.unit}'
        : 'Baseline ${_formatValue(records.last.value)} ${widget.unit}';

    return SizedBox(
      height: widget.height,
      child: ValueListenableBuilder<int?>(
        valueListenable: _selectedIndex,
        builder: (context, activeIdx, _) {
          final MeasurementRecord? inspected =
              activeIdx != null && activeIdx < records.length
                  ? records[activeIdx]
                  : null;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      inspected != null
                          ? '${_formatValue(inspected.value)} ${widget.unit} • ${_formatDate(inspected.date)}'
                          : 'Progress (${records.length} ${records.length == 1 ? "entry" : "entries"})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: inspected != null
                            ? widget.textColor
                            : widget.subTextColor,
                        fontSize: 11,
                        fontWeight:
                            inspected != null ? FontWeight.w700 : FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      records.length >= 2
                          ? 'Range ${_formatValue(minVal)}–${_formatValue(maxVal)} ${widget.unit}'
                          : netLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: widget.subTextColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final double chartWidth = constraints.maxWidth;
                    final double chartHeight = math.max(24.0, constraints.maxHeight);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) =>
                          _updateScrub(d.localPosition.dx, chartWidth),
                      onHorizontalDragStart: (d) =>
                          _updateScrub(d.localPosition.dx, chartWidth),
                      onHorizontalDragUpdate: (d) =>
                          _updateScrub(d.localPosition.dx, chartWidth),
                      onHorizontalDragEnd: (_) => _selectedIndex.value = null,
                      onHorizontalDragCancel: () => _selectedIndex.value = null,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size(chartWidth, chartHeight),
                          painter: _MeasurementChartPainter(
                            records: records,
                            dataLength: records.length,
                            latestValue: records.last.value,
                            firstValue: records.first.value,
                            selectedIndex: activeIdx,
                            accentColor: widget.accentColor,
                            subTextColor: widget.subTextColor,
                            surfaceColor: widget.surfaceColor,
                            minVal: minVal,
                            maxVal: maxVal,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      _formatDate(records.first.date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: widget.subTextColor.withValues(alpha: 0.78),
                        fontSize: 10,
                      ),
                    ),
                  ),
                  if (records.length >= 2) ...[
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        netLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: widget.accentColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ] else
                    const Spacer(),
                  Flexible(
                    child: Text(
                      records.length >= 2
                          ? _formatDate(records.last.date)
                          : 'Latest',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: widget.subTextColor.withValues(alpha: 0.78),
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MeasurementChartPainter extends CustomPainter {
  final List<MeasurementRecord> records;
  final int dataLength;
  final double latestValue;
  final double firstValue;
  final int? selectedIndex;
  final Color accentColor;
  final Color subTextColor;
  final Color surfaceColor;
  final double minVal;
  final double maxVal;

  const _MeasurementChartPainter({
    required this.records,
    required this.dataLength,
    required this.latestValue,
    required this.firstValue,
    required this.selectedIndex,
    required this.accentColor,
    required this.subTextColor,
    required this.surfaceColor,
    required this.minVal,
    required this.maxVal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double padH = 10.0;
    const double padTop = 8.0;
    const double padBottom = 8.0;

    final double plotW = math.max(1.0, size.width - padH * 2);
    final double plotH = math.max(1.0, size.height - padTop - padBottom);

    // Subtle horizontal guide lines
    final Paint gridPaint = Paint()
      ..color = subTextColor.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;
    for (int i = 0; i < 3; i++) {
      final double y = padTop + plotH * (i / 2.0);
      canvas.drawLine(
        Offset(padH, y),
        Offset(size.width - padH, y),
        gridPaint,
      );
    }

    final int n = records.length;
    if (n == 0) return;

    final double span = (maxVal - minVal).abs();
    final double effectiveMin = span < 1e-4 ? minVal - 1.0 : minVal - span * 0.14;
    final double effectiveMax = span < 1e-4 ? maxVal + 1.0 : maxVal + span * 0.14;
    final double range = math.max(1e-4, effectiveMax - effectiveMin);

    final List<Offset> points = List<Offset>.generate(n, (i) {
      final double x = n == 1
          ? padH + plotW * 0.5
          : padH + (i / (n - 1)) * plotW;
      final double normY = (records[i].value - effectiveMin) / range;
      final double y = padTop + plotH * (1.0 - normY.clamp(0.0, 1.0));
      return Offset(x, y);
    });

    if (n >= 2) {
      final Path linePath = _buildSmoothLine(points);
      final Path fillPath = Path.from(linePath)
        ..lineTo(points.last.dx, padTop + plotH)
        ..lineTo(points.first.dx, padTop + plotH)
        ..close();

      final Paint fillPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, padTop),
          Offset(0, padTop + plotH),
          [
            accentColor.withValues(alpha: 0.24),
            accentColor.withValues(alpha: 0.01),
          ],
        );
      canvas.drawPath(fillPath, fillPaint);

      final Paint strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = accentColor;
      canvas.drawPath(linePath, strokePaint);
    } else {
      // Single point horizontal baseline dashed-feel guide
      canvas.drawLine(
        Offset(padH, points.first.dy),
        Offset(size.width - padH, points.first.dy),
        Paint()
          ..color = accentColor.withValues(alpha: 0.32)
          ..strokeWidth = 1.4,
      );
    }

    // Active scrub hairline
    if (selectedIndex != null && selectedIndex! < n) {
      final Offset p = points[selectedIndex!];
      canvas.drawLine(
        Offset(p.dx, padTop - 2),
        Offset(p.dx, padTop + plotH + 2),
        Paint()
          ..color = accentColor.withValues(alpha: 0.45)
          ..strokeWidth = 1.1,
      );
    }

    // Data point dots
    final Paint dotFill = Paint()..color = accentColor;
    final Paint dotHalo = Paint()..color = surfaceColor;
    final int step = n <= 16 ? 1 : (n / 12).ceil();
    for (int i = 0; i < n; i++) {
      final bool isSelected = i == selectedIndex;
      final bool isLast = i == n - 1;
      if (!isSelected && !isLast && i % step != 0) continue;

      final double r = isSelected ? 5.0 : (isLast ? 4.0 : 2.8);
      canvas.drawCircle(points[i], r + 1.5, dotHalo);
      canvas.drawCircle(points[i], r, dotFill);
    }
  }

  Path _buildSmoothLine(List<Offset> pts) {
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 2) {
      path.lineTo(pts[1].dx, pts[1].dy);
      return path;
    }
    for (int i = 0; i < pts.length - 1; i++) {
      final Offset p0 = i == 0 ? pts[i] : pts[i - 1];
      final Offset p1 = pts[i];
      final Offset p2 = pts[i + 1];
      final Offset p3 = i + 2 < pts.length ? pts[i + 2] : pts[i + 1];

      final double cp1x = p1.dx + (p2.dx - p0.dx) / 6.0;
      final double cp1y = p1.dy + (p2.dy - p0.dy) / 6.0;
      final double cp2x = p2.dx - (p3.dx - p1.dx) / 6.0;
      final double cp2y = p2.dy - (p3.dy - p1.dy) / 6.0;
      path.cubicTo(cp1x, cp1y, cp2x, cp2y, p2.dx, p2.dy);
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _MeasurementChartPainter oldDelegate) {
    if (oldDelegate.dataLength != dataLength ||
        oldDelegate.latestValue != latestValue ||
        oldDelegate.firstValue != firstValue ||
        oldDelegate.minVal != minVal ||
        oldDelegate.maxVal != maxVal ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.subTextColor != subTextColor ||
        oldDelegate.surfaceColor != surfaceColor) {
      return true;
    }
    if (identical(oldDelegate.records, records)) return false;
    for (int i = 0; i < records.length; i++) {
      if (oldDelegate.records[i].value != records[i].value ||
          oldDelegate.records[i].date != records[i].date) {
        return true;
      }
    }
    return false;
  }
}
