import 'package:flutter/material.dart';

/// A lightweight, battery-friendly pulsing live indicator dot with an expanding
/// concentric halo ring. Only ticks when [isAnimating] is true.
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
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size * 2.4,
        height: widget.size * 2.4,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final double t = Curves.easeOut.transform(_controller.value);
            final double ringScale = 0.8 + t * 1.4;
            final double ringOpacity = (1.0 - t) * 0.65;
            final double coreScale = 0.92 + (0.16 * (1.0 - (2 * _controller.value - 1.0).abs()));

            return Stack(
              alignment: Alignment.center,
              children: [
                Transform.scale(
                  scale: ringScale,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: ringOpacity),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Transform.scale(
                  scale: coreScale,
                  child: child,
                ),
              ],
            );
          },
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
