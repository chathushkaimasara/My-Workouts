import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// #7 & #20: Self-drawing stroke checkmark inside an optionally outlined rounded
/// checkbox/circle with a subtle expanding ring on completion.
/// Runs a single finite animation when [isChecked] changes; 0% CPU when settled.
class CraftAnimatedCheck extends StatefulWidget {
  final bool isChecked;
  final double size;
  final Color activeColor;
  final Color checkColor;
  final Color uncheckedBorderColor;
  final double borderRadius;
  final bool showUncheckedBox;
  final bool animateOnInitialChecked;

  const CraftAnimatedCheck({
    super.key,
    required this.isChecked,
    this.size = 22,
    required this.activeColor,
    required this.checkColor,
    required this.uncheckedBorderColor,
    this.borderRadius = 7,
    this.showUncheckedBox = true,
    this.animateOnInitialChecked = false,
  });

  @override
  State<CraftAnimatedCheck> createState() => _CraftAnimatedCheckState();
}

class _CraftAnimatedCheckState extends State<CraftAnimatedCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: (!widget.animateOnInitialChecked && widget.isChecked) ? 1.0 : 0.0,
    );
    if (widget.animateOnInitialChecked && widget.isChecked) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant CraftAnimatedCheck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isChecked != widget.isChecked) {
      if (widget.isChecked) {
        _controller.forward();
      } else {
        _controller.reverse();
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
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _CraftCheckPainter(
                progress: _controller.value,
                activeColor: widget.activeColor,
                checkColor: widget.checkColor,
                uncheckedBorderColor: widget.uncheckedBorderColor,
                borderRadius: widget.borderRadius,
                showUncheckedBox: widget.showUncheckedBox,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CraftCheckPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color checkColor;
  final Color uncheckedBorderColor;
  final double borderRadius;
  final bool showUncheckedBox;

  const _CraftCheckPainter({
    required this.progress,
    required this.activeColor,
    required this.checkColor,
    required this.uncheckedBorderColor,
    required this.borderRadius,
    required this.showUncheckedBox,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final double effectiveRadius = borderRadius.clamp(0.0, size.width / 2);
    final RRect rrect =
        RRect.fromRectAndRadius(rect.deflate(0.8), Radius.circular(effectiveRadius));

    if (showUncheckedBox) {
      final Paint borderPaint = Paint()
        ..color = Color.lerp(uncheckedBorderColor, activeColor, progress.clamp(0.0, 1.0))!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawRRect(rrect, borderPaint);
    }

    if (progress <= 0.001) return;

    // Subtle expanding success halo during check completion
    if (progress > 0.15 && progress < 0.98) {
      final double ringT = ((progress - 0.15) / 0.85).clamp(0.0, 1.0);
      final RRect ringRect = RRect.fromRectAndRadius(
        rect.inflate(4.5 * Curves.easeOutCubic.transform(ringT)),
        Radius.circular(effectiveRadius + 3 * ringT),
      );
      final Paint ringPaint = Paint()
        ..color = activeColor.withValues(alpha: (1.0 - ringT) * 0.36)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      canvas.drawRRect(ringRect, ringPaint);
    }

    // Background fill scale
    final double fillT = Curves.easeOutCubic.transform((progress / 0.55).clamp(0.0, 1.0));
    if (fillT > 0.0) {
      final double popScale = 0.72 + 0.28 * fillT;
      final Rect scaledRect = Rect.fromCenter(
        center: rect.center,
        width: rect.width * popScale,
        height: rect.height * popScale,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(scaledRect, Radius.circular(effectiveRadius)),
        Paint()..color = activeColor.withValues(alpha: fillT),
      );
    }

    // Stroke checkmark drawing itself path-by-path (#20)
    final double strokeT =
        Curves.easeOutCubic.transform(((progress - 0.22) / 0.78).clamp(0.0, 1.0));
    if (strokeT <= 0.0) return;

    final Path checkPath = Path()
      ..moveTo(size.width * 0.26, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.70)
      ..lineTo(size.width * 0.76, size.height * 0.33);

    final Path extract = Path();
    for (final PathMetric metric in checkPath.computeMetrics()) {
      extract.addPath(
        metric.extractPath(0.0, metric.length * strokeT),
        Offset.zero,
      );
    }

    final Paint strokePaint = Paint()
      ..color = checkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.9, size.width * 0.105)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(extract, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _CraftCheckPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.checkColor != checkColor ||
        oldDelegate.uncheckedBorderColor != uncheckedBorderColor ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.showUncheckedBox != showUncheckedBox;
  }
}

/// #4 & #18: Lightweight radial micro-confetti/particle burst around any button
/// or badge when [burstCount] increments. Allocates zero tickers while idle.
class CraftParticleBurst extends StatefulWidget {
  final Widget child;
  final int burstCount;
  final Color accentColor;
  final int particleCount;
  final double radius;
  final bool burstOnMount;

  const CraftParticleBurst({
    super.key,
    required this.child,
    required this.burstCount,
    required this.accentColor,
    this.particleCount = 10,
    this.radius = 38.0,
    this.burstOnMount = false,
  });

  @override
  State<CraftParticleBurst> createState() => _CraftParticleBurstState();
}

class _CraftParticleBurstState extends State<CraftParticleBurst>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.burstOnMount && widget.burstCount > 0) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 460),
      )..forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant CraftParticleBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.burstCount > oldWidget.burstCount) {
      final AnimationController c = _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 460),
      );
      c.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? c = _controller;
    if (c == null) return widget.child;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: c,
                builder: (context, _) {
                  if (c.value <= 0.0 || c.value >= 1.0) {
                    return const SizedBox.shrink();
                  }
                  return CustomPaint(
                    painter: _ParticleBurstPainter(
                      progress: c.value,
                      accentColor: widget.accentColor,
                      particleCount: widget.particleCount,
                      maxRadius: widget.radius,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ParticleBurstPainter extends CustomPainter {
  final double progress;
  final Color accentColor;
  final int particleCount;
  final double maxRadius;

  const _ParticleBurstPainter({
    required this.progress,
    required this.accentColor,
    required this.particleCount,
    required this.maxRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double spreadT = Curves.easeOutCubic.transform(progress);
    final double alpha = (1.0 - Curves.easeInCubic.transform(progress)).clamp(0.0, 1.0);
    final List<Color> palette = [
      accentColor,
      Color.lerp(accentColor, const Color(0xFFFFD60A), 0.55)!,
      Color.lerp(accentColor, const Color(0xFF34D399), 0.45)!,
      Color.lerp(accentColor, Colors.white, 0.40)!,
    ];

    for (int i = 0; i < particleCount; i++) {
      final double baseAngle = (i / particleCount) * math.pi * 2.0 - math.pi / 2;
      final double jitterAngle = ((i % 3) - 1) * 0.14;
      final double angle = baseAngle + jitterAngle;
      final double dist = (0.35 * math.min(size.width, size.height) + maxRadius * spreadT) *
          (0.82 + (i % 3) * 0.14);
      final double dx = center.dx + math.cos(angle) * dist;
      final double dy = center.dy + math.sin(angle) * dist + progress * progress * 8.0;
      final double r = (1.0 - progress * 0.55) * (i.isEven ? 3.2 : 2.3);

      final Paint paint = Paint()
        ..color = palette[i % palette.length].withValues(alpha: alpha);
      if (i % 3 == 0) {
        canvas.save();
        canvas.translate(dx, dy);
        canvas.rotate(progress * 3.0 + i);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 1.1),
            const Radius.circular(1.0),
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(Offset(dx, dy), r, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ParticleBurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.accentColor != accentColor;
}

/// #2: Number pop-in with staggered changing digits.
/// Renders plain [Text] while settled so hit-testing and steady scrolling cost zero.
class CraftNumberPop extends StatefulWidget {
  final String text;
  final TextStyle style;
  final Duration duration;

  const CraftNumberPop({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(milliseconds: 260),
  });

  @override
  State<CraftNumberPop> createState() => _CraftNumberPopState();
}

class _CraftNumberPopState extends State<CraftNumberPop>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  String _prevText = '';

  @override
  void initState() {
    super.initState();
    _prevText = widget.text;
  }

  @override
  void didUpdateWidget(covariant CraftNumberPop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _prevText = oldWidget.text;
      final AnimationController c = _controller ??= AnimationController(
        vsync: this,
        duration: widget.duration,
      )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() {});
          }
        });
      c.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? c = _controller;
    final TextStyle effectiveStyle = widget.style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    if (c == null || !c.isAnimating) {
      return Text(widget.text, style: effectiveStyle, maxLines: 1);
    }

    final String text = widget.text;
    final int len = text.length;
    final int prevLen = _prevText.length;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        int changedOrder = 0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: List<Widget>.generate(len, (index) {
            final String ch = text[index];
            final String? oldCh = index < prevLen ? _prevText[index] : null;
            final bool changed = oldCh != ch;
            if (!changed) {
              return Text(ch, style: effectiveStyle);
            }

            final double start = (changedOrder * 0.08).clamp(0.0, 0.42);
            changedOrder++;
            final double localT =
                ((c.value - start) / (1.0 - start)).clamp(0.0, 1.0);
            final double ease = Curves.easeOutBack.transform(localT);
            final double opacity = Curves.easeOut.transform(localT.clamp(0.0, 1.0));

            return Opacity(
              opacity: opacity,
              child: Transform.translate(
                offset: Offset(0, (1.0 - ease) * 6.0),
                child: Transform.scale(
                  scale: 0.80 + 0.20 * ease,
                  child: Text(ch, style: effectiveStyle),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// #3 & #6: Fast-exit, spring-enter switcher for stateful text and icon swaps.
class CraftStateSwap extends StatelessWidget {
  final Widget child;
  final Duration enterDuration;
  final Duration exitDuration;
  final Alignment alignment;

  const CraftStateSwap({
    super.key,
    required this.child,
    this.enterDuration = const Duration(milliseconds: 220),
    this.exitDuration = const Duration(milliseconds: 120),
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: enterDuration,
      reverseDuration: exitDuration,
      switchInCurve: Curves.linear,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        children: <Widget>[
          ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation.drive(
          CurveTween(curve: const Interval(0.0, 0.72, curve: Curves.easeOut)),
        ),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.86, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          ),
          alignment: alignment,
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// #10: Controller driving one-shot decaying horizontal error shakes.
class CraftErrorShakeController extends ChangeNotifier {
  VoidCallback? _onShake;
  String? _errorText;

  String? get errorText => _errorText;

  void shake([String? message]) {
    _errorText = message;
    notifyListeners();
    _onShake?.call();
  }

  void clearError() {
    if (_errorText == null) return;
    _errorText = null;
    notifyListeners();
  }
}

/// #10: Decaying horizontal shake for empty/invalid form submissions.
class CraftErrorShake extends StatefulWidget {
  final CraftErrorShakeController controller;
  final Widget child;

  const CraftErrorShake({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<CraftErrorShake> createState() => _CraftErrorShakeState();
}

class _CraftErrorShakeState extends State<CraftErrorShake>
    with SingleTickerProviderStateMixin {
  AnimationController? _animController;

  @override
  void initState() {
    super.initState();
    widget.controller._onShake = _triggerShake;
  }

  @override
  void didUpdateWidget(covariant CraftErrorShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._onShake = null;
      widget.controller._onShake = _triggerShake;
    }
  }

  void _triggerShake() {
    if (!mounted) return;
    HapticFeedback.vibrate();
    final AnimationController c = _animController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    c.forward(from: 0.0);
  }

  @override
  void dispose() {
    if (widget.controller._onShake == _triggerShake) {
      widget.controller._onShake = null;
    }
    _animController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? c = _animController;
    return AnimatedBuilder(
      animation: Listenable.merge([?c, widget.controller]),
      builder: (context, child) {
        final double t = c?.value ?? 0.0;
        final double dx = (t > 0.0 && t < 1.0)
            ? math.sin(t * math.pi * 5.0) * (1.0 - t) * 9.0
            : 0.0;
        final String? error = widget.controller.errorText;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Transform.translate(
              offset: Offset(dx, 0),
              child: child,
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: error == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        error,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// #11: Animated clear button with smooth dissolve/scale fade on clear.
class CraftClearButton extends StatelessWidget {
  final TextEditingController controller;
  final Color iconColor;
  final Color? chipColor;
  final VoidCallback? onCleared;

  const CraftClearButton({
    super.key,
    required this.controller,
    required this.iconColor,
    this.chipColor,
    this.onCleared,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final bool hasText = value.text.isNotEmpty;
        return AnimatedOpacity(
          opacity: hasText ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: AnimatedScale(
            scale: hasText ? 1.0 : 0.65,
            duration: const Duration(milliseconds: 170),
            curve: hasText ? Curves.easeOutBack : Curves.easeInCubic,
            child: IgnorePointer(
              ignoring: !hasText,
              child: IconButton(
                visualDensity: VisualDensity.compact,
                splashRadius: 16,
                icon: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: chipColor ?? iconColor.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close_rounded, size: 13, color: iconColor),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  controller.clear();
                  onCleared?.call();
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// #19: Subtle forward nudge for list/card chevrons when parent is pressed.
class CraftChevronNudge extends StatelessWidget {
  final bool pressed;
  final Color color;
  final double size;
  final IconData icon;
  final double nudgeDistance;

  const CraftChevronNudge({
    super.key,
    required this.pressed,
    required this.color,
    this.size = 16,
    this.icon = Icons.arrow_forward_ios_rounded,
    this.nudgeDistance = 4.0,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: Duration(milliseconds: pressed ? 90 : 210),
      curve: pressed ? Curves.easeOutCubic : Curves.easeOutBack,
      transform: Matrix4.translationValues(pressed ? nudgeDistance : 0.0, 0.0, 0.0),
      child: Icon(icon, size: size, color: color),
    );
  }
}

/// #13: Staggered headline + trailing subtitle reveal that drops wrapper once settled.
class CraftTextReveal extends StatefulWidget {
  final Widget title;
  final Widget? subtitle;
  final Duration duration;

  const CraftTextReveal({
    super.key,
    required this.title,
    this.subtitle,
    this.duration = const Duration(milliseconds: 280),
  });

  @override
  State<CraftTextReveal> createState() => _CraftTextRevealState();
}

class _CraftTextRevealState extends State<CraftTextReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {});
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildCol() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        widget.title,
        if (widget.subtitle != null) widget.subtitle!,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isCompleted) {
      return _buildCol();
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final double t1 = Curves.easeOutCubic.transform(
          (_controller.value / 0.78).clamp(0.0, 1.0),
        );
        final double t2 = Curves.easeOutCubic.transform(
          ((_controller.value - 0.18) / 0.82).clamp(0.0, 1.0),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Opacity(
              opacity: t1,
              child: Transform.translate(
                offset: Offset(0, (1.0 - t1) * 8.0),
                child: widget.title,
              ),
            ),
            if (widget.subtitle != null)
              Opacity(
                opacity: t2,
                child: Transform.translate(
                  offset: Offset(0, (1.0 - t2) * 8.0),
                  child: widget.subtitle,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// #14 & #15: Active-only soft light sweep across status text or card highlights.
/// Allocates no ticker when [active] is false.
class CraftShimmerSweep extends StatefulWidget {
  final Widget child;
  final bool active;
  final Color baseColor;
  final Color highlightColor;

  const CraftShimmerSweep({
    super.key,
    required this.child,
    required this.active,
    required this.baseColor,
    required this.highlightColor,
  });

  @override
  State<CraftShimmerSweep> createState() => _CraftShimmerSweepState();
}

class _CraftShimmerSweepState extends State<CraftShimmerSweep>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.active) _start();
  }

  void _start() {
    final c = _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );
    if (!c.isAnimating) c.repeat();
  }

  void _stop() {
    _controller?.stop();
  }

  @override
  void didUpdateWidget(covariant CraftShimmerSweep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _start();
    } else if (!widget.active && oldWidget.active) {
      _stop();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? c = _controller;
    if (!widget.active || c == null) return widget.child;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: c,
        builder: (context, child) {
          final double pos = c.value * 2.4 - 0.7;
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment(pos - 0.45, -0.2),
              end: Alignment(pos + 0.45, 0.2),
              colors: [
                widget.baseColor,
                widget.highlightColor,
                widget.baseColor,
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(bounds),
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// #17: Floating toast pill that arrives smoothly with spring overshoot and leaves
/// noticeably faster than it arrives. Safely handles missing [Overlay] in stripped tests.
class CraftToast {
  static OverlayEntry? _activeEntry;

  static void show(
    BuildContext context, {
    required String message,
    bool isSuccess = true,
    Color? accentColor,
    double bottomOffset = 92.0,
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismissCurrentImmediately();

    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color bg = isDark ? const Color(0xFF1E1E22) : Colors.white;
    final Color fg = isDark ? Colors.white : Colors.black;
    final Color accent = accentColor ??
        (isSuccess
            ? (isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A))
            : theme.colorScheme.primary);

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _CraftToastBanner(
        message: message,
        isSuccess: isSuccess,
        backgroundColor: bg,
        textColor: fg,
        accentColor: accent,
        bottomOffset: bottomOffset,
        duration: duration,
        onRemoved: () {
          if (identical(_activeEntry, entry)) {
            _activeEntry = null;
          }
          if (entry.mounted) {
            entry.remove();
          }
        },
        onDispose: () {
          if (identical(_activeEntry, entry)) {
            _activeEntry = null;
          }
        },
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }

  static void dismissCurrentImmediately() {
    final OverlayEntry? current = _activeEntry;
    _activeEntry = null;
    if (current != null && current.mounted) {
      current.remove();
    }
  }
}

class _CraftToastBanner extends StatefulWidget {
  final String message;
  final bool isSuccess;
  final Color backgroundColor;
  final Color textColor;
  final Color accentColor;
  final double bottomOffset;
  final Duration duration;
  final VoidCallback onRemoved;
  final VoidCallback onDispose;

  const _CraftToastBanner({
    required this.message,
    required this.isSuccess,
    required this.backgroundColor,
    required this.textColor,
    required this.accentColor,
    required this.bottomOffset,
    required this.duration,
    required this.onRemoved,
    required this.onDispose,
  });

  @override
  State<_CraftToastBanner> createState() => _CraftToastBannerState();
}

class _CraftToastBannerState extends State<_CraftToastBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _autoTimer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 145),
    );
    _controller.forward();
    _autoTimer = Timer(widget.duration, _dismiss);
  }

  void _dismiss() {
    if (_closing || !mounted) return;
    _closing = true;
    _autoTimer?.cancel();
    _controller.reverse().then((_) {
      if (mounted) widget.onRemoved();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _controller.dispose();
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double bottomPad = MediaQuery.paddingOf(context).bottom + widget.bottomOffset;
    final Color checkOnAccent = widget.accentColor.computeLuminance() > 0.52
        ? Colors.black
        : Colors.white;

    return Positioned(
      left: 24,
      right: 24,
      bottom: bottomPad,
      child: IgnorePointer(
        ignoring: true,
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final double t = _controller.value;
              final double curveT = _closing
                  ? Curves.easeInCubic.transform(t)
                  : Curves.easeOutBack.transform(t);
              final double scale = _closing ? (0.94 + 0.06 * curveT) : (0.86 + 0.14 * curveT);
              final double dy = _closing ? (1.0 - curveT) * -6.0 : (1.0 - curveT) * 18.0;

              return Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(scale: scale, child: child),
                ),
              );
            },
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  color: widget.backgroundColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: widget.textColor.withValues(alpha: 0.10),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.isSuccess)
                      CraftAnimatedCheck(
                        isChecked: true,
                        animateOnInitialChecked: true,
                        size: 20,
                        borderRadius: 10,
                        activeColor: widget.accentColor,
                        checkColor: checkOnAccent,
                        uncheckedBorderColor: widget.accentColor,
                        showUncheckedBox: false,
                      )
                    else
                      Icon(Icons.info_outline_rounded,
                          size: 19, color: widget.accentColor),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        widget.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.textColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared smooth bottom sheet animation style so modal sheets across the app
/// share a cohesive eased entrance and brisk exit instead of abrupt defaults.
const AnimationStyle craftSheetAnimationStyle = AnimationStyle(
  duration: Duration(milliseconds: 320),
  reverseDuration: Duration(milliseconds: 220),
  curve: Curves.easeOutCubic,
  reverseCurve: Curves.easeInCubic,
);

/// Finite entrance glow sweep around a rounded-rectangle card (inspired by
/// luminous Google Account cards). Animates once in the app's accent color when
/// the page enters, then settles cleanly to 0% idle GPU/CPU cost.
class CraftGlowBorderCard extends StatefulWidget {
  final Widget child;
  final Color accentColor;
  final BorderRadius borderRadius;
  final Duration duration;
  final double strokeWidth;

  const CraftGlowBorderCard({
    super.key,
    required this.child,
    required this.accentColor,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.duration = const Duration(milliseconds: 1850),
    this.strokeWidth = 1.25,
  });

  @override
  State<CraftGlowBorderCard> createState() => _CraftGlowBorderCardState();
}

class _CraftGlowBorderCardState extends State<CraftGlowBorderCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final double t = _controller.value;
          double opacity = 0.0;
          if (t > 0.0 && t < 1.0) {
            if (t < 0.18) {
              opacity = Curves.easeOutCubic.transform(t / 0.18);
            } else if (t > 0.65) {
              opacity = 1.0 - Curves.easeInCubic.transform((t - 0.65) / 0.35);
            } else {
              opacity = 1.0;
            }
          }
          return CustomPaint(
            foregroundPainter: opacity <= 0.004
                ? null
                : _GlowBorderSweepPainter(
                    progress: t,
                    opacity: opacity,
                    accentColor: widget.accentColor,
                    borderRadius: widget.borderRadius,
                    strokeWidth: widget.strokeWidth,
                  ),
            child: child,
          );
        },
      ),
    );
  }
}

class _GlowBorderSweepPainter extends CustomPainter {
  final double progress;
  final double opacity;
  final Color accentColor;
  final BorderRadius borderRadius;
  final double strokeWidth;

  const _GlowBorderSweepPainter({
    required this.progress,
    required this.opacity,
    required this.accentColor,
    required this.borderRadius,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0.004) return;
    final Rect rect = Offset.zero & size;
    final RRect rrect = borderRadius.toRRect(rect.deflate(strokeWidth * 0.5));
    final double angle = progress * math.pi * 2.2 - math.pi * 0.65;

    final SweepGradient gradient = SweepGradient(
      transform: GradientRotation(angle),
      colors: [
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.18 * opacity),
        accentColor.withValues(alpha: 0.42 * opacity),
        accentColor.withValues(alpha: 0.16 * opacity),
        accentColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.42, 0.64, 0.78, 0.90, 1.0],
    );

    // Pure double-pass SweepGradient strokes: zero MaskFilter.blur & zero saveLayer GPU cost.
    final SweepGradient softGradient = SweepGradient(
      transform: GradientRotation(angle),
      colors: [
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.06 * opacity),
        accentColor.withValues(alpha: 0.14 * opacity),
        accentColor.withValues(alpha: 0.06 * opacity),
        accentColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.40, 0.63, 0.78, 0.90, 1.0],
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = softGradient.createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 3.0,
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = gradient.createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _GlowBorderSweepPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.opacity != opacity ||
      oldDelegate.accentColor != accentColor;
}
