import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A sliding pill indicator with a liquid stretch-and-wall-squash animation
/// that never overflows its container bounds.
class LiquidPillIndicator extends StatefulWidget {
  final int itemCount;
  final int selectedIndex;
  final BorderRadius borderRadius;
  final Color color;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final Duration duration;

  const LiquidPillIndicator({
    super.key,
    required this.itemCount,
    required this.selectedIndex,
    required this.borderRadius,
    required this.color,
    this.border,
    this.boxShadow,
    this.duration = const Duration(milliseconds: 440),
  });

  @override
  State<LiquidPillIndicator> createState() => _LiquidPillIndicatorState();
}

class _LiquidPillIndicatorState extends State<LiquidPillIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  late double _fromLeft;
  late double _fromRight;
  late double _toLeft;
  late double _toRight;
  bool _movingRight = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _fromLeft = widget.selectedIndex.toDouble();
    _fromRight = _fromLeft + 1.0;
    _toLeft = _fromLeft;
    _toRight = _fromRight;
    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(covariant LiquidPillIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      final (currentLeft, currentRight) = _evaluateEdges(_controller.value);
      _fromLeft = currentLeft;
      _fromRight = currentRight;
      _toLeft = widget.selectedIndex.toDouble();
      _toRight = _toLeft + 1.0;
      _movingRight = _toLeft >= _fromLeft;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  (double, double) _evaluateEdges(double t) {
    if (t >= 1.0) {
      return (_toLeft, _toRight);
    }

    // Leading edge arrives at the wall first (t = 0.62) and stops cleanly.
    final double leadProgress =
        Curves.easeOutCubic.transform((t / 0.62).clamp(0.0, 1.0));
    // Trailing edge lags slightly behind to create liquid elongation.
    final double trailProgress =
        Curves.easeInOutCubic.transform((t / 0.72).clamp(0.0, 1.0));

    // Once the leading edge hits the wall, the trailing edge compresses
    // inward and rebounds back like liquid hitting a solid boundary.
    final double impactT = ((t - 0.60) / 0.40).clamp(0.0, 1.0);
    final double wallSquash =
        math.sin(impactT * math.pi) * (1.0 - impactT * 0.35) * 0.16;

    double left;
    double right;

    if (_movingRight) {
      right = _fromRight + (_toRight - _fromRight) * leadProgress;
      left = _fromLeft + (_toLeft - _fromLeft) * trailProgress + wallSquash;
      left = left.clamp(0.0, right - 0.55);
    } else {
      left = _fromLeft + (_toLeft - _fromLeft) * leadProgress;
      right = _fromRight + (_toRight - _fromRight) * trailProgress - wallSquash;
      right = right.clamp(left + 0.55, widget.itemCount.toDouble());
    }

    return (
      left.clamp(0.0, widget.itemCount.toDouble()),
      right.clamp(0.0, widget.itemCount.toDouble()),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount <= 0) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = constraints.maxWidth / widget.itemCount;
        final double itemHeight = constraints.maxHeight;

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final (leftUnit, rightUnit) = _evaluateEdges(_controller.value);
            final double leftPx = leftUnit * itemWidth;
            final double widthPx =
                ((rightUnit - leftUnit) * itemWidth).clamp(0.0, constraints.maxWidth - leftPx);

            return Stack(
              children: [
                Positioned(
                  left: leftPx,
                  top: 0,
                  width: widthPx,
                  height: itemHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      color: widget.color,
                      borderRadius: widget.borderRadius,
                      border: widget.border,
                      boxShadow: widget.boxShadow,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
