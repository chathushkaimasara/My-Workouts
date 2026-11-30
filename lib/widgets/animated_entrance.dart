import 'dart:async';
import 'package:flutter/material.dart';

/// Lightweight staggered entrance animation driven by a single [AnimationController].
/// Consolidates fade, fractional slide, and optional scale transitions without
/// allocating multiple nested implicit animation controllers per list item.
class AnimatedEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final double slideOffset;
  final double horizontalOffset;
  final double beginScale;
  final bool animate;

  const AnimatedEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.delay = const Duration(milliseconds: 45),
    this.duration = const Duration(milliseconds: 360),
    this.curve = Curves.easeOutCubic,
    this.slideOffset = 24.0,
    this.horizontalOffset = 0.0,
    this.beginScale = 1.0,
    this.animate = true,
  });

  @override
  State<AnimatedEntrance> createState() => _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<AnimatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  late final Animation<Offset> _slideAnimation;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    _slideAnimation = Tween<Offset>(
      begin: Offset(widget.horizontalOffset / 100.0, widget.slideOffset / 100.0),
      end: Offset.zero,
    ).animate(_curved);

    if (!widget.animate) {
      _controller.value = 1.0;
      return;
    }

    // Clamp stagger depth so recycled list rows further down never appear delayed.
    final int clampedIndex = widget.index.clamp(0, 6);
    final int staggerMs = widget.delay.inMilliseconds * clampedIndex;
    if (staggerMs <= 0) {
      _controller.forward();
    } else {
      _timer = Timer(Duration(milliseconds: staggerMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget body = SlideTransition(
      position: _slideAnimation,
      child: widget.child,
    );
    if (widget.beginScale != 1.0) {
      body = ScaleTransition(
        scale: Tween<double>(begin: widget.beginScale, end: 1.0).animate(_curved),
        child: body,
      );
    }
    return FadeTransition(
      opacity: _curved,
      child: body,
    );
  }
}

/// Spring pop-in entrance driven by a single controller for FABs, badges, and pills.
class SpringScaleIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final double beginScale;

  const SpringScaleIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.curve = Curves.easeOutBack,
    this.beginScale = 0.72,
  });

  @override
  State<SpringScaleIn> createState() => _SpringScaleInState();
}

class _SpringScaleInState extends State<SpringScaleIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _scaleCurve;
  late final CurvedAnimation _fadeCurve;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _scaleCurve = CurvedAnimation(parent: _controller, curve: widget.curve);
    _fadeCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
    );

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scaleCurve.dispose();
    _fadeCurve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeCurve,
      child: ScaleTransition(
        scale: Tween<double>(begin: widget.beginScale, end: 1.0).animate(_scaleCurve),
        child: widget.child,
      ),
    );
  }
}
