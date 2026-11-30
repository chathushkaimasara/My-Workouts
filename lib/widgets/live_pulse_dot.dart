import 'package:flutter/material.dart';

/// A lightweight, zero-rebuild pulsing live indicator dot rendered directly on Canvas.
/// Only ticks when [isAnimating] is true and repaints in an isolated [RepaintBoundary].
class LivePulseDot extends StatefulWidget {
  final Color color;
  final double size;
  final bool isAnimating;

  const LivePulseDot({
    super.key,
    required this.color,
    this.size = 8.0,
    this.isAnimating = true,
  });

  @override
  State<LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<LivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant LivePulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isAnimating != widget.isAnimating) {
      if (widget.isAnimating) {
        _controller.repeat();
      } else {
        _controller.stop();
        _controller.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isAnimating) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size * 2.4,
        height: widget.size * 2.4,
        child: CustomPaint(
          painter: _LivePulsePainter(
            animation: _controller,
            color: widget.color,
            dotSize: widget.size,
          ),
        ),
      ),
    );
  }
}

class _LivePulsePainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;
  final double dotSize;

  _LivePulsePainter({
    required this.animation,
    required this.color,
    required this.dotSize,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double baseRadius = dotSize * 0.5;
    final double v = animation.value;
    final double t = Curves.easeOut.transform(v);
    final double ringScale = 0.8 + t * 1.4;
    final double ringOpacity = (1.0 - t) * 0.65;
    final double coreScale = 0.92 + (0.16 * (1.0 - (2 * v - 1.0).abs()));

    canvas.drawCircle(
      center,
      baseRadius * ringScale,
      Paint()..color = color.withValues(alpha: ringOpacity),
    );
    canvas.drawCircle(
      center,
      baseRadius * coreScale,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _LivePulsePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dotSize != dotSize ||
      oldDelegate.animation != animation;
}
