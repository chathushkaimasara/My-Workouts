import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'flex_intro_overlay.dart';

/// Controls which Flex mascot animation plays at the center of
/// [AiThinkingAnimation] when [AiThinkingAnimation.useFlexMascot] is `true`.
enum FlexThinkingStyle { jump, run, eat }

/// Full-radius, fluid geometric glyph matrix animation shown while the AI is
/// thinking or analyzing a meal photo.
///
/// Opens with a graceful radial bloom from behind the center icon badge, then
/// glides slow, coherent concentric waves outward across a soft circular halo.
/// Uses pure `CustomPainter` primitives wrapped in a [RepaintBoundary] with
/// zero `MaskFilter.blur` and zero `saveLayer` passes for steady 60/120 fps.
class AiThinkingAnimation extends StatefulWidget {
  final Color glyphColor;
  final Color badgeColor;
  final Color badgeBorderColor;
  final Color iconColor;
  final IconData icon;
  final double size;
  final double badgeSize;
  final int gridCount;
  final double maxGlyphOpacity;
  final String? label;
  final Color? labelColor;
  final double labelGap;
  final double labelFontSize;
  final FontWeight labelFontWeight;
  final Duration duration;
  final Duration bloomDuration;
  final bool useFlexMascot;
  final FlexThinkingStyle flexStyle;

  const AiThinkingAnimation({
    super.key,
    required this.glyphColor,
    required this.badgeColor,
    required this.badgeBorderColor,
    required this.iconColor,
    this.icon = Icons.auto_awesome_rounded,
    this.size = 360,
    this.badgeSize = 54,
    this.gridCount = 19,
    this.maxGlyphOpacity = 0.34,
    this.label,
    this.labelColor,
    this.labelGap = 10,
    this.labelFontSize = 14,
    this.labelFontWeight = FontWeight.w500,
    this.duration = const Duration(milliseconds: 5600),
    this.bloomDuration = const Duration(milliseconds: 1450),
    this.useFlexMascot = false,
    this.flexStyle = FlexThinkingStyle.jump,
  });

  @override
  State<AiThinkingAnimation> createState() => _AiThinkingAnimationState();
}

class _AiThinkingAnimationState extends State<AiThinkingAnimation>
    with TickerProviderStateMixin {
  late final AnimationController _bloomController;
  late final AnimationController _waveController;
  AnimationController? _jumpController;
  late final Listenable _combinedAnimation;
  late List<_GlyphCell> _cells;

  Duration _flexDurationFor(FlexThinkingStyle style) => switch (style) {
        FlexThinkingStyle.jump => const Duration(milliseconds: 2200),
        FlexThinkingStyle.run => const Duration(milliseconds: 1500),
        FlexThinkingStyle.eat => const Duration(milliseconds: 2800),
      };

  @override
  void initState() {
    super.initState();
    _cells = _buildGlyphGrid(
      gridCount: widget.gridCount,
      size: widget.size,
      badgeSize: widget.badgeSize,
    );
    _bloomController = AnimationController(
      vsync: this,
      duration: widget.bloomDuration,
    )..forward();
    _waveController = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
    if (widget.useFlexMascot) {
      _jumpController = AnimationController(
        vsync: this,
        duration: _flexDurationFor(widget.flexStyle),
      )..repeat();
    }
    _combinedAnimation = Listenable.merge([_bloomController, _waveController]);
  }

  @override
  void didUpdateWidget(covariant AiThinkingAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _waveController.duration = widget.duration;
      if (!_waveController.isAnimating) {
        _waveController.repeat();
      }
    }
    if (oldWidget.bloomDuration != widget.bloomDuration) {
      _bloomController.duration = widget.bloomDuration;
    }
    if (oldWidget.useFlexMascot != widget.useFlexMascot ||
        oldWidget.flexStyle != widget.flexStyle) {
      if (widget.useFlexMascot) {
        final Duration target = _flexDurationFor(widget.flexStyle);
        if (_jumpController == null) {
          _jumpController = AnimationController(
            vsync: this,
            duration: target,
          )..repeat();
        } else if (_jumpController!.duration != target) {
          _jumpController!
            ..duration = target
            ..repeat();
        }
      } else {
        _jumpController?.dispose();
        _jumpController = null;
      }
    }
    if (oldWidget.gridCount != widget.gridCount ||
        oldWidget.size != widget.size ||
        oldWidget.badgeSize != widget.badgeSize) {
      _cells = _buildGlyphGrid(
        gridCount: widget.gridCount,
        size: widget.size,
        badgeSize: widget.badgeSize,
      );
    }
  }

  @override
  void dispose() {
    _bloomController.dispose();
    _waveController.dispose();
    _jumpController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int safeGrid =
        widget.gridCount.isOdd ? widget.gridCount : widget.gridCount + 1;
    final double iconSize = widget.badgeSize * 0.43;
    final double badgeRadius = widget.badgeSize * 0.30;
    final double maxRadius = widget.size * 0.5;
    final double badgeClearNorm =
        ((widget.badgeSize * 0.5) / maxRadius).clamp(0.0, 0.85);
    final double cellStep = widget.size / safeGrid;

    final Widget matrix = SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _combinedAnimation,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _RadialGlyphMatrixPainter(
                      bloomProgress:
                          Curves.easeOutQuart.transform(_bloomController.value),
                      waveProgress: _waveController.value,
                      cells: _cells,
                      cellStep: cellStep,
                      badgeClearNorm: badgeClearNorm,
                      glyphColor: widget.glyphColor,
                      maxGlyphOpacity: widget.maxGlyphOpacity,
                      gridCount: safeGrid,
                      size: widget.size,
                      badgeSize: widget.badgeSize,
                    ),
                  );
                },
              ),
            ),
          ),
          if (widget.useFlexMascot && _jumpController != null)
            _buildFlexCenter(widget.badgeColor.computeLuminance() < 0.5)
          else
            Container(
              width: widget.badgeSize,
              height: widget.badgeSize,
              decoration: BoxDecoration(
                color: widget.badgeColor,
                borderRadius: BorderRadius.circular(badgeRadius),
                border: Border.all(
                  color: widget.badgeBorderColor,
                  width: 1.0,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                widget.icon,
                color: widget.iconColor,
                size: iconSize,
              ),
            ),
        ],
      ),
    );

    if (widget.label == null || widget.label!.isEmpty) {
      return matrix;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        matrix,
        SizedBox(height: widget.labelGap),
        Text(
          widget.label!,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: widget.labelColor ?? widget.iconColor.withValues(alpha: 0.72),
            fontSize: widget.labelFontSize,
            fontWeight: widget.labelFontWeight,
            letterSpacing: -0.1,
          ),
        ),
      ],
    );
  }

  Widget _buildFlexCenter(bool isDarkBadge) {
    final Color effectColor = widget.glyphColor;
    return switch (widget.flexStyle) {
      FlexThinkingStyle.jump => _JumpingFlexBadgeContent(
          controller: _jumpController!,
          badgeSize: widget.badgeSize,
          isDarkBadge: isDarkBadge,
        ),
      FlexThinkingStyle.run => _RunningFlexContent(
          controller: _jumpController!,
          badgeSize: widget.badgeSize,
          isDarkBadge: isDarkBadge,
          effectColor: effectColor,
        ),
      FlexThinkingStyle.eat => _EatingFlexContent(
          controller: _jumpController!,
          badgeSize: widget.badgeSize,
          isDarkBadge: isDarkBadge,
        ),
    };
  }
}

/// Cheerful squash-and-stretch hop animation for Flex Workout (boxless).
class _JumpingFlexBadgeContent extends StatelessWidget {
  final AnimationController controller;
  final double badgeSize;
  final bool isDarkBadge;

  const _JumpingFlexBadgeContent({
    required this.controller,
    required this.badgeSize,
    required this.isDarkBadge,
  });

  @override
  Widget build(BuildContext context) {
    final double flexWidth = badgeSize * 1.06;
    final double maxLift = badgeSize * 0.16;
    final double crouchDrop = badgeSize * 0.065;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        // Two joyful hops per 2.2s cycle, tilting left on hop 1 and right on hop 2.
        final double fullT = controller.value;
        final bool secondHop = fullT >= 0.5;
        final double t = secondHop ? (fullT - 0.5) * 2.0 : fullT * 2.0;
        final double dir = secondHop ? 1.0 : -1.0;

        double dy = 0.0;
        double sx = 1.0;
        double sy = 1.0;
        double tilt = 0.0;
        double liftNorm = 0.0;

        if (t < 0.16) {
          // Anticipation squish before launch
          final double u = Curves.easeInOut.transform(t / 0.16);
          dy = crouchDrop * u;
          sx = 1.0 + 0.12 * u;
          sy = 1.0 - 0.14 * u;
        } else if (t < 0.50) {
          // Happy jump upward with stretch & cheerful tilt
          final double u = Curves.easeOutCubic.transform((t - 0.16) / 0.34);
          dy = crouchDrop * (1.0 - u) - maxLift * u;
          liftNorm = u;
          final double stretch = math.sin(u * math.pi);
          sx = 1.0 - 0.08 * stretch;
          sy = 1.0 + 0.10 * stretch;
          tilt = dir * 0.11 * u;
        } else if (t < 0.80) {
          // Graceful descent into a soft landing bounce
          final double u = Curves.easeInQuad.transform((t - 0.50) / 0.30);
          dy = -maxLift * (1.0 - u) + (crouchDrop * 0.72) * u;
          liftNorm = (1.0 - u).clamp(0.0, 1.0);
          final double landSquish = math.pow(u, 2.2).toDouble();
          sx = 1.0 + 0.10 * landSquish;
          sy = 1.0 - 0.11 * landSquish;
          tilt = dir * 0.11 * (1.0 - u);
        } else {
          // Smooth elastic settle
          final double u = Curves.easeOutCubic.transform((t - 0.80) / 0.20);
          dy = (crouchDrop * 0.72) * (1.0 - u);
          sx = 1.0 + 0.10 * (1.0 - u);
          sy = 1.0 - 0.11 * (1.0 - u);
        }

        // Cute blink right near the peak of the second hop.
        double blink = 0.0;
        if (secondHop && t >= 0.36 && t <= 0.62) {
          final double b = (t - 0.36) / 0.26;
          blink = math.sin(b * math.pi);
        }

        final double shadowAlpha =
            isDarkBadge ? 0.0 : 0.09 * (1.0 - 0.55 * liftNorm);
        final double shadowScale = 1.0 - 0.30 * liftNorm;

        return SizedBox(
          width: badgeSize * 1.4,
          height: badgeSize * 1.2,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (shadowAlpha > 0.005)
                Positioned(
                  bottom: badgeSize * 0.20,
                  child: Transform.scale(
                    scaleX: shadowScale,
                    scaleY: 1.0,
                    child: Container(
                      width: flexWidth * 0.54,
                      height: (badgeSize * 0.055).clamp(2.5, 4.0),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: shadowAlpha),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(0, dy),
                child: Transform.rotate(
                  angle: tilt,
                  child: Transform.scale(
                    scaleX: sx,
                    scaleY: sy,
                    child: FlexMascotView(
                      width: flexWidth,
                      blinkAmount: blink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Energetic bounding-run animation for Flex Running with crisp drifting
/// speed streaks and takeoff dust puffs.
class _RunningFlexContent extends StatelessWidget {
  final AnimationController controller;
  final double badgeSize;
  final bool isDarkBadge;
  final Color effectColor;

  const _RunningFlexContent({
    required this.controller,
    required this.badgeSize,
    required this.isDarkBadge,
    required this.effectColor,
  });

  @override
  Widget build(BuildContext context) {
    final double flexWidth = badgeSize * 1.02;
    final double strideLift = badgeSize * 0.17;
    final double strideSway = badgeSize * 0.08;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        // Two brisk forward-bounding leaps per 1.5s cycle.
        final double fullT = controller.value;
        final double t = (fullT * 2.0) % 1.0;

        double dy = 0.0;
        double dx = 0.0;
        double sx = 1.0;
        double sy = 1.0;
        double tilt = 0.14;
        double liftNorm = 0.0;
        double dustProgress = 0.0;

        if (t < 0.16) {
          // Explosive push-off crouch leaning forward
          final double u = Curves.easeInOut.transform(t / 0.16);
          dy = badgeSize * 0.055 * u;
          dx = -strideSway * u;
          sx = 1.0 + 0.11 * u;
          sy = 1.0 - 0.13 * u;
          tilt = 0.12 + 0.14 * u;
        } else if (t < 0.56) {
          // Bounding forward arc through the air
          final double u = (t - 0.16) / 0.40;
          final double arc = math.sin(u * math.pi);
          dy = -strideLift * arc;
          dx = -strideSway + (strideSway * 2.0) * Curves.easeOut.transform(u);
          liftNorm = arc;
          sx = 1.0 - 0.06 * arc;
          sy = 1.0 + 0.08 * arc;
          tilt = 0.24 - 0.16 * u;
          dustProgress = u;
        } else {
          // Quick athletic landing & forward recoil back into next stride
          final double u = Curves.easeOutCubic.transform((t - 0.56) / 0.44);
          final double land = math.sin(u * math.pi) * 0.6;
          dy = badgeSize * 0.05 * land;
          dx = strideSway * (1.0 - u);
          sx = 1.0 + 0.09 * land;
          sy = 1.0 - 0.10 * land;
          tilt = 0.08 + 0.06 * u;
        }

        final double shadowAlpha =
            isDarkBadge ? 0.0 : 0.085 * (1.0 - 0.6 * liftNorm);

        return SizedBox(
          width: badgeSize * 1.7,
          height: badgeSize * 1.25,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RunEffectsPainter(
                    fullT: fullT,
                    dustProgress: dustProgress,
                    flexWidth: flexWidth,
                    color: effectColor,
                    isDark: isDarkBadge,
                  ),
                ),
              ),
              if (shadowAlpha > 0.005)
                Positioned(
                  bottom: badgeSize * 0.22,
                  child: Transform.translate(
                    offset: Offset(dx, 0),
                    child: Transform.scale(
                      scaleX: 1.0 - 0.34 * liftNorm,
                      scaleY: 1.0,
                      child: Container(
                        width: flexWidth * 0.50,
                        height: (badgeSize * 0.05).clamp(2.5, 4.0),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: shadowAlpha),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(dx + badgeSize * 0.08, dy),
                child: Transform.rotate(
                  angle: tilt,
                  child: Transform.scale(
                    scaleX: sx,
                    scaleY: sy,
                    child: FlexMascotView(width: flexWidth),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RunEffectsPainter extends CustomPainter {
  final double fullT;
  final double dustProgress;
  final double flexWidth;
  final Color color;
  final bool isDark;

  _RunEffectsPainter({
    required this.fullT,
    required this.dustProgress,
    required this.flexWidth,
    required this.color,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double cy = size.height * 0.50;
    final double trailStartX = size.width * 0.5 - flexWidth * 0.56;
    final double lineBaseAlpha = isDark ? 0.52 : 0.36;

    final Paint linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.1;

    // 3 crisp horizontal speed lines drifting leftward behind Flex.
    for (int i = 0; i < 3; i++) {
      final double phase = (fullT * 2.0 + i * 0.31) % 1.0;
      final double alpha = lineBaseAlpha * math.sin(phase * math.pi);
      if (alpha < 0.04) continue;
      final double yOff = (i - 1) * (flexWidth * 0.14);
      final double len = flexWidth * (0.20 + (i == 1 ? 0.09 : 0.0));
      final double xEnd = trailStartX - phase * (flexWidth * 0.24);
      linePaint.color = color.withValues(alpha: alpha);
      canvas.drawLine(
        Offset(xEnd - len, cy + yOff),
        Offset(xEnd, cy + yOff),
        linePaint,
      );
    }

    // Small dust puff circles popping softly behind each bounding takeoff.
    if (dustProgress > 0.01 && dustProgress < 0.99) {
      final double fade = (1.0 - dustProgress) * (isDark ? 0.38 : 0.24);
      final Paint puffPaint = Paint()..color = color.withValues(alpha: fade);
      final double px = trailStartX + flexWidth * 0.06 - dustProgress * (flexWidth * 0.22);
      final double py = cy + flexWidth * 0.18 - dustProgress * 4.5;
      canvas.drawCircle(Offset(px, py), 2.2 + dustProgress * 3.0, puffPaint);
      canvas.drawCircle(
        Offset(px - 6.0 - dustProgress * 5.0, py + 3.0),
        1.6 + dustProgress * 2.4,
        puffPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RunEffectsPainter oldDelegate) =>
      oldDelegate.fullT != fullT ||
      oldDelegate.dustProgress != dustProgress ||
      oldDelegate.color != color ||
      oldDelegate.isDark != isDark;
}

/// Playful eating animation for Flex Nutritions: Flex happily takes 3 bites
/// out of a floating mini apple with crisp crumbs, then does a satisfied hop.
class _EatingFlexContent extends StatelessWidget {
  final AnimationController controller;
  final double badgeSize;
  final bool isDarkBadge;

  const _EatingFlexContent({
    required this.controller,
    required this.badgeSize,
    required this.isDarkBadge,
  });

  @override
  Widget build(BuildContext context) {
    final double flexWidth = badgeSize * 1.00;
    final double appleSize = badgeSize * 0.36;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final double t = controller.value; // 2.8s loop
        // Apple arrives: 0.00..0.18
        // Bite 1: 0.22..0.38, Bite 2: 0.42..0.58, Bite 3: 0.62..0.78
        // Satisfied tiny hop: 0.80..0.98
        int bites = 0;
        double chompWave = 0.0;
        double crumbT = 0.0;
        double appleOpacity = 1.0;
        double appleScale = 1.0;
        double appleOffsetY = 0.0;
        double blink = 0.0;
        double flexDx = -badgeSize * 0.12;
        double flexDy = 0.0;
        double flexTilt = 0.0;
        double sx = 1.0;
        double sy = 1.0;

        if (t < 0.18) {
          final double u = Curves.easeOutBack.transform((t / 0.18).clamp(0.0, 1.0));
          appleOpacity = Curves.easeOut.transform((t / 0.12).clamp(0.0, 1.0));
          appleScale = 0.35 + 0.65 * u;
          appleOffsetY = (1.0 - u) * 10.0;
        } else if (t < 0.78) {
          // Determine active bite window
          double biteLocal = 0.0;
          if (t < 0.38) {
            bites = t >= 0.28 ? 1 : 0;
            biteLocal = ((t - 0.20) / 0.18).clamp(0.0, 1.0);
          } else if (t < 0.58) {
            bites = t >= 0.48 ? 2 : 1;
            biteLocal = ((t - 0.40) / 0.18).clamp(0.0, 1.0);
          } else {
            bites = t >= 0.68 ? 3 : 2;
            biteLocal = ((t - 0.60) / 0.18).clamp(0.0, 1.0);
            if (t >= 0.66 && t <= 0.78) {
              blink = math.sin(((t - 0.66) / 0.12) * math.pi);
            }
          }
          chompWave = math.sin(biteLocal * math.pi);
          crumbT = biteLocal >= 0.35 ? (biteLocal - 0.35) / 0.65 : 0.0;
          flexDx = -badgeSize * 0.12 + chompWave * (badgeSize * 0.12);
          flexDy = chompWave * 2.5;
          flexTilt = chompWave * 0.10;
          sx = 1.0 + chompWave * 0.08;
          sy = 1.0 - chompWave * 0.09;
          appleOffsetY = -chompWave * 2.0;
          if (bites == 3) {
            appleOpacity =
                1.0 - Curves.easeIn.transform(((t - 0.70) / 0.08).clamp(0.0, 1.0));
          }
        } else {
          bites = 3;
          appleOpacity = 0.0;
          final double u = (t - 0.78) / 0.22;
          final double hop = math.sin(u * math.pi);
          flexDx = -badgeSize * 0.12 * (1.0 - Curves.easeOut.transform(u.clamp(0.0, 1.0)));
          flexDy = -hop * (badgeSize * 0.14);
          sx = 1.0 - 0.06 * hop;
          sy = 1.0 + 0.08 * hop;
          flexTilt = -0.09 * math.sin(u * math.pi * 2.0) * (1.0 - u);
          blink = u >= 0.25 && u <= 0.75
              ? math.sin(((u - 0.25) / 0.50) * math.pi)
              : 0.0;
        }

        final double shadowAlpha =
            isDarkBadge ? 0.0 : 0.085 * (1.0 - (flexDy.abs() / 16.0).clamp(0.0, 0.6));

        return SizedBox(
          width: badgeSize * 1.65,
          height: badgeSize * 1.25,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (shadowAlpha > 0.005)
                Positioned(
                  bottom: badgeSize * 0.22,
                  child: Transform.translate(
                    offset: Offset(flexDx, 0),
                    child: Container(
                      width: flexWidth * 0.52,
                      height: (badgeSize * 0.05).clamp(2.5, 4.0),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: shadowAlpha),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(flexDx, flexDy),
                child: Transform.rotate(
                  angle: flexTilt,
                  child: Transform.scale(
                    scaleX: sx,
                    scaleY: sy,
                    child: FlexMascotView(
                      width: flexWidth,
                      blinkAmount: blink,
                    ),
                  ),
                ),
              ),
              if (appleOpacity > 0.01 || crumbT > 0.01)
                Positioned(
                  right: -badgeSize * 0.02,
                  top: badgeSize * 0.26 + appleOffsetY,
                  child: SizedBox(
                    width: appleSize * 1.5,
                    height: appleSize * 1.5,
                    child: CustomPaint(
                      painter: _MiniApplePainter(
                        appleSize: appleSize,
                        bites: bites,
                        appleOpacity: appleOpacity,
                        appleScale: appleScale,
                        crumbProgress: crumbT,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MiniApplePainter extends CustomPainter {
  final double appleSize;
  final int bites;
  final double appleOpacity;
  final double appleScale;
  final double crumbProgress;

  _MiniApplePainter({
    required this.appleSize,
    required this.bites,
    required this.appleOpacity,
    required this.appleScale,
    required this.crumbProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.52, size.height * 0.54);
    final double r = appleSize * 0.42 * appleScale;

    if (appleOpacity > 0.02 && bites < 3) {
      // Crisp apple silhouette carved with real transparent bite cutouts.
      Path apple = Path()
        ..addOval(Rect.fromCenter(
          center: Offset(center.dx - r * 0.34, center.dy),
          width: r * 1.38,
          height: r * 1.62,
        ))
        ..addOval(Rect.fromCenter(
          center: Offset(center.dx + r * 0.34, center.dy),
          width: r * 1.38,
          height: r * 1.62,
        ));

      if (bites >= 1) {
        final Path bite1 = Path()
          ..addOval(Rect.fromCircle(
            center: Offset(center.dx - r * 0.78, center.dy - r * 0.22),
            radius: r * 0.56,
          ));
        apple = Path.combine(PathOperation.difference, apple, bite1);
      }
      if (bites >= 2) {
        final Path bite2 = Path()
          ..addOval(Rect.fromCircle(
            center: Offset(center.dx - r * 0.68, center.dy + r * 0.34),
            radius: r * 0.58,
          ));
        apple = Path.combine(PathOperation.difference, apple, bite2);
      }

      canvas.drawPath(
        apple,
        Paint()..color = const Color(0xFFFF4D5A).withValues(alpha: appleOpacity),
      );

      // Cute stem & leaf
      canvas.drawLine(
        Offset(center.dx, center.dy - r * 0.70),
        Offset(center.dx + r * 0.14, center.dy - r * 1.12),
        Paint()
          ..color = const Color(0xFF7B553B).withValues(alpha: appleOpacity)
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      final Path leaf = Path()
        ..moveTo(center.dx + r * 0.10, center.dy - r * 0.94)
        ..quadraticBezierTo(
          center.dx + r * 0.62,
          center.dy - r * 1.18,
          center.dx + r * 0.70,
          center.dy - r * 0.76,
        )
        ..quadraticBezierTo(
          center.dx + r * 0.28,
          center.dy - r * 0.68,
          center.dx + r * 0.10,
          center.dy - r * 0.94,
        )
        ..close();
      canvas.drawPath(
        leaf,
        Paint()..color = const Color(0xFF4CD97B).withValues(alpha: appleOpacity),
      );

      // Subtle glossy highlight dot on upper right cheek
      canvas.drawCircle(
        Offset(center.dx + r * 0.42, center.dy - r * 0.26),
        r * 0.14,
        Paint()..color = Colors.white.withValues(alpha: 0.45 * appleOpacity),
      );
    }

    // Little crunchy crumbs popping out on each chomp
    if (crumbProgress > 0.01 && crumbProgress < 0.99) {
      final double fade = (1.0 - crumbProgress).clamp(0.0, 1.0);
      final Paint redCrumb = Paint()
        ..color = const Color(0xFFFF6B76).withValues(alpha: fade * 0.9);
      final Paint creamCrumb = Paint()
        ..color = const Color(0xFFFFF1D6).withValues(alpha: fade * 0.95);
      final double baseX = center.dx - r * 0.85;
      final double baseY = center.dy;
      canvas.drawCircle(
        Offset(baseX - crumbProgress * 9.0, baseY - 5.0 + crumbProgress * 12.0),
        1.8,
        creamCrumb,
      );
      canvas.drawCircle(
        Offset(baseX - crumbProgress * 12.0, baseY + 1.0 + crumbProgress * 14.0),
        1.5,
        redCrumb,
      );
      canvas.drawCircle(
        Offset(baseX - crumbProgress * 6.0, baseY - 8.0 + crumbProgress * 11.0),
        1.4,
        creamCrumb,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniApplePainter oldDelegate) =>
      oldDelegate.bites != bites ||
      oldDelegate.appleOpacity != appleOpacity ||
      oldDelegate.appleScale != appleScale ||
      oldDelegate.crumbProgress != crumbProgress;
}

enum _GlyphKind {
  circle,
  ring,
  roundedSquare,
  plus,
  minus,
  triangle,
  star4,
  star5,
  diamond,
  dot,
}

class _GlyphCell {
  final double dx;
  final double dy;
  final double distNorm;
  final _GlyphKind kind;

  const _GlyphCell({
    required this.dx,
    required this.dy,
    required this.distNorm,
    required this.kind,
  });
}

List<_GlyphCell> _buildGlyphGrid({
  required int gridCount,
  required double size,
  required double badgeSize,
}) {
  final List<_GlyphCell> cells = [];
  final int safeGrid = gridCount.isOdd ? gridCount : gridCount + 1;
  final double step = size / safeGrid;
  final double halfIdx = (safeGrid - 1) * 0.5;
  final double maxRadius = size * 0.5;
  final double badgeHalf = badgeSize * 0.5;
  const values = _GlyphKind.values;

  for (int r = 0; r < safeGrid; r++) {
    for (int c = 0; c < safeGrid; c++) {
      final double dx = (c - halfIdx) * step;
      final double dy = (r - halfIdx) * step;
      final double dist = math.sqrt(dx * dx + dy * dy);
      final double distNorm = dist / maxRadius;
      if (distNorm > 1.01) continue;
      // Keep the center tile core uncluttered while letting glyphs emerge around its edge.
      if (dx.abs() < badgeHalf * 0.86 && dy.abs() < badgeHalf * 0.86) {
        continue;
      }
      int h = ((r + 7) * 374761393) + ((c + 13) * 668265263);
      h = (h ^ (h >> 13)) * 1274126177;
      h = (h ^ (h >> 16)) & 0x7FFFFFFF;
      final _GlyphKind kind = values[h % values.length];
      cells.add(_GlyphCell(
        dx: dx,
        dy: dy,
        distNorm: distNorm,
        kind: kind,
      ));
    }
  }
  return cells;
}

class _RadialGlyphMatrixPainter extends CustomPainter {
  final double bloomProgress;
  final double waveProgress;
  final List<_GlyphCell> cells;
  final double cellStep;
  final double badgeClearNorm;
  final Color glyphColor;
  final double maxGlyphOpacity;
  final int gridCount;
  final double size;
  final double badgeSize;

  _RadialGlyphMatrixPainter({
    required this.bloomProgress,
    required this.waveProgress,
    required this.cells,
    required this.cellStep,
    required this.badgeClearNorm,
    required this.glyphColor,
    required this.maxGlyphOpacity,
    required this.gridCount,
    required this.size,
    required this.badgeSize,
  });

  static final Path _trianglePath = _makePolygonPath(3, -math.pi / 2);
  static final Path _diamondPath = _makePolygonPath(4, -math.pi / 2);
  static final Path _star4Path = _makeStarPath(4, 1.0, 0.38);
  static final Path _star5Path = _makeStarPath(5, 1.0, 0.46);

  static Path _makePolygonPath(int sides, double startAngle) {
    final Path path = Path();
    for (int i = 0; i < sides; i++) {
      final double angle = startAngle + (i * 2.0 * math.pi / sides);
      final double x = math.cos(angle);
      final double y = math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  static Path _makeStarPath(int points, double outerR, double innerR) {
    final Path path = Path();
    final int total = points * 2;
    for (int i = 0; i < total; i++) {
      final double r = i.isEven ? outerR : innerR;
      final double angle = -math.pi / 2 + (i * math.pi / points);
      final double x = math.cos(angle) * r;
      final double y = math.sin(angle) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  static double _smoothstep(double edge0, double edge1, double x) {
    if (edge1 <= edge0) return x >= edge1 ? 1.0 : 0.0;
    final double t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final double cx = canvasSize.width * 0.5;
    final double cy = canvasSize.height * 0.5;
    final double baseR = cellStep * 0.255;

    // Initial wide radial bloom plus ultra-gentle breathing at full radius.
    final double breathe = 0.96 + 0.04 * math.sin(waveProgress * 2.0 * math.pi);
    final double bloomRadius = (0.14 + 1.08 * bloomProgress) * breathe;

    final Paint fillPaint = Paint()..style = PaintingStyle.fill;
    final Paint strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final _GlyphCell cell in cells) {
      final double distNorm = cell.distNorm;

      // Wide, feathery bloom front so glyphs diffuse smoothly outward.
      final double frontFade =
          1.0 - _smoothstep(bloomRadius - 0.36, bloomRadius + 0.04, distNorm);
      if (frontFade <= 0.008) continue;

      // Broad, silky circular vignette dissolving gently near the outer edge.
      final double outerMask = 1.0 - _smoothstep(0.58, 1.00, distNorm);
      if (outerMask <= 0.008) continue;

      // Softly emerge from behind the center rounded-square badge.
      final double innerFade =
          _smoothstep(badgeClearNorm - 0.02, badgeClearNorm + 0.11, distNorm);
      if (innerFade <= 0.008) continue;

      // One coherent, unhurried outward wave every full cycle (no per-cell jitter).
      final double rawWave = 0.5 +
          0.5 *
              math.sin((distNorm * 1.6 - waveProgress) * 2.0 * math.pi);
      final double swell = rawWave * rawWave * (3.0 - 2.0 * rawWave);

      final double rippleAlpha = 0.22 + 0.78 * swell;
      final double alpha =
          maxGlyphOpacity * frontFade * outerMask * innerFade * rippleAlpha;
      if (alpha < 0.01) continue;

      final double scale =
          (0.60 + 0.40 * frontFade) * (0.78 + 0.24 * swell);
      final double r = baseR * scale;
      final Color c = glyphColor.withValues(alpha: alpha);
      final double px = cx + cell.dx;
      final double py = cy + cell.dy;

      switch (cell.kind) {
        case _GlyphKind.circle:
          fillPaint.color = c;
          canvas.drawCircle(Offset(px, py), r * 0.90, fillPaint);
        case _GlyphKind.dot:
          fillPaint.color = c;
          canvas.drawCircle(Offset(px, py), r * 0.50, fillPaint);
        case _GlyphKind.ring:
          strokePaint
            ..color = c
            ..strokeWidth = (r * 0.38).clamp(0.9, 2.0);
          canvas.drawCircle(Offset(px, py), r * 0.80, strokePaint);
        case _GlyphKind.roundedSquare:
          fillPaint.color = c;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(px, py),
                width: r * 1.58,
                height: r * 1.58,
              ),
              Radius.circular(r * 0.34),
            ),
            fillPaint,
          );
        case _GlyphKind.plus:
          strokePaint
            ..color = c
            ..strokeWidth = (r * 0.42).clamp(1.0, 2.2);
          final double arm = r * 0.84;
          canvas.drawLine(Offset(px - arm, py), Offset(px + arm, py), strokePaint);
          canvas.drawLine(Offset(px, py - arm), Offset(px, py + arm), strokePaint);
        case _GlyphKind.minus:
          strokePaint
            ..color = c
            ..strokeWidth = (r * 0.44).clamp(1.0, 2.2);
          final double arm = r * 0.80;
          canvas.drawLine(Offset(px - arm, py), Offset(px + arm, py), strokePaint);
        case _GlyphKind.triangle:
          fillPaint.color = c;
          canvas.save();
          canvas.translate(px, py + r * 0.1);
          canvas.scale(r * 1.00);
          canvas.drawPath(_trianglePath, fillPaint);
          canvas.restore();
        case _GlyphKind.star4:
          fillPaint.color = c;
          canvas.save();
          canvas.translate(px, py);
          canvas.scale(r * 1.04);
          canvas.drawPath(_star4Path, fillPaint);
          canvas.restore();
        case _GlyphKind.star5:
          fillPaint.color = c;
          canvas.save();
          canvas.translate(px, py + r * 0.05);
          canvas.scale(r * 1.04);
          canvas.drawPath(_star5Path, fillPaint);
          canvas.restore();
        case _GlyphKind.diamond:
          fillPaint.color = c;
          canvas.save();
          canvas.translate(px, py);
          canvas.scale(r * 0.94);
          canvas.drawPath(_diamondPath, fillPaint);
          canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RadialGlyphMatrixPainter oldDelegate) {
    return oldDelegate.bloomProgress != bloomProgress ||
        oldDelegate.waveProgress != waveProgress ||
        oldDelegate.glyphColor != glyphColor ||
        oldDelegate.maxGlyphOpacity != maxGlyphOpacity ||
        oldDelegate.gridCount != gridCount ||
        oldDelegate.size != size ||
        oldDelegate.badgeSize != badgeSize;
  }
}
