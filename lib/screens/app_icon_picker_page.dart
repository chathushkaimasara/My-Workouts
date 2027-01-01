import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/app_icon_service.dart';
import '../state/workout_state.dart';
import '../widgets/bouncing_widget.dart';

/// Full-screen horizontal carousel App Icon picker inspired by sleek dark
/// hardware previews: showcases each My Workouts launcher icon inside a
/// stylized phone frame with depth-of-field side previews, stretched pill
/// pagination, animated title/subtitle transitions, and a bottom `Use <Name>` CTA.
///
/// Optimized for steady 60/120 fps and low memory:
/// - Scroll-driven transforms listen to `_pageController` locally per card
///   (zero full-page `setState` calls while swiping).
/// - Previews decode via `cacheWidth` to avoid keeping full 1446px bitmaps in RAM.
/// - Adjacent card blur is quantized and skipped off-center/when centered.
/// - Static phone bezel & vignette are isolated behind [RepaintBoundary].
class AppIconPickerPage extends StatefulWidget {
  final WorkoutState appState;

  const AppIconPickerPage({super.key, required this.appState});

  @override
  State<AppIconPickerPage> createState() => _AppIconPickerPageState();
}

class _AppIconPickerPageState extends State<AppIconPickerPage>
    with SingleTickerProviderStateMixin {
  late final PageController _pageController;
  late final AnimationController _entranceController;
  late final CurvedAnimation _entranceCurved;
  late final Animation<Offset> _entranceSlide;
  late int _focusedIndex;
  bool _applying = false;

  static const double _viewportFraction = 0.42;

  // Quantized blur filters cached statically so scrolling never allocates filters per frame.
  static final ImageFilter _blurLow = ImageFilter.blur(sigmaX: 1.4, sigmaY: 1.4);
  static final ImageFilter _blurMid = ImageFilter.blur(sigmaX: 2.4, sigmaY: 2.4);
  static final ImageFilter _blurHigh = ImageFilter.blur(sigmaX: 3.4, sigmaY: 3.4);

  @override
  void initState() {
    super.initState();
    final String activeId =
        AppIconService.normalizeIconId(widget.appState.appIconId);
    final int idx = appIconOptions.indexWhere((o) => o.id == activeId);
    _focusedIndex = idx >= 0 ? idx : 0;

    _pageController = PageController(
      initialPage: _focusedIndex,
      viewportFraction: _viewportFraction,
    );

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _entranceCurved = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _entranceSlide = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(_entranceCurved);
    _entranceController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _entranceCurved.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _animateToPage(int index) {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _applyIcon(AppIconOption option) async {
    if (_applying) return;
    if (widget.appState.appIconId == option.id) return;
    setState(() => _applying = true);
    HapticFeedback.mediumImpact();
    await widget.appState.setAppIcon(option.id);
    if (!mounted) return;
    setState(() => _applying = false);
  }

  double _currentPageFor(int fallback) {
    if (_pageController.hasClients &&
        _pageController.position.haveDimensions) {
      return _pageController.page ?? fallback.toDouble();
    }
    return fallback.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final double topPad = MediaQuery.paddingOf(context).top;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;
    final double dpr = MediaQuery.devicePixelRatioOf(context);

    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final AppIconOption focused = appIconOptions[_focusedIndex];
        final bool isCurrent =
            AppIconService.normalizeIconId(widget.appState.appIconId) ==
                focused.id;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                Column(
                  children: [
                    // Hardware phone preview stage with depth-of-field icon carousel
                    Expanded(
                      child: FadeTransition(
                        opacity: _entranceCurved,
                        child: SlideTransition(
                          position: _entranceSlide,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final double w = constraints.maxWidth;
                              final double h = constraints.maxHeight;
                              final double iconTileSize =
                                  (w * 0.255).clamp(84.0, 114.0);
                              final int decodePx =
                                  (iconTileSize * dpr).round().clamp(168, 420);
                              final double frameLeft = w * 0.13;
                              final double frameTop =
                                  (topPad + 72.0).clamp(92.0, h * 0.22);

                              return Stack(
                                clipBehavior: Clip.hardEdge,
                                children: [
                                  // Static phone housing rasterized once.
                                  Positioned.fill(
                                    child: RepaintBoundary(
                                      child: CustomPaint(
                                        painter: _PhoneStagePainter(
                                          frameLeft: frameLeft,
                                          frameTop: frameTop,
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Horizontal snap-scrolling icon carousel
                                  Align(
                                    alignment: const Alignment(0, 0.28),
                                    child: SizedBox(
                                      height: iconTileSize + 56,
                                      child: PageView.builder(
                                        controller: _pageController,
                                        physics: const BouncingScrollPhysics(),
                                        itemCount: appIconOptions.length,
                                        onPageChanged: (index) {
                                          if (index != _focusedIndex) {
                                            HapticFeedback.selectionClick();
                                            setState(
                                              () => _focusedIndex = index,
                                            );
                                          }
                                        },
                                        itemBuilder: (context, index) {
                                          final AppIconOption opt =
                                              appIconOptions[index];
                                          final Widget iconImage = RepaintBoundary(
                                            child: _CarouselIconCard(
                                              option: opt,
                                              tileSize: iconTileSize,
                                              decodePx: decodePx,
                                            ),
                                          );
                                          return AnimatedBuilder(
                                            animation: _pageController,
                                            builder: (context, _) {
                                              final double page =
                                                  _currentPageFor(_focusedIndex);
                                              final double dist =
                                                  (page - index).abs();
                                              final double clamped =
                                                  dist.clamp(0.0, 1.0);
                                              final double scale =
                                                  1.0 - (0.16 * clamped);
                                              final double opacity =
                                                  (1.0 - 0.56 * clamped)
                                                      .clamp(0.18, 1.0);
                                              final double labelOpacity =
                                                  (1.0 - dist * 1.15)
                                                      .clamp(0.0, 1.0);

                                              ImageFilter? filter;
                                              if (dist >= 0.16 && dist <= 1.38) {
                                                if (dist < 0.42) {
                                                  filter = _blurLow;
                                                } else if (dist < 0.78) {
                                                  filter = _blurMid;
                                                } else {
                                                  filter = _blurHigh;
                                                }
                                              }

                                              Widget card = Column(
                                                mainAxisSize: MainAxisSize.min,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Container(
                                                    width: iconTileSize,
                                                    height: iconTileSize,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        iconTileSize * 0.235,
                                                      ),
                                                      border: Border.all(
                                                        color: Colors.white
                                                            .withValues(
                                                          alpha: 0.14 *
                                                              (1.0 - clamped),
                                                        ),
                                                        width: 0.8,
                                                      ),
                                                    ),
                                                    child: iconImage,
                                                  ),
                                                  const SizedBox(height: 11),
                                                  Opacity(
                                                    opacity: labelOpacity,
                                                    child: const Text(
                                                      'My Workouts',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        letterSpacing: -0.1,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              );

                                              if (filter != null) {
                                                card = ImageFiltered(
                                                  imageFilter: filter,
                                                  child: card,
                                                );
                                              }

                                              return Center(
                                                child: GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: () {
                                                    if (index != _focusedIndex) {
                                                      _animateToPage(index);
                                                    }
                                                  },
                                                  child: Opacity(
                                                    opacity: opacity,
                                                    child: Transform.scale(
                                                      scale: scale,
                                                      child: card,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          );
                                        },
                                      ),
                                    ),
                                  ),

                                  // Static edge vignette blending icons into stage.
                                  const Positioned.fill(
                                    child: IgnorePointer(
                                      child: RepaintBoundary(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.centerLeft,
                                              end: Alignment.centerRight,
                                              stops: [
                                                0.0,
                                                0.18,
                                                0.30,
                                                0.76,
                                                1.0,
                                              ],
                                              colors: [
                                                Colors.black,
                                                Color(0xD9000000),
                                                Colors.transparent,
                                                Colors.transparent,
                                                Color(0xA6000000),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),

                    // Stretched-pill pagination dots
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(appIconOptions.length, (i) {
                        final bool active = i == _focusedIndex;
                        return GestureDetector(
                          onTap: () => _animateToPage(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: active ? 18 : 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: active
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        );
                      }),
                    ),

                    const SizedBox(height: 18),

                    // Animated icon name & subtitle
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.16),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Column(
                          key: ValueKey(focused.id),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              focused.name,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              focused.subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.56),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Full-width bottom CTA pill
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        22,
                        0,
                        22,
                        bottomPad + 22,
                      ),
                      child: BouncingWidget(
                        key: const Key('app_icon_apply_btn'),
                        pressedScale: isCurrent ? 1.0 : 0.96,
                        onTap: isCurrent ? null : () => _applyIcon(focused),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          height: 54,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(27),
                            border: isCurrent
                                ? Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    width: 0.9,
                                  )
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: isCurrent
                                ? Row(
                                    key: const ValueKey('active_icon_label'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Your Icon',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.88),
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    'Use ${focused.name}',
                                    key: ValueKey('use_${focused.id}'),
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Top-left circular back button
                Positioned(
                  top: topPad + 12,
                  left: 16,
                  child: BouncingWidget(
                    key: const Key('app_icon_back_btn'),
                    pressedScale: 0.90,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                          width: 0.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Decodes the preview asset strictly at display pixel size to avoid retaining
/// full-resolution 1446px icon bitmaps in GPU memory.
class _CarouselIconCard extends StatelessWidget {
  final AppIconOption option;
  final double tileSize;
  final int decodePx;

  const _CarouselIconCard({
    required this.option,
    required this.tileSize,
    required this.decodePx,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(tileSize * 0.235),
      child: Image.asset(
        option.assetPath,
        width: tileSize,
        height: tileSize,
        fit: BoxFit.cover,
        cacheWidth: decodePx,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      ),
    );
  }
}

/// Renders the dark titanium phone bezel edge framing the icon carousel with
/// generously rounded corners and clean clipping above the pagination dots.
class _PhoneStagePainter extends CustomPainter {
  final double frameLeft;
  final double frameTop;

  const _PhoneStagePainter({
    required this.frameLeft,
    required this.frameTop,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final Rect outerRect = Rect.fromLTWH(
      frameLeft,
      frameTop,
      w * 1.15,
      h * 1.18,
    );
    final RRect outerRRect = RRect.fromRectAndRadius(
      outerRect,
      const Radius.circular(84),
    );
    final RRect innerScreen = RRect.fromRectAndRadius(
      outerRect.deflate(10),
      const Radius.circular(74),
    );

    // Subtle dark metallic housing fading smoothly down/right into black.
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.36, 0.72, 1.0],
          colors: [
            Color(0xFF28282D),
            Color(0xFF141417),
            Color(0xFF060607),
            Colors.black,
          ],
        ).createShader(outerRect),
    );

    // Hairline metallic titanium outer rim
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.42, 0.78, 1.0],
          colors: [
            Colors.white.withValues(alpha: 0.34),
            Colors.white.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.03),
            Colors.transparent,
          ],
        ).createShader(outerRect),
    );

    // Inner OLED screen surface
    canvas.drawRRect(
      innerScreen,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.22, -0.32),
          radius: 0.95,
          colors: [
            Color(0xFF141418),
            Color(0xFF070709),
            Colors.black,
          ],
        ).createShader(innerScreen.outerRect),
    );

    // Side hardware button notches below the larger corner arc
    final RRect sideBtn = RRect.fromRectAndRadius(
      Rect.fromLTWH(frameLeft - 3.5, frameTop + 178, 3.5, 42),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      sideBtn,
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    final RRect sideBtn2 = RRect.fromRectAndRadius(
      Rect.fromLTWH(frameLeft - 3.5, frameTop + 236, 3.5, 62),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      sideBtn2,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );

    // Subtle Dynamic-Island style pill shadow inside top screen bezel
    final RRect island = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.52, frameTop + 34),
        width: 112,
        height: 28,
      ),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      island,
      Paint()..color = Colors.black.withValues(alpha: 0.85),
    );

    // Bottom soft fade into pure black below the phone preview stage
    final Rect fadeRect = Rect.fromLTWH(0, h * 0.68, w, h * 0.32);
    canvas.drawRect(
      fadeRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(fadeRect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PhoneStagePainter oldDelegate) =>
      oldDelegate.frameLeft != frameLeft || oldDelegate.frameTop != frameTop;
}
