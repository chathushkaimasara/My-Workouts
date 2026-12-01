import 'dart:ui';
import 'package:flutter/material.dart';

/// Performance-optimized frosted glass container tailored for mobile GPUs.
///
/// When [enabled] is `false` (or [intensity] <= 0.02), renders a standard
/// [Container] with zero `BackdropFilter`, `ClipRRect`, or offscreen layer cost.
/// When [enabled] is `true`, caps Gaussian sigma to `[2.5 .. 14.0]` so even
/// low-end devices avoid quadratic shader fill-rate stalls, isolates repaints
/// with [RepaintBoundary], and supports [BackdropGroup] sharing via [backdropKey].
class AppFrostedSurface extends StatelessWidget {
  final Widget child;
  final bool enabled;
  final double intensity;
  final Color baseColor;
  final Color? frostedColor;
  final bool isDark;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final BackdropKey? backdropKey;

  const AppFrostedSurface({
    super.key,
    required this.child,
    required this.enabled,
    required this.intensity,
    required this.baseColor,
    required this.isDark,
    this.frostedColor,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.border,
    this.boxShadow,
    this.padding,
    this.width,
    this.height,
    this.constraints,
    this.backdropKey,
  });

  /// Maps normalized `[0.0 .. 1.0]` slider intensity to a GPU-safe sigma `[2.5 .. 14.0]`.
  static double computeSigma(double intensity) {
    final double clamped = intensity.clamp(0.0, 1.0);
    return 2.5 + (clamped * 11.5);
  }

  /// Derives translucent glass tint opacity from [isDark] and [intensity].
  static Color resolveGlassTint({
    required Color baseColor,
    required bool isDark,
    required double intensity,
  }) {
    final double clamped = intensity.clamp(0.0, 1.0);
    // Keep slightly higher opacity at very light blur so text remains legible,
    // relaxing slightly as frosted blur deepens.
    final double targetAlpha = isDark
        ? (0.66 - clamped * 0.14)
        : (0.76 - clamped * 0.14);
    return baseColor.withValues(alpha: targetAlpha.clamp(0.45, 0.85));
  }

  @override
  Widget build(BuildContext context) {
    final double clamped = intensity.clamp(0.0, 1.0);
    final bool shouldBlur = enabled && clamped > 0.02;

    if (!shouldBlur) {
      return Container(
        width: width,
        height: height,
        constraints: constraints,
        padding: padding,
        decoration: BoxDecoration(
          color: baseColor,
          shape: shape,
          borderRadius: shape == BoxShape.circle ? null : borderRadius,
          border: border,
          boxShadow: boxShadow,
        ),
        child: child,
      );
    }

    final double sigma = computeSigma(clamped);
    final Color effectiveFill = frostedColor ??
        resolveGlassTint(
          baseColor: baseColor,
          isDark: isDark,
          intensity: clamped,
        );
    final BorderRadius? effectiveRadius =
        shape == BoxShape.circle ? BorderRadius.circular(9999) : borderRadius;

    final Widget blurredContent = BackdropFilter(
      filter: ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: TileMode.clamp,
      ),
      backdropGroupKey: backdropKey,
      child: Container(
        width: width,
        height: height,
        constraints: constraints,
        padding: padding,
        decoration: BoxDecoration(
          color: effectiveFill,
          shape: shape,
          borderRadius: shape == BoxShape.circle ? null : borderRadius,
          border: border,
        ),
        child: child,
      ),
    );

    final Widget clipped = effectiveRadius != null
        ? ClipRRect(
            borderRadius: effectiveRadius,
            clipBehavior: Clip.antiAlias,
            child: blurredContent,
          )
        : ClipRect(child: blurredContent);

    if (boxShadow == null || boxShadow!.isEmpty) {
      return RepaintBoundary(child: clipped);
    }

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: shape,
          borderRadius: shape == BoxShape.circle ? null : borderRadius,
          boxShadow: boxShadow,
        ),
        child: clipped,
      ),
    );
  }
}
