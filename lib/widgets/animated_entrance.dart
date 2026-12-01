import 'dart:async';
import 'package:flutter/material.dart';

/// Lightweight staggered entrance animation driven by a single [AnimationController].
/// Releases transition wrappers once settled so scrolled lists & cards incur zero
/// ongoing saveLayer overhead.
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
    this.delay = const Duration(milliseconds: 28),
    this.duration = const Duration(milliseconds: 280),
    this.curve = const Cubic(0.16, 1.0, 0.3, 1.0),
    this.slideOffset = 20.0,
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
  late final CurvedAnimation _fadeCurved;
  late final Animation<Offset> _slideAnimation;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    _fadeCurved = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.52, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: Offset(widget.horizontalOffset / 100.0, widget.slideOffset / 100.0),
      end: Offset.zero,
    ).animate(_curved);

    _controller.addStatusListener(_onStatusChanged);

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

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.removeStatusListener(_onStatusChanged);
    _fadeCurved.dispose();
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate || _controller.isCompleted) {
      return widget.child;
    }

    Widget body = SlideTransition(
      position: _slideAnimation,
      child: RepaintBoundary(child: widget.child),
    );
    if (widget.beginScale != 1.0) {
      body = ScaleTransition(
        scale: Tween<double>(begin: widget.beginScale, end: 1.0).animate(_curved),
        child: body,
      );
    }
    return FadeTransition(
      opacity: _fadeCurved,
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
    this.duration = const Duration(milliseconds: 340),
    this.curve = Curves.easeOutBack,
    this.beginScale = 0.78,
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
      curve: const Interval(0.0, 0.48, curve: Curves.easeOut),
    );
    _controller.addStatusListener(_onStatusChanged);

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.removeStatusListener(_onStatusChanged);
    _scaleCurve.dispose();
    _fadeCurve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isCompleted) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _fadeCurve,
      child: ScaleTransition(
        scale: Tween<double>(begin: widget.beginScale, end: 1.0).animate(_scaleCurve),
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

/// GPU-light animated value/badge swapper with crisp scale + fade settle.
class MicroValueSwitcher extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final Alignment alignment;
  final double beginScale;

  const MicroValueSwitcher({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 210),
    this.alignment = Alignment.centerLeft,
    this.beginScale = 0.90,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: const Cubic(0.16, 1.0, 0.3, 1.0),
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        children: <Widget>[
          ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
        ),
        child: ScaleTransition(
          scale: Tween<double>(begin: beginScale, end: 1.0).animate(animation),
          alignment: alignment,
          child: child,
        ),
      ),
      child: child,
    );
  }
}
