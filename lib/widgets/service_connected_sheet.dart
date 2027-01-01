import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'bouncing_widget.dart';
import 'high_craft_transitions.dart';

enum ConnectedServiceType { googleDrive, googleHealth }

/// Presents a polished bottom-sheet confirmation animation modeled on a modern
/// seamless connection flow after linking Google Drive or Google Health.
///
/// Timeline (~2.8 s):
/// 1. Shows the rounded-square service icon badge, title, and compact loading pill.
/// 2. Collapses the pill and glides the badge smoothly into the optical center.
/// 3. Blooms a soft brand-tinted radial aura outward behind the badge (pure
///    GPU gradients — zero `MaskFilter.blur` and zero `saveLayer`).
/// 4. Fades in `"<Service> is connected"`, subtitle, and a ghost-bordered `Done` pill.
Future<void> showServiceConnectedSheet({
  required BuildContext context,
  required ConnectedServiceType service,
  required bool isDark,
  bool isPremiumBlack = true,
  Color? accentColor,
  String? accountEmail,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.68 : 0.42),
    sheetAnimationStyle: craftSheetAnimationStyle,
    builder: (sheetCtx) => ServiceConnectedSheet(
      service: service,
      isDark: isDark,
      isPremiumBlack: isPremiumBlack,
      accentColor: accentColor,
      accountEmail: accountEmail,
    ),
  );
}

class ServiceConnectedSheet extends StatefulWidget {
  final ConnectedServiceType service;
  final bool isDark;
  final bool isPremiumBlack;
  final Color? accentColor;
  final String? accountEmail;

  const ServiceConnectedSheet({
    super.key,
    required this.service,
    required this.isDark,
    this.isPremiumBlack = true,
    this.accentColor,
    this.accountEmail,
  });

  @override
  State<ServiceConnectedSheet> createState() => _ServiceConnectedSheetState();
}

class _ServiceConnectedSheetState extends State<ServiceConnectedSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const double _totalSec = 2.85;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2850),
    )..forward();
    HapticFeedback.lightImpact();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _seg(double tSec, double start, double end) {
    if (end <= start) return tSec >= end ? 1.0 : 0.0;
    return ((tSec - start) / (end - start)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDrive = widget.service == ConnectedServiceType.googleDrive;
    final String serviceName = isDrive ? 'Google Drive' : 'Google Health';
    final String? cleanEmail = widget.accountEmail?.trim();
    final String subtitle = isDrive
        ? (cleanEmail != null && cleanEmail.isNotEmpty
            ? 'Signed in as $cleanEmail'
            : 'Your backups now sync privately to Google Drive.')
        : 'Runs, calories, and water are ready to sync.';

    final Color sheetBg = widget.isDark
        ? (widget.isPremiumBlack
            ? const Color(0xFF121214)
            : Theme.of(context).colorScheme.surfaceContainerLow)
        : Colors.white;
    final Color badgeBg = widget.isDark
        ? const Color(0xFF1B1B1F)
        : const Color(0xFFF3F4F8);
    final Color badgeBorder = widget.isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.07);
    final Color textColor = widget.isDark ? Colors.white : const Color(0xFF111216);
    final Color subTextColor =
        widget.isDark ? const Color(0xFF8E909A) : const Color(0xFF686B76);
    final Color closeBg = widget.isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.06);
    final Color doneBorder = widget.isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.12);
    final Color doneBg = widget.isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.black.withValues(alpha: 0.04);

    // Brand-inspired radial glow tint colors (matching Drive / Health icons).
    final Color glowPrimary = isDrive
        ? const Color(0xFF0F9D58) // Drive green
        : const Color(0xFFEA4335); // Health warm coral-red
    final Color glowSecondary = isDrive
        ? const Color(0xFF4285F4) // Drive blue
        : const Color(0xFF4285F4); // Health blue
    final Color glowWarm = isDrive
        ? const Color(0xFFF4B400) // Drive yellow
        : const Color(0xFFFBBC04); // Health gold

    final double bottomPad = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomPad + 10),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double tSec = _controller.value * _totalSec;

          // Phase 1 -> 2: Initial pill & title collapse cleanly (0.35 -> 0.72s).
          final double preOut =
              1.0 - Curves.easeInCubic.transform(_seg(tSec, 0.35, 0.68));
          final double preScale = 0.86 + 0.14 * preOut;

          // Badge glides gently from upper slot to optical center (0.38 -> 0.96s).
          final double glide =
              Curves.easeInOutCubic.transform(_seg(tSec, 0.38, 0.96));
          final double badgeDy = -22.0 * (1.0 - glide);
          final double pulseWave =
              math.sin(_seg(tSec, 1.05, 1.65) * math.pi);
          final double badgeScale = 0.96 + 0.04 * glide + 0.06 * pulseWave;

          // Phase 3: Soft radial brand-colored bloom behind badge (1.00 -> 2.15s).
          final double glowIn =
              Curves.easeOutCubic.transform(_seg(tSec, 1.00, 1.48));
          final double glowSettle =
              1.0 - 0.72 * Curves.easeInOutCubic.transform(_seg(tSec, 1.55, 2.25));
          final double glowOpacity = (glowIn * glowSettle).clamp(0.0, 1.0);
          final double glowRadius = 0.28 + 0.68 * glowIn;

          // Phase 4: Connected headline, subtitle, and Done pill fade up (1.92 -> 2.52s).
          final double postIn =
              Curves.easeOutCubic.transform(_seg(tSec, 1.92, 2.48));
          final double postSlide = (1.0 - postIn) * 14.0;

          final double spinnerAngle = tSec * 6.5;

          return ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Container(
              height: 382,
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: widget.isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                  width: 0.8,
                ),
              ),
              child: Stack(
                children: [
                  // Soft expanding brand-tinted ambient glow behind the icon tile.
                  if (glowOpacity > 0.01)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(0, -0.14),
                            radius: glowRadius,
                            colors: [
                              glowPrimary.withValues(
                                alpha: (widget.isDark ? 0.30 : 0.20) * glowOpacity,
                              ),
                              glowWarm.withValues(
                                alpha: (widget.isDark ? 0.16 : 0.12) * glowOpacity,
                              ),
                              glowSecondary.withValues(
                                alpha: (widget.isDark ? 0.10 : 0.08) * glowOpacity,
                              ),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.34, 0.64, 1.0],
                          ),
                        ),
                      ),
                    ),

                  // Grabber handle
                  Positioned(
                    top: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: widget.isDark
                              ? Colors.white.withValues(alpha: 0.20)
                              : Colors.black.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ),

                  // Top-left circular close button
                  Positioned(
                    top: 18,
                    left: 18,
                    child: BouncingWidget(
                      key: const Key('service_connected_close_btn'),
                      pressedScale: 0.90,
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: closeBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: textColor,
                          size: 18,
                        ),
                      ),
                    ),
                  ),

                  // Centered badge & state choreography
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 48, 26, 26),
                    child: Column(
                      children: [
                        const Spacer(flex: 3),
                        Transform.translate(
                          offset: Offset(0, badgeDy),
                          child: Transform.scale(
                            scale: badgeScale,
                            child: Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(23),
                                border: Border.all(
                                  color: badgeBorder,
                                  width: 1.0,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: isDrive
                                  ? const _GoogleDriveBadgeIcon(size: 46)
                                  : const _GoogleHealthBadgeIcon(size: 46),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Stacked initial connecting state -> final connected state
                        SizedBox(
                          height: 168,
                          width: double.infinity,
                          child: Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              if (preOut > 0.01)
                                Opacity(
                                  opacity: preOut,
                                  child: Transform.scale(
                                    scale: preScale,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          serviceName,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -0.2,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Container(
                                          width: 196,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: widget.isDark
                                                ? Colors.white
                                                : Colors.black,
                                            borderRadius:
                                                BorderRadius.circular(22),
                                          ),
                                          alignment: Alignment.center,
                                          child: Transform.rotate(
                                            angle: spinnerAngle,
                                            child: CustomPaint(
                                              size: const Size(18, 18),
                                              painter: _ArcSpinnerPainter(
                                                color: widget.isDark
                                                    ? Colors.black
                                                    : Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (postIn > 0.01)
                                Opacity(
                                  opacity: postIn,
                                  child: Transform.translate(
                                    offset: Offset(0, postSlide),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '$serviceName is connected',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.3,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 320,
                                          ),
                                          child: Text(
                                            subtitle,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: subTextColor,
                                              fontSize: 13.5,
                                              height: 1.38,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 22),
                                        SizedBox(
                                          width: double.infinity,
                                          child: BouncingWidget(
                                            key: const Key(
                                              'service_connected_done_btn',
                                            ),
                                            pressedScale: 0.96,
                                            onTap: () =>
                                                Navigator.of(context).pop(),
                                            child: Container(
                                              height: 48,
                                              decoration: BoxDecoration(
                                                color: doneBg,
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                                border: Border.all(
                                                  color: doneBorder,
                                                  width: 0.9,
                                                ),
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                'Done',
                                                style: TextStyle(
                                                  color: textColor,
                                                  fontSize: 15,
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
                        const Spacer(flex: 1),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ArcSpinnerPainter extends CustomPainter {
  final Color color;

  const _ArcSpinnerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width * 0.5, size.height * 0.5);
    final double r = size.width * 0.36;
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    // Crisp 8-tick subtle radial spinner matching the reference video pill.
    for (int i = 0; i < 8; i++) {
      final double a = i * math.pi / 4;
      final double alpha = 0.20 + 0.80 * (i / 7.0);
      p.color = color.withValues(alpha: alpha);
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * r * 0.56, c.dy + math.sin(a) * r * 0.56),
        Offset(c.dx + math.cos(a) * r * 1.15, c.dy + math.sin(a) * r * 1.15),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArcSpinnerPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Crisp multi-color Google Drive triangle ribbon icon.
class _GoogleDriveBadgeIcon extends StatelessWidget {
  final double size;

  const _GoogleDriveBadgeIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: const _GoogleDrivePainter(),
    );
  }
}

class _GoogleDrivePainter extends CustomPainter {
  const _GoogleDrivePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final double topY = h * 0.14;
    final double botY = h * 0.84;
    final double band = w * 0.24;

    // Green left ribbon
    final Path green = Path()
      ..moveTo(w * 0.50, topY)
      ..lineTo(w * 0.12, botY - band * 0.45)
      ..lineTo(w * 0.24, botY)
      ..lineTo(w * 0.58, topY + band * 0.62)
      ..close();

    // Blue bottom ribbon
    final Path blue = Path()
      ..moveTo(w * 0.24, botY)
      ..lineTo(w * 0.76, botY)
      ..lineTo(w * 0.88, botY - band * 0.72)
      ..lineTo(w * 0.36, botY - band * 0.72)
      ..close();

    // Yellow right ribbon
    final Path yellow = Path()
      ..moveTo(w * 0.50, topY)
      ..lineTo(w * 0.62, topY + band * 0.62)
      ..lineTo(w * 0.88, botY - band * 0.72)
      ..lineTo(w * 0.76, botY)
      ..close();

    canvas.drawPath(green, Paint()..color = const Color(0xFF0F9D58));
    canvas.drawPath(yellow, Paint()..color = const Color(0xFFF4B400));
    canvas.drawPath(blue, Paint()..color = const Color(0xFF4285F4));

    // Tiny darker corner fold accents for subtle depth
    final Path foldLeft = Path()
      ..moveTo(w * 0.24, botY)
      ..lineTo(w * 0.36, botY - band * 0.72)
      ..lineTo(w * 0.42, botY - band * 0.44)
      ..close();
    canvas.drawPath(foldLeft, Paint()..color = const Color(0xFF0B8043));

    final Path foldRight = Path()
      ..moveTo(w * 0.76, botY)
      ..lineTo(w * 0.88, botY - band * 0.72)
      ..lineTo(w * 0.71, botY - band * 0.72)
      ..close();
    canvas.drawPath(foldRight, Paint()..color = const Color(0xFFE09E00));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Crisp multi-color Google Health Connect heart ribbon icon.
class _GoogleHealthBadgeIcon extends StatelessWidget {
  final double size;

  const _GoogleHealthBadgeIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: const _GoogleHealthColorPainter(),
    );
  }
}

class _GoogleHealthColorPainter extends CustomPainter {
  const _GoogleHealthColorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.175
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Right warm lobe (Red / Coral)
    final Path red = Path()
      ..moveTo(w * 0.50, h * 0.34)
      ..cubicTo(w * 0.56, h * 0.17, w * 0.84, h * 0.18, w * 0.84, h * 0.40)
      ..cubicTo(w * 0.84, h * 0.54, w * 0.74, h * 0.65, w * 0.62, h * 0.75);

    // Bottom right tip (Yellow)
    final Path yellow = Path()
      ..moveTo(w * 0.62, h * 0.75)
      ..lineTo(w * 0.50, h * 0.84)
      ..lineTo(w * 0.39, h * 0.75);

    // Left lower arm (Green)
    final Path green = Path()
      ..moveTo(w * 0.39, h * 0.75)
      ..cubicTo(w * 0.26, h * 0.64, w * 0.16, h * 0.54, w * 0.16, h * 0.40);

    // Left upper lobe (Blue)
    final Path blue = Path()
      ..moveTo(w * 0.16, h * 0.40)
      ..cubicTo(w * 0.16, h * 0.18, w * 0.44, h * 0.17, w * 0.50, h * 0.34);

    canvas.drawPath(yellow, stroke..color = const Color(0xFFFBBC04));
    canvas.drawPath(green, stroke..color = const Color(0xFF34A853));
    canvas.drawPath(red, stroke..color = const Color(0xFFEA4335));
    canvas.drawPath(blue, stroke..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
