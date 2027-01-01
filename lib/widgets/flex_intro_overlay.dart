import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'bouncing_widget.dart';

/// Displays Flex, the app's 3D dumbbell AI mascot, with an optional
/// coordinate-matched eyelid blink overlay.
class FlexMascotView extends StatelessWidget {
  final double width;
  /// `0.0` = eyes open, `1.0` = eyes gently closed.
  final double blinkAmount;

  const FlexMascotView({
    super.key,
    required this.width,
    this.blinkAmount = 0.0,
  });

  static const double _aspectRatio = 880 / 368;

  @override
  Widget build(BuildContext context) {
    final double height = width / _aspectRatio;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/flex_mascot.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
          if (blinkAmount > 0.01)
            CustomPaint(
              painter: _FlexBlinkPainter(blinkAmount: blinkAmount),
            ),
        ],
      ),
    );
  }
}

/// Paints soft cylinder-shaded eyelids over Flex's sampled eye coordinates
/// (`LEFT: x 0.4195..0.4685`, `RIGHT: x 0.5335..0.5825`, `y 0.3943..0.5818`).
class _FlexBlinkPainter extends CustomPainter {
  final double blinkAmount;

  _FlexBlinkPainter({required this.blinkAmount});

  @override
  void paint(Canvas canvas, Size size) {
    final double t = blinkAmount.clamp(0.0, 1.0);
    final double w = size.width;
    final double h = size.height;

    final Rect leftEye = Rect.fromLTRB(
      w * 0.4165,
      h * 0.388,
      w * 0.4715,
      h * 0.588,
    );
    final Rect rightEye = Rect.fromLTRB(
      w * 0.5305,
      h * 0.388,
      w * 0.5855,
      h * 0.588,
    );

    final Paint lidPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [
          Color(0xFFF6F5F9),
          Color(0xFFECECF4),
          Color(0xFFD8DAE8),
        ],
      ).createShader(Rect.fromLTRB(0, h * 0.36, 0, h * 0.62));

    final Paint slitPaint = Paint()
      ..color = const Color(0xFF0A0C10)
      ..style = PaintingStyle.fill;

    for (final Rect eye in [leftEye, rightEye]) {
      // Top & bottom eyelids meet smoothly near vertical center.
      final double coverFrac = (t * 0.94).clamp(0.0, 0.94);
      final double topH = eye.height * 0.54 * coverFrac;
      final double botH = eye.height * 0.46 * coverFrac;
      final double padX = eye.width * 0.08;

      if (t >= 0.88) {
        // Fully closed cute pill-shaped eyelid matching Flex's calm blink.
        final RRect fullLid = RRect.fromRectAndRadius(
          Rect.fromLTRB(
            eye.left - padX,
            eye.top - 1,
            eye.right + padX,
            eye.bottom + 1,
          ),
          Radius.circular(eye.width * 0.45),
        );
        canvas.drawRRect(fullLid, lidPaint);

        final double lineW = eye.width * 0.88;
        final double lineH = (eye.height * 0.085).clamp(1.6, 3.2);
        final RRect slit = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(eye.center.dx, eye.top + eye.height * 0.54),
            width: lineW,
            height: lineH,
          ),
          Radius.circular(lineH * 0.5),
        );
        canvas.drawRRect(slit, slitPaint);
      } else {
        final RRect topLid = RRect.fromRectAndRadius(
          Rect.fromLTRB(
            eye.left - padX,
            eye.top - 1,
            eye.right + padX,
            eye.top + topH + 1,
          ),
          Radius.circular(eye.width * 0.40),
        );
        final RRect botLid = RRect.fromRectAndRadius(
          Rect.fromLTRB(
            eye.left - padX,
            eye.bottom - botH - 1,
            eye.right + padX,
            eye.bottom + 1,
          ),
          Radius.circular(eye.width * 0.40),
        );
        canvas.drawRRect(topLid, lidPaint);
        canvas.drawRRect(botLid, lidPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FlexBlinkPainter oldDelegate) =>
      oldDelegate.blinkAmount != blinkAmount;
}

/// Full-screen one-time welcome overlay for Flex, the AI mascot.
///
/// Choreography:
/// 1. Soft radial backdrop wash fades in.
/// 2. Luminous orb rises from bottom center and playfully unfurls into Flex.
/// 3. Speech bubble above Flex cycles through 3 short greetings using a
///    twinkling 4-point star stardust dissolve/materialize transition.
/// 4. "Meet Flex" copy and "Continue" pill settle cleanly underneath.
///
/// Pure `CustomPainter` + GPU gradients — zero `MaskFilter.blur` or `saveLayer`.
class FlexIntroOverlay extends StatefulWidget {
  final String userName;
  final bool isDark;
  final bool isPremiumBlack;
  final Color accentColor;
  final Color onAccentColor;
  final VoidCallback onDismiss;

  const FlexIntroOverlay({
    super.key,
    required this.userName,
    required this.isDark,
    required this.isPremiumBlack,
    required this.accentColor,
    required this.onAccentColor,
    required this.onDismiss,
  });

  @override
  State<FlexIntroOverlay> createState() => _FlexIntroOverlayState();
}

class _FlexIntroOverlayState extends State<FlexIntroOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _idleController;
  late final AnimationController _exitController;
  late final List<String> _messages;
  late final List<_SparkleSeed> _sparkles;
  bool _isDismissing = false;

  // Timeline constants (seconds).
  static const double _introDurationSec = 11.5;

  @override
  void initState() {
    super.initState();
    _messages = [
      _greetingFor(widget.userName),
      'I can build workouts & runs.',
      'I can plan meals & hit goals.',
    ];
    _sparkles = _generateSparkles(34);

    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 11500),
    )..forward();

    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7600),
    )..repeat();

    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _introController.dispose();
    _idleController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  static String _greetingFor(String rawName) {
    final String trimmed = rawName.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'my name') {
      return 'Hey there!';
    }
    final String first = trimmed.split(RegExp(r'\s+')).first;
    return 'Hey $first!';
  }

  static List<_SparkleSeed> _generateSparkles(int count) {
    final List<_SparkleSeed> list = [];
    for (int i = 0; i < count; i++) {
      int h = (i + 17) * 374761393;
      h = (h ^ (h >> 13)) * 1274126177;
      h = (h ^ (h >> 16)) & 0x7FFFFFFF;
      final double nx = ((h & 0xFF) / 255.0) * 2.0 - 1.0; // -1..1
      final double ny = (((h >> 8) & 0xFF) / 255.0) * 2.0 - 1.0; // -1..1
      final double size = 3.2 + (((h >> 16) & 0xFF) / 255.0) * 5.8;
      final double phase = (((h >> 24) & 0x7F) / 127.0) * math.pi * 2.0;
      list.add(_SparkleSeed(nx: nx, ny: ny, size: size, phase: phase));
    }
    return list;
  }

  Future<void> _handleDismiss() async {
    if (_isDismissing) return;
    _isDismissing = true;
    HapticFeedback.lightImpact();
    await _exitController.forward();
    if (mounted) {
      widget.onDismiss();
    }
  }

  double _seg(double tSec, double start, double end) {
    if (end <= start) return tSec >= end ? 1.0 : 0.0;
    return ((tSec - start) / (end - start)).clamp(0.0, 1.0);
  }

  /// Cute periodic blink curve returning `0.0` (open) to `1.0` (closed).
  double _blinkAmount(double idleProgress) {
    // Calm natural blinks every ~2.6s with one playful double blink per 7.6s cycle.
    final double sec = idleProgress * 7.6;
    return math.max(
      _singleBlink(sec, 2.30),
      math.max(_singleBlink(sec, 5.10), _singleBlink(sec, 5.44)),
    );
  }

  double _singleBlink(double sec, double at) {
    final double d = sec - at;
    if (d < 0 || d > 0.24) return 0.0;
    if (d < 0.09) return Curves.easeInQuad.transform(d / 0.09);
    if (d < 0.15) return 1.0;
    return 1.0 - Curves.easeOutQuad.transform((d - 0.15) / 0.09);
  }

  @override
  Widget build(BuildContext context) {
    final Color glowTint = widget.isPremiumBlack
        ? (widget.isDark
            ? const Color(0xFF283768)
            : const Color(0xFFD5DDF5))
        : widget.accentColor.withValues(alpha: widget.isDark ? 0.34 : 0.18);
    final Color topBg = widget.isDark
        ? Color.alphaBlend(
            glowTint.withValues(alpha: widget.isPremiumBlack ? 0.58 : 0.42),
            const Color(0xFF04060D),
          )
        : Color.alphaBlend(
            glowTint.withValues(alpha: 0.45),
            const Color(0xFFF6F6FA),
          );
    final Color bottomBg = widget.isDark ? Colors.black : Colors.white;
    final Color textColor = widget.isDark ? Colors.white : const Color(0xFF101116);
    final Color subTextColor =
        widget.isDark ? const Color(0xFF9EA2B0) : const Color(0xFF5D6170);
    final Color bubbleFill = widget.isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.90);
    final Color bubbleBorder = widget.isDark
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.black.withValues(alpha: 0.08);
    final Color sparkleColor = widget.isDark
        ? const Color(0xFFEAF0FF)
        : widget.accentColor.withValues(alpha: 0.85);
    final Color buttonBg = widget.isPremiumBlack
        ? (widget.isDark ? Colors.white : Colors.black)
        : widget.accentColor;
    final Color buttonFg = widget.isPremiumBlack
        ? (widget.isDark ? Colors.black : Colors.white)
        : widget.onAccentColor;

    final double topPad = MediaQuery.paddingOf(context).top;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleDismiss();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double flexWidth =
              (constraints.maxWidth * 0.72).clamp(210.0, 296.0);

          return AnimatedBuilder(
            animation: Listenable.merge([
              _introController,
              _idleController,
              _exitController,
            ]),
            builder: (context, _) {
              final double tSec = _introController.value * _introDurationSec;
              final double idle = _idleController.value;
              final double exitT = Curves.easeInCubic.transform(_exitController.value);
              final double overallOpacity = (1.0 - exitT).clamp(0.0, 1.0);
              final double exitScale = 1.0 - 0.04 * exitT;

              // Phase 1: Backdrop wash (0.0 -> 0.85s)
              final double bgFade =
                  Curves.easeOutCubic.transform(_seg(tSec, 0.0, 0.85));

              // Phase 2: Luminous orb launches upward and cleanly hands off before Flex expands (0.10 -> 0.86s)
              final double orbMove =
                  Curves.easeOutCubic.transform(_seg(tSec, 0.10, 0.72));
              final double orbFadeIn =
                  Curves.easeOut.transform(_seg(tSec, 0.08, 0.24));
              final double orbFadeOut =
                  1.0 - Curves.easeInCubic.transform(_seg(tSec, 0.64, 0.84));
              final double orbOpacity = (orbFadeIn * orbFadeOut).clamp(0.0, 1.0);
              final double orbShrink =
                  1.0 - 0.35 * Curves.easeInCubic.transform(_seg(tSec, 0.66, 0.84));
              final double orbSize = (24.0 + 70.0 * orbMove) * orbShrink;
              final double orbOffsetY = (1.0 - orbMove) * 190.0;

              // Phase 3: Flex morph-pop entrance with clean handoff (0.70 -> 1.50s)
              final double flexReveal =
                  Curves.easeOutBack.transform(_seg(tSec, 0.70, 1.50));
              final double flexOpacity =
                  Curves.easeOutCubic.transform(_seg(tSec, 0.70, 0.94));
              final double flexScaleX = (0.48 + 0.52 * flexReveal).clamp(0.35, 1.15);
              final double flexScaleY =
                  (0.56 + 0.44 * flexReveal).clamp(0.45, 1.14);
              final double introTilt =
                  (1.0 - Curves.easeOutCubic.transform(_seg(tSec, 0.72, 1.50))) *
                      -0.22;

              // Phase 4: Calm idle float + playful tilt + blink
              final double idleWeight =
                  Curves.easeInOut.transform(_seg(tSec, 1.40, 2.10));
              final double floatY =
                  math.sin(idle * math.pi * 2.0) * 6.5 * idleWeight;
              final double idleTilt =
                  math.sin(idle * math.pi * 2.0 + 0.6) * 0.085 * idleWeight;
              final double blink = tSec > 1.8 ? _blinkAmount(idle) : 0.0;

              // Phase 5: Bottom copy & Continue pill (1.45 -> 2.15s)
              final double copyFade =
                  Curves.easeOutCubic.transform(_seg(tSec, 1.45, 2.10));
              final double copySlide = (1.0 - copyFade) * 18.0;

              // Phase 6: Speech bubble sequence + stardust transitions
              final _BubbleFrame bubble = _computeBubbleFrame(tSec);

              return Opacity(
                opacity: overallOpacity,
                child: Transform.scale(
                  scale: exitScale,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Soft ambient vertical gradient backdrop
                      Opacity(
                        opacity: bgFade,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.0, 0.56, 1.0],
                              colors: [topBg, bottomBg, bottomBg],
                            ),
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(0, -0.08),
                                radius: 0.78,
                                colors: [
                                  glowTint.withValues(
                                    alpha: widget.isDark ? 0.52 : 0.42,
                                  ),
                                  glowTint.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Foreground content
                      SafeArea(
                        top: false,
                        bottom: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            topPad + 20,
                            24,
                            bottomPad + 24,
                          ),
                          child: Column(
                            children: [
                              const Spacer(flex: 3),

                              // Speech bubble + stardust zone directly above Flex
                              SizedBox(
                                height: 108,
                                width: double.infinity,
                                child: Stack(
                                  alignment: Alignment.bottomCenter,
                                  clipBehavior: Clip.none,
                                  children: [
                                    if (bubble.sparkleStrength > 0.01)
                                      Positioned.fill(
                                        child: RepaintBoundary(
                                          child: CustomPaint(
                                            painter: _SparkleBurstPainter(
                                              seeds: _sparkles,
                                              strength: bubble.sparkleStrength,
                                              drift: bubble.sparkleDrift,
                                              idlePhase: idle * math.pi * 2.0,
                                              color: sparkleColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (bubble.bubbleOpacity > 0.01)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 10),
                                        child: Opacity(
                                          opacity: bubble.bubbleOpacity,
                                          child: Transform.translate(
                                            offset: Offset(
                                              0,
                                              bubble.bubbleOffsetY,
                                            ),
                                            child: Transform.scale(
                                              scale: bubble.bubbleScale,
                                              alignment: Alignment.bottomCenter,
                                              child: _FlexSpeechBubble(
                                                text: _messages[bubble.index],
                                                fillColor: bubbleFill,
                                                borderColor: bubbleBorder,
                                                textColor: textColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              // Center mascot & orb pop stage
                              SizedBox(
                                height: flexWidth / 2.1 + 36,
                                child: Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    if (orbOpacity > 0.01)
                                      Transform.translate(
                                        offset: Offset(0, orbOffsetY),
                                        child: Opacity(
                                          opacity: orbOpacity,
                                          child: Container(
                                            width: orbSize,
                                            height: orbSize,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: RadialGradient(
                                                center: const Alignment(
                                                  -0.24,
                                                  -0.28,
                                                ),
                                                radius: 0.9,
                                                colors: widget.isDark
                                                    ? const [
                                                        Colors.white,
                                                        Color(0xFFDDE3F8),
                                                        Color(0xFF9EA8CE),
                                                      ]
                                                    : const [
                                                        Colors.white,
                                                        Color(0xFFE7ECFA),
                                                        Color(0xFFC2CAE5),
                                                      ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (flexOpacity > 0.01)
                                      Opacity(
                                        opacity: flexOpacity,
                                        child: Transform.translate(
                                          offset: Offset(0, floatY),
                                          child: Transform.rotate(
                                            angle: introTilt + idleTilt,
                                            child: Transform.scale(
                                              scaleX: flexScaleX,
                                              scaleY: flexScaleY,
                                              child: FlexMascotView(
                                                width: flexWidth,
                                                blinkAmount: blink,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              const Spacer(flex: 2),

                              // Intro copy + Continue CTA
                              Opacity(
                                opacity: copyFade,
                                child: Transform.translate(
                                  offset: Offset(0, copySlide),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Meet Flex',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 25,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.4,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 300,
                                        ),
                                        child: Text(
                                          'Your AI coach for workouts, runs, and meals — ready whenever you are.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: subTextColor,
                                            fontSize: 14.5,
                                            height: 1.42,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                      Text(
                                        'Uses your own API key · stays private on your device.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: subTextColor.withValues(
                                            alpha: 0.72,
                                          ),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      SizedBox(
                                        width: double.infinity,
                                        child: BouncingWidget(
                                          key: const Key(
                                            'flex_intro_continue_btn',
                                          ),
                                          pressedScale: 0.96,
                                          onTap: _handleDismiss,
                                          child: Container(
                                            height: 52,
                                            decoration: BoxDecoration(
                                              color: buttonBg,
                                              borderRadius:
                                                  BorderRadius.circular(26),
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              'Continue',
                                              style: TextStyle(
                                                color: buttonFg,
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  _BubbleFrame _computeBubbleFrame(double tSec) {
    // Bubble 0: 2.05 -> 4.55 (sparkle dissolve 4.35 -> 5.05)
    // Bubble 1: 4.95 -> 7.45 (sparkle dissolve 7.25 -> 7.95)
    // Bubble 2: 7.85 -> 10.35 (sparkle dissolve 10.15 -> ambient drift after 10.8)
    if (tSec < 2.00) {
      return const _BubbleFrame(
        index: 0,
        bubbleOpacity: 0.0,
        bubbleOffsetY: 12.0,
        bubbleScale: 0.88,
        sparkleStrength: 0.0,
        sparkleDrift: 0.0,
      );
    }

    const List<(double, double)> windows = [
      (2.05, 4.50),
      (4.95, 7.40),
      (7.85, 10.30),
    ];

    for (int i = 0; i < windows.length; i++) {
      final (double start, double end) = windows[i];
      if (tSec >= start - 0.15 && tSec <= end + 0.30) {
        final double inT = Curves.easeOutBack.transform(_seg(tSec, start, start + 0.42));
        final double inFade = Curves.easeOutCubic.transform(_seg(tSec, start, start + 0.28));
        final double outFade = 1.0 - Curves.easeInCubic.transform(_seg(tSec, end - 0.22, end + 0.12));
        final double opacity = (inFade * outFade).clamp(0.0, 1.0);
        final double burstIn =
            math.sin(_seg(tSec, start - 0.15, start + 0.45) * math.pi);
        final double burstOut =
            math.sin(_seg(tSec, end - 0.20, end + 0.30) * math.pi);
        return _BubbleFrame(
          index: i,
          bubbleOpacity: opacity,
          bubbleOffsetY: (1.0 - inFade) * 10.0,
          bubbleScale: (0.88 + 0.12 * inT).clamp(0.84, 1.06),
          sparkleStrength: math.max(burstIn * 0.85, burstOut),
          sparkleDrift: _seg(tSec, end - 0.20, end + 0.30),
        );
      }
    }

    // Gentle persistent ambient stardust twinkle after the third bubble dissolves.
    final double settle = Curves.easeOut.transform(_seg(tSec, 10.30, 11.10));
    return _BubbleFrame(
      index: 2,
      bubbleOpacity: 0.0,
      bubbleOffsetY: 0.0,
      bubbleScale: 1.0,
      sparkleStrength: 0.38 * settle,
      sparkleDrift: 1.0,
    );
  }
}

class _BubbleFrame {
  final int index;
  final double bubbleOpacity;
  final double bubbleOffsetY;
  final double bubbleScale;
  final double sparkleStrength;
  final double sparkleDrift;

  const _BubbleFrame({
    required this.index,
    required this.bubbleOpacity,
    required this.bubbleOffsetY,
    required this.bubbleScale,
    required this.sparkleStrength,
    required this.sparkleDrift,
  });
}

class _FlexSpeechBubble extends StatelessWidget {
  final String text;
  final Color fillColor;
  final Color borderColor;
  final Color textColor;

  const _FlexSpeechBubble({
    required this.text,
    required this.fillColor,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SpeechBubblePainter(
        fillColor: fillColor,
        borderColor: borderColor,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 13, 22, 21),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: textColor,
            fontSize: 16.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }
}

class _SpeechBubblePainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;

  _SpeechBubblePainter({
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double tailH = 9.0;
    const double tailHalfW = 9.0;
    const double r = 18.0;
    final double bodyBottom = size.height - tailH;
    final double cx = size.width * 0.5;

    final Path path = Path()
      ..moveTo(r, 0)
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, bodyBottom - r)
      ..quadraticBezierTo(size.width, bodyBottom, size.width - r, bodyBottom)
      ..lineTo(cx + tailHalfW, bodyBottom)
      ..quadraticBezierTo(cx + 2, bodyBottom + tailH, cx, bodyBottom + tailH)
      ..quadraticBezierTo(cx - 2, bodyBottom + tailH, cx - tailHalfW, bodyBottom)
      ..lineTo(r, bodyBottom)
      ..quadraticBezierTo(0, bodyBottom, 0, bodyBottom - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();

    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _SpeechBubblePainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor;
}

class _SparkleSeed {
  final double nx;
  final double ny;
  final double size;
  final double phase;

  const _SparkleSeed({
    required this.nx,
    required this.ny,
    required this.size,
    required this.phase,
  });
}

class _SparkleBurstPainter extends CustomPainter {
  final List<_SparkleSeed> seeds;
  final double strength;
  final double drift;
  final double idlePhase;
  final Color color;

  _SparkleBurstPainter({
    required this.seeds,
    required this.strength,
    required this.drift,
    required this.idlePhase,
    required this.color,
  });

  static final Path _star4 = _makeStar4();

  static Path _makeStar4() {
    final Path path = Path();
    for (int i = 0; i < 8; i++) {
      final double r = i.isEven ? 1.0 : 0.24;
      final double a = -math.pi / 2 + i * math.pi / 4;
      final double x = math.cos(a) * r;
      final double y = math.sin(a) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width * 0.5;
    final double cy = size.height * 0.45;
    final double spreadX = size.width * 0.36;
    final double spreadY = size.height * 0.42;
    final Paint paint = Paint()..style = PaintingStyle.fill;

    for (final _SparkleSeed s in seeds) {
      final double twinkle =
          0.42 + 0.58 * (0.5 + 0.5 * math.sin(idlePhase * 2.0 + s.phase));
      final double alpha = (strength * twinkle).clamp(0.0, 0.92);
      if (alpha < 0.04) continue;
      final double expand = 0.72 + 0.48 * drift;
      final double px = cx + s.nx * spreadX * expand;
      final double py = cy + s.ny * spreadY * expand - drift * 12.0;
      final double r = s.size * (0.72 + 0.42 * twinkle);

      paint.color = color.withValues(alpha: alpha);
      canvas.save();
      canvas.translate(px, py);
      canvas.scale(r);
      canvas.drawPath(_star4, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleBurstPainter oldDelegate) =>
      oldDelegate.strength != strength ||
      oldDelegate.drift != drift ||
      oldDelegate.idlePhase != idlePhase ||
      oldDelegate.color != color;
}
