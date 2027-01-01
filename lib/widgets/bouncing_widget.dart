import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BouncingWidget extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final GestureTapDownCallback? onTapDown;
  final double pressedScale;
  final double releaseOvershoot;

  const BouncingWidget({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onTapDown,
    this.pressedScale = 0.88,
    this.releaseOvershoot = 1.055,
  });

  @override
  State<BouncingWidget> createState() => _BouncingWidgetState();
}

class _BouncingWidgetState extends State<BouncingWidget>
    with SingleTickerProviderStateMixin {
  static const double _pressBreakpoint = 0.30;

  AnimationController? _controller;
  double _reboundStartScale = 1.0;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  AnimationController _ensureController() {
    return _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  void _tapDown(TapDownDetails details) {
    widget.onTapDown?.call(details);
    final bool firstInit = _controller == null;
    final AnimationController c = _ensureController();
    c.stop();
    c.value = 0.0;
    _reboundStartScale = 1.0;
    if (firstInit) {
      setState(() {});
    }
    c.animateTo(
      _pressBreakpoint,
      duration: const Duration(milliseconds: 70),
      curve: Curves.easeOutCubic,
    );
  }

  void _tapUp(TapUpDetails details) {
    final bool firstInit = _controller == null;
    final AnimationController c = _ensureController();
    final double current = _evaluateScale();
    _reboundStartScale = current >= 0.999 ? widget.pressedScale : current;
    c.value = _pressBreakpoint;
    if (firstInit) {
      setState(() {});
    }
    c.animateTo(
      1.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.linear,
    );
    // Fire immediately with 0ms artificial delay so popups & navigation respond instantly.
    widget.onTap?.call();
  }

  void _tapCancel() {
    final AnimationController? c = _controller;
    if (c != null && c.value > 0.0) {
      c.animateTo(
        0.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
      );
    }
  }

  double _evaluateScale() {
    final AnimationController? c = _controller;
    if (c == null) return 1.0;
    final double v = c.value;
    if (v <= 0.0 || v >= 1.0) return 1.0;

    if (v <= _pressBreakpoint) {
      final double localT = Curves.easeOutCubic.transform(v / _pressBreakpoint);
      return lerpDouble(1.0, widget.pressedScale, localT)!;
    }

    final double r = (v - _pressBreakpoint) / (1.0 - _pressBreakpoint);
    final double settleDip = 1.0 - (widget.releaseOvershoot - 1.0) * 0.28;
    if (r < 0.42) {
      final double localT = Curves.easeOutCubic.transform(r / 0.42);
      return lerpDouble(_reboundStartScale, widget.releaseOvershoot, localT)!;
    } else if (r < 0.76) {
      final double localT = Curves.easeInOutSine.transform((r - 0.42) / 0.34);
      return lerpDouble(widget.releaseOvershoot, settleDip, localT)!;
    } else {
      final double localT = Curves.easeOutSine.transform((r - 0.76) / 0.24);
      return lerpDouble(settleDip, 1.0, localT)!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? c = _controller;
    if (c == null) {
      return GestureDetector(
        onTapDown: _tapDown,
        onTapUp: _tapUp,
        onTapCancel: _tapCancel,
        onLongPress: widget.onLongPress,
        behavior: HitTestBehavior.opaque,
        child: widget.child,
      );
    }

    return GestureDetector(
      onTapDown: _tapDown,
      onTapUp: _tapUp,
      onTapCancel: _tapCancel,
      onLongPress: widget.onLongPress,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: c,
        builder: (context, child) {
          final double scale = _evaluateScale();
          if (scale == 1.0) return child!;
          return Transform.scale(
            scale: scale,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Shared signature floating `+` button with press squash, elastic pop,
/// quarter-turn `+` icon twist, and expanding halo pulse on tap.
class BouncyPlusFab extends StatefulWidget {
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;
  final double size;
  final IconData icon;
  final double iconSize;
  final bool spinOnTap;

  const BouncyPlusFab({
    super.key,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
    this.size = 60,
    this.icon = Icons.add,
    this.iconSize = 30,
    this.spinOnTap = true,
  });

  @override
  State<BouncyPlusFab> createState() => _BouncyPlusFabState();
}

class _BouncyPlusFabState extends State<BouncyPlusFab>
    with SingleTickerProviderStateMixin {
  static const double _pressBreakpoint = 0.28;

  AnimationController? _controller;
  int _spinSteps = 0;
  double _reboundStart = 1.0;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  AnimationController _ensureController() {
    return _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  double _currentScale() {
    final AnimationController? c = _controller;
    if (c == null) return 1.0;
    final double v = c.value;
    if (v <= 0.0 || v >= 1.0) return 1.0;

    if (v <= _pressBreakpoint) {
      return lerpDouble(
        1.0,
        0.80,
        Curves.easeOutCubic.transform(v / _pressBreakpoint),
      )!;
    }

    final double r = (v - _pressBreakpoint) / (1.0 - _pressBreakpoint);
    if (r < 0.38) {
      return lerpDouble(_reboundStart, 1.14, Curves.easeOutCubic.transform(r / 0.38))!;
    } else if (r < 0.72) {
      return lerpDouble(1.14, 0.96, Curves.easeInOutSine.transform((r - 0.38) / 0.34))!;
    } else {
      return lerpDouble(0.96, 1.0, Curves.easeOutSine.transform((r - 0.72) / 0.28))!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget fabBox = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Center(
        child: widget.spinOnTap
            ? AnimatedRotation(
                turns: _spinSteps * 0.25,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                child: Icon(widget.icon, color: widget.iconColor, size: widget.iconSize),
              )
            : Icon(widget.icon, color: widget.iconColor, size: widget.iconSize),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        final bool firstInit = _controller == null;
        final c = _ensureController();
        c.stop();
        c.value = 0.0;
        _reboundStart = 1.0;
        if (firstInit) setState(() {});
        c.animateTo(
          _pressBreakpoint,
          duration: const Duration(milliseconds: 70),
          curve: Curves.easeOutCubic,
        );
      },
      onTapUp: (_) {
        HapticFeedback.lightImpact();
        final c = _ensureController();
        final double current = _currentScale();
        _reboundStart = current >= 0.999 ? 0.80 : current;
        c.value = _pressBreakpoint;
        setState(() => _spinSteps++);
        c.animateTo(
          1.0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.linear,
        );
        widget.onTap();
      },
      onTapCancel: () {
        final c = _controller;
        if (c != null && c.value > 0.0) {
          c.animateTo(
            0.0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
          );
        }
      },
      child: _controller == null
          ? fabBox
          : AnimatedBuilder(
              animation: _controller!,
              builder: (context, child) {
                final double scale = _currentScale();
                final double v = _controller!.value;
                final double pulseT = v > _pressBreakpoint && v < 1.0
                    ? (v - _pressBreakpoint) / (1.0 - _pressBreakpoint)
                    : 0.0;
                final bool showRing = pulseT > 0.0 && pulseT < 0.95;

                return Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    if (showRing)
                      Transform.scale(
                        scale: 1.0 + 0.38 * Curves.easeOutCubic.transform(pulseT),
                        child: Container(
                          width: widget.size,
                          height: widget.size,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: widget.backgroundColor.withValues(
                                alpha: ((1.0 - pulseT) * 0.48).clamp(0.0, 1.0),
                              ),
                              width: 2.0 * (1.0 - pulseT * 0.6),
                            ),
                          ),
                        ),
                      ),
                    Transform.scale(
                      scale: scale,
                      child: child,
                    ),
                  ],
                );
              },
              child: fabBox,
            ),
    );
  }
}

/// Interactive wrapper that squashes/overshoots cleanly AND adds a crisp
/// rotational kick (e.g. +90° for `+` icons or playful tilt for action buttons).
class BouncyActionButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;
  final double releaseOvershoot;
  final double twistTurns;
  final bool cumulativeTwist;

  const BouncyActionButton({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.82,
    this.releaseOvershoot = 1.14,
    this.twistTurns = 0.25,
    this.cumulativeTwist = true,
  });

  @override
  State<BouncyActionButton> createState() => _BouncyActionButtonState();
}

class _BouncyActionButtonState extends State<BouncyActionButton>
    with SingleTickerProviderStateMixin {
  AnimationController? _kickController;
  int _steps = 0;

  @override
  void dispose() {
    _kickController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BouncingWidget(
      pressedScale: widget.pressedScale,
      releaseOvershoot: widget.releaseOvershoot,
      onTap: () {
        if (widget.cumulativeTwist) {
          setState(() => _steps++);
        } else {
          final firstInit = _kickController == null;
          _kickController ??= AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 280),
          );
          if (firstInit) setState(() {});
          _kickController!.forward(from: 0.0);
        }
        widget.onTap();
      },
      child: widget.cumulativeTwist
          ? (_steps == 0
              ? widget.child
              : AnimatedRotation(
                  turns: _steps * widget.twistTurns,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutBack,
                  child: widget.child,
                ))
          : (_kickController == null
              ? widget.child
              : AnimatedBuilder(
                  animation: _kickController!,
                  builder: (context, child) {
                    final double v = _kickController!.value;
                    if (v <= 0.0 || v >= 1.0) return child!;
                    final double angle =
                        math.sin(v * math.pi) * (1.0 - v * 0.3) * widget.twistTurns * 2 * math.pi;
                    return Transform.rotate(angle: angle, child: child);
                  },
                  child: widget.child,
                )),
    );
  }
}
