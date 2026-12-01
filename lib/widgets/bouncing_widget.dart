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
    with TickerProviderStateMixin {
  late final AnimationController _pressController;
  late final AnimationController _reboundController;
  double _reboundStartScale = 1.0;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 75),
      reverseDuration: const Duration(milliseconds: 110),
    );
    _reboundController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    _reboundController.dispose();
    super.dispose();
  }

  void _tapDown(TapDownDetails details) {
    widget.onTapDown?.call(details);
    _reboundController.stop();
    _reboundController.value = 0.0;
    _pressController.forward();
  }

  void _tapUp(TapUpDetails details) {
    final double currentScale = _evaluateScale();
    _pressController.value = 0.0;
    _reboundStartScale = currentScale == 1.0 ? widget.pressedScale : currentScale;
    _reboundController.forward(from: 0.0);
    // Fire immediately with 0ms artificial delay so popups & navigation respond instantly.
    widget.onTap?.call();
  }

  void _tapCancel() {
    if (_pressController.value > 0.0) {
      _pressController.reverse();
    }
  }

  double _evaluateScale() {
    if (_reboundController.isAnimating ||
        (_reboundController.value > 0.0 && _reboundController.value < 1.0)) {
      final double t = _reboundController.value;
      final double settleDip = 1.0 - (widget.releaseOvershoot - 1.0) * 0.28;
      if (t < 0.42) {
        final double localT = Curves.easeOutCubic.transform(t / 0.42);
        return lerpDouble(_reboundStartScale, widget.releaseOvershoot, localT)!;
      } else if (t < 0.76) {
        final double localT = Curves.easeInOutSine.transform((t - 0.42) / 0.34);
        return lerpDouble(widget.releaseOvershoot, settleDip, localT)!;
      } else {
        final double localT = Curves.easeOutSine.transform((t - 0.76) / 0.24);
        return lerpDouble(settleDip, 1.0, localT)!;
      }
    }
    if (_pressController.value > 0.0) {
      final double p = Curves.easeOutCubic.transform(_pressController.value);
      return lerpDouble(1.0, widget.pressedScale, p)!;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _tapDown,
      onTapUp: _tapUp,
      onTapCancel: _tapCancel,
      onLongPress: widget.onLongPress,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pressController, _reboundController]),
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

  const BouncyPlusFab({
    super.key,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
    this.size = 60,
  });

  @override
  State<BouncyPlusFab> createState() => _BouncyPlusFabState();
}

class _BouncyPlusFabState extends State<BouncyPlusFab>
    with TickerProviderStateMixin {
  late final AnimationController _pressController;
  late final AnimationController _popController;
  int _spinSteps = 0;
  double _reboundStart = 1.0;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 75),
      reverseDuration: const Duration(milliseconds: 110),
    );
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    _popController.dispose();
    super.dispose();
  }

  double _currentScale() {
    if (_popController.isAnimating ||
        (_popController.value > 0.0 && _popController.value < 1.0)) {
      final double t = _popController.value;
      if (t < 0.38) {
        return lerpDouble(
          _reboundStart,
          1.14,
          Curves.easeOutCubic.transform(t / 0.38),
        )!;
      } else if (t < 0.72) {
        return lerpDouble(
          1.14,
          0.96,
          Curves.easeInOutSine.transform((t - 0.38) / 0.34),
        )!;
      } else {
        return lerpDouble(
          0.96,
          1.0,
          Curves.easeOutSine.transform((t - 0.72) / 0.28),
        )!;
      }
    }
    if (_pressController.value > 0.0) {
      return lerpDouble(
        1.0,
        0.80,
        Curves.easeOutCubic.transform(_pressController.value),
      )!;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        _popController.stop();
        _popController.value = 0.0;
        _pressController.forward();
      },
      onTapUp: (_) {
        HapticFeedback.lightImpact();
        _reboundStart = _currentScale() == 1.0 ? 0.82 : _currentScale();
        _pressController.value = 0.0;
        setState(() => _spinSteps++);
        _popController.forward(from: 0.0);
        widget.onTap();
      },
      onTapCancel: () => _pressController.reverse(),
      child: AnimatedBuilder(
        animation: Listenable.merge([_pressController, _popController]),
        builder: (context, child) {
          final double scale = _currentScale();
          final double pulseT = _popController.value;
          final bool showRing = _popController.isAnimating && pulseT > 0.0 && pulseT < 0.95;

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
        child: Container(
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
            child: AnimatedRotation(
              turns: _spinSteps * 0.25,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Icon(Icons.add, color: widget.iconColor, size: 30),
            ),
          ),
        ),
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
  late final AnimationController _kickController;
  int _steps = 0;

  @override
  void initState() {
    super.initState();
    _kickController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void dispose() {
    _kickController.dispose();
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
          _kickController.forward(from: 0.0);
        }
        widget.onTap();
      },
      child: widget.cumulativeTwist
          ? AnimatedRotation(
              turns: _steps * widget.twistTurns,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              child: widget.child,
            )
          : AnimatedBuilder(
              animation: _kickController,
              builder: (context, child) {
                final double v = _kickController.value;
                if (v <= 0.0 || v >= 1.0) return child!;
                final double angle =
                    math.sin(v * math.pi) * (1.0 - v * 0.3) * widget.twistTurns * 2 * math.pi;
                return Transform.rotate(angle: angle, child: child);
              },
              child: widget.child,
            ),
    );
  }
}
