import 'dart:async';
import 'package:flutter/material.dart';

class BouncingWidget extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final GestureTapDownCallback? onTapDown;
  final double pressedScale;

  const BouncingWidget({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onTapDown,
    this.pressedScale = 0.86,
  });

  @override
  State<BouncingWidget> createState() => _BouncingWidgetState();
}

class _BouncingWidgetState extends State<BouncingWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curvedAnimation;
  late Animation<double> _scaleAnimation;
  Timer? _tapTimer;
  bool _isTapped = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 85),
      reverseDuration: const Duration(milliseconds: 240),
    );
    _curvedAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeOutBack,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: widget.pressedScale)
        .animate(_curvedAnimation);
  }

  @override
  void didUpdateWidget(covariant BouncingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pressedScale != widget.pressedScale) {
      _scaleAnimation = Tween<double>(begin: 1.0, end: widget.pressedScale)
          .animate(_curvedAnimation);
    }
  }

  @override
  void dispose() {
    _tapTimer?.cancel();
    _curvedAnimation.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _tapDown(TapDownDetails details) {
    widget.onTapDown?.call(details);
    _controller.forward();
  }

  void _tapUp(TapUpDetails details) {
    _controller.reverse();
    if (!_isTapped) {
      _isTapped = true;
      _tapTimer?.cancel();
      _tapTimer = Timer(const Duration(milliseconds: 80), () {
        if (mounted) {
          _isTapped = false;
          widget.onTap?.call();
        }
      });
    }
  }

  void _tapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _tapDown,
      onTapUp: _tapUp,
      onTapCancel: _tapCancel,
      onLongPress: widget.onLongPress,
      behavior: HitTestBehavior.opaque,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}
