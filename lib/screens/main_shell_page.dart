import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workout_state.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/liquid_pill_indicator.dart';
import '../widgets/running_shoe_icon.dart';
import 'home_page.dart';
import 'running_page.dart';
import 'measurements_page.dart';
import 'progress_page.dart';

class MainShellPage extends StatefulWidget {
  final WorkoutState appState;

  const MainShellPage({super.key, required this.appState});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  int? _fromIndex;
  int? _toIndex;
  int _slideDirection = 1;
  bool _isDragging = false;
  double _dragAccumulatedDx = 0.0;

  late final AnimationController _slideController;
  final ValueNotifier<bool> _lockOuterSwipeNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _runningPageActiveNotifier = ValueNotifier<bool>(false);

  // Pre-warm secondary tabs in staggered idle intervals so even the very first
  // tap slides smoothly without frame drops or teleporting.
  final List<bool> _mountedTabs = [true, false, false, false];
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideController.addStatusListener(_handleSlideStatus);

    _pages = [
      HomePage(appState: widget.appState),
      RunningPage(
        appState: widget.appState,
        isActiveListenable: _runningPageActiveNotifier,
        onMapTouchActiveChanged: (active) {
          if (_lockOuterSwipeNotifier.value != active) {
            _lockOuterSwipeNotifier.value = active;
          }
        },
      ),
      MeasurementsPage(appState: widget.appState, showBackButton: false),
      ProgressPage(appState: widget.appState, showBackButton: false),
    ];

    Future.delayed(const Duration(milliseconds: 160), () => _warmTab(1));
    Future.delayed(const Duration(milliseconds: 320), () => _warmTab(2));
    Future.delayed(const Duration(milliseconds: 480), () => _warmTab(3));
  }

  void _warmTab(int index) {
    if (!mounted || _mountedTabs[index]) return;
    setState(() => _mountedTabs[index] = true);
  }

  @override
  void dispose() {
    _slideController.removeStatusListener(_handleSlideStatus);
    _slideController.dispose();
    _lockOuterSwipeNotifier.dispose();
    _runningPageActiveNotifier.dispose();
    super.dispose();
  }

  void _handleSlideStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed || status == AnimationStatus.dismissed) {
      if (!mounted) return;
      setState(() {
        _fromIndex = null;
        _toIndex = null;
        _isDragging = false;
      });
      _runningPageActiveNotifier.value = (_currentIndex == 1);
    }
  }

  void _selectTab(int index) {
    if (_currentIndex == index && _fromIndex == null) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();

    final int prev = _currentIndex;
    final bool needsMountWait = !_mountedTabs[index];

    _runningPageActiveNotifier.value = false;
    setState(() {
      _mountedTabs[index] = true;
      _fromIndex = prev;
      _toIndex = index;
      _slideDirection = index >= prev ? 1 : -1;
      _currentIndex = index;
      _isDragging = false;
    });

    if (needsMountWait) {
      // Let the newly mounted page build & paint its RepaintBoundary before sliding
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _toIndex == index) {
          _slideController.forward(from: 0.0);
        }
      });
    } else {
      _slideController.forward(from: 0.0);
    }
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    if (_lockOuterSwipeNotifier.value || _slideController.isAnimating) return;
    _dragAccumulatedDx = 0.0;
    _isDragging = false;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_lockOuterSwipeNotifier.value || _slideController.isAnimating) return;
    _dragAccumulatedDx += details.delta.dx;

    if (!_isDragging) {
      if (_dragAccumulatedDx.abs() < 8.0) return;
      final int dir = _dragAccumulatedDx < 0 ? 1 : -1;
      final int target = _currentIndex + dir;
      if (target < 0 || target >= _pages.length) return;

      _runningPageActiveNotifier.value = false;
      setState(() {
        _mountedTabs[target] = true;
        _fromIndex = _currentIndex;
        _toIndex = target;
        _slideDirection = dir;
        _isDragging = true;
      });
    }

    if (_isDragging && _toIndex != null) {
      final double width = MediaQuery.of(context).size.width.clamp(1.0, 2000.0);
      final double signedProgress = (-_slideDirection * _dragAccumulatedDx) / width;
      _slideController.value = signedProgress.clamp(0.0, 1.0);
    }
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (!_isDragging || _toIndex == null) return;
    final double vx = details.primaryVelocity ?? 0.0;
    final bool flingForward = (_slideDirection == 1 && vx < -320) ||
        (_slideDirection == -1 && vx > 320);

    if (_slideController.value > 0.28 || flingForward) {
      HapticFeedback.selectionClick();
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _currentIndex = _toIndex!;
        _isDragging = false;
      });
      _slideController.forward();
    } else {
      _isDragging = false;
      _slideController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: _onHorizontalDragStart,
            onHorizontalDragUpdate: _onHorizontalDragUpdate,
            onHorizontalDragEnd: _onHorizontalDragEnd,
            child: AnimatedBuilder(
              animation: _slideController,
              builder: (context, _) {
                final bool isSliding = _fromIndex != null && _toIndex != null;
                final double t = _isDragging
                    ? _slideController.value
                    : Curves.easeOutCubic.transform(_slideController.value);

                return Stack(
                  fit: StackFit.expand,
                  children: List.generate(_pages.length, (i) {
                    if (!_mountedTabs[i]) {
                      return const SizedBox.shrink();
                    }

                    if (!isSliding) {
                      final bool isActive = i == _currentIndex;
                      return Offstage(
                        key: ValueKey('tab_slot_$i'),
                        offstage: !isActive,
                        child: TickerMode(
                          enabled: isActive,
                          child: RepaintBoundary(child: _pages[i]),
                        ),
                      );
                    }

                    if (i == _fromIndex) {
                      final double opacity = _isDragging
                          ? 1.0
                          : (1.0 - t * 0.45).clamp(0.0, 1.0);
                      final double scale = _isDragging ? 1.0 : (1.0 - 0.025 * t);
                      final Widget layer = FractionalTranslation(
                        translation: Offset(-_slideDirection * t, 0.0),
                        child: scale == 1.0
                            ? RepaintBoundary(child: _pages[i])
                            : Transform.scale(
                                scale: scale,
                                child: RepaintBoundary(child: _pages[i]),
                              ),
                      );
                      return IgnorePointer(
                        key: ValueKey('tab_slot_$i'),
                        child: TickerMode(
                          enabled: false,
                          child: opacity < 0.99
                              ? Opacity(opacity: opacity, child: layer)
                              : layer,
                        ),
                      );
                    }

                    if (i == _toIndex) {
                      final double opacity = _isDragging
                          ? 1.0
                          : (0.28 + 0.72 * t).clamp(0.0, 1.0);
                      final double scale = _isDragging ? 1.0 : (0.975 + 0.025 * t);
                      final Widget layer = FractionalTranslation(
                        translation: Offset(_slideDirection * (1.0 - t), 0.0),
                        child: scale == 1.0
                            ? RepaintBoundary(child: _pages[i])
                            : Transform.scale(
                                scale: scale,
                                child: RepaintBoundary(child: _pages[i]),
                              ),
                      );
                      return IgnorePointer(
                        key: ValueKey('tab_slot_$i'),
                        child: TickerMode(
                          enabled: false,
                          child: opacity < 0.99
                              ? Opacity(opacity: opacity, child: layer)
                              : layer,
                        ),
                      );
                    }

                    return Offstage(
                      key: ValueKey('tab_slot_$i'),
                      offstage: true,
                      child: TickerMode(
                        enabled: false,
                        child: RepaintBoundary(child: _pages[i]),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            bottom: bottomInset + 12,
            child: ListenableBuilder(
              listenable: widget.appState,
              builder: (context, _) {
                final bool isDark = widget.appState.isDarkMode;
                final bool useMaterialYou = widget.appState.useMaterialYou;
                final ColorScheme scheme = Theme.of(context).colorScheme;
                final bool isPremiumBlack =
                    !useMaterialYou && widget.appState.themePresetId == 'default_black';

                final Color accentColor = isPremiumBlack
                    ? (isDark ? Colors.white : Colors.black)
                    : scheme.primary;
                final Color inactiveColor = isPremiumBlack
                    ? (isDark ? Colors.white.withValues(alpha: 0.72) : Colors.black.withValues(alpha: 0.62))
                    : scheme.onSurface.withValues(alpha: 0.68);

                final Color barBg = isDark
                    ? const Color(0xEC1C1C1E)
                    : const Color(0xF5FFFFFF);
                final Color barBorder = isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.08);
                final Color activePillBg = isPremiumBlack
                    ? (isDark ? Colors.white.withValues(alpha: 0.16) : Colors.black.withValues(alpha: 0.08))
                    : accentColor.withValues(alpha: isDark ? 0.22 : 0.14);
                final Color activePillBorder = isPremiumBlack
                    ? (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.05))
                    : accentColor.withValues(alpha: 0.30);

                return AppFrostedSurface(
                  enabled: widget.appState.frostedBlurEnabled,
                  intensity: widget.appState.blurIntensity,
                  baseColor: barBg,
                  isDark: isDark,
                  frostedColor: useMaterialYou
                      ? scheme.surfaceContainerHigh.withValues(
                          alpha: (isDark
                                  ? (0.64 - widget.appState.blurIntensity * 0.14)
                                  : (0.74 - widget.appState.blurIntensity * 0.14))
                              .clamp(0.45, 0.85),
                        )
                      : null,
                  height: 60,
                  padding: const EdgeInsets.all(5),
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(color: barBorder, width: 0.8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  child: Stack(
                      children: [
                        LiquidPillIndicator(
                          itemCount: 4,
                          selectedIndex: _currentIndex,
                          borderRadius: BorderRadius.circular(28),
                          color: activePillBg,
                          border: Border.all(
                            color: activePillBorder,
                            width: 0.7,
                          ),
                        ),
                        Row(
                          children: [
                            _NavBarIconItem(
                              isSelected: _currentIndex == 0,
                              onTap: () => _selectTab(0),
                              builder: (color, size) => Icon(
                                Icons.fitness_center_rounded,
                                color: color,
                                size: size,
                              ),
                              accentColor: accentColor,
                              inactiveColor: inactiveColor,
                            ),
                            _NavBarIconItem(
                              isSelected: _currentIndex == 1,
                              onTap: () => _selectTab(1),
                              builder: (color, size) => RunningShoeIcon(
                                color: color,
                                size: size,
                              ),
                              accentColor: accentColor,
                              inactiveColor: inactiveColor,
                            ),
                            _NavBarIconItem(
                              isSelected: _currentIndex == 2,
                              onTap: () => _selectTab(2),
                              builder: (color, size) => _MuscularManIcon(
                                color: color,
                                size: size,
                              ),
                              accentColor: accentColor,
                              inactiveColor: inactiveColor,
                            ),
                            _NavBarIconItem(
                              isSelected: _currentIndex == 3,
                              onTap: () => _selectTab(3),
                              builder: (color, size) => _StockUpIcon(
                                color: color,
                                size: size,
                              ),
                              accentColor: accentColor,
                              inactiveColor: inactiveColor,
                            ),
                          ],
                        ),
                      ],
                    ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NavBarIconItem extends StatefulWidget {
  final bool isSelected;
  final VoidCallback onTap;
  final Widget Function(Color color, double size) builder;
  final Color accentColor;
  final Color inactiveColor;

  const _NavBarIconItem({
    required this.isSelected,
    required this.onTap,
    required this.builder,
    required this.accentColor,
    required this.inactiveColor,
  });

  @override
  State<_NavBarIconItem> createState() => _NavBarIconItemState();
}

class _NavBarIconItemState extends State<_NavBarIconItem> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final double targetScale = _isPressed ? 0.84 : (widget.isSelected ? 1.15 : 1.0);
    final double targetLiftY = _isPressed ? 0.5 : (widget.isSelected ? -1.4 : 0.0);
    final Color iconColor =
        widget.isSelected ? widget.accentColor : widget.inactiveColor;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: SizedBox(
          height: double.infinity,
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: targetLiftY),
              duration: Duration(milliseconds: _isPressed ? 80 : 300),
              curve: Curves.easeOutCubic,
              builder: (context, dy, child) {
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: child,
                );
              },
              child: AnimatedScale(
                scale: targetScale,
                duration: Duration(milliseconds: _isPressed ? 80 : 340),
                curve: _isPressed ? Curves.easeOut : Curves.easeOutBack,
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: iconColor),
                  duration: const Duration(milliseconds: 220),
                  builder: (context, animatedColor, _) {
                    return widget.builder(animatedColor ?? iconColor, 25);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Muscular man double-bicep flex silhouette icon.
class _MuscularManIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _MuscularManIcon({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MuscularManPainter(color),
    );
  }
}

class _MuscularManPainter extends CustomPainter {
  final Color color;
  _MuscularManPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawCircle(Offset(w * 0.50, h * 0.21), w * 0.11, paint);

    final Path flexPose = Path()
      ..moveTo(w * 0.42, h * 0.35)
      ..quadraticBezierTo(w * 0.34, h * 0.35, w * 0.28, h * 0.39)
      ..quadraticBezierTo(w * 0.23, h * 0.32, w * 0.18, h * 0.36)
      ..lineTo(w * 0.19, h * 0.25)
      ..arcToPoint(
        Offset(w * 0.10, h * 0.25),
        radius: Radius.circular(w * 0.045),
        clockwise: false,
      )
      ..lineTo(w * 0.09, h * 0.42)
      ..quadraticBezierTo(w * 0.09, h * 0.49, w * 0.18, h * 0.49)
      ..quadraticBezierTo(w * 0.26, h * 0.49, w * 0.31, h * 0.47)
      ..quadraticBezierTo(w * 0.33, h * 0.62, w * 0.36, h * 0.87)
      ..quadraticBezierTo(w * 0.36, h * 0.90, w * 0.40, h * 0.90)
      ..lineTo(w * 0.60, h * 0.90)
      ..quadraticBezierTo(w * 0.64, h * 0.90, w * 0.64, h * 0.87)
      ..quadraticBezierTo(w * 0.67, h * 0.62, w * 0.69, h * 0.47)
      ..quadraticBezierTo(w * 0.74, h * 0.49, w * 0.82, h * 0.49)
      ..quadraticBezierTo(w * 0.91, h * 0.49, w * 0.91, h * 0.42)
      ..lineTo(w * 0.90, h * 0.25)
      ..arcToPoint(
        Offset(w * 0.81, h * 0.25),
        radius: Radius.circular(w * 0.045),
        clockwise: false,
      )
      ..lineTo(w * 0.82, h * 0.36)
      ..quadraticBezierTo(w * 0.77, h * 0.32, w * 0.72, h * 0.39)
      ..quadraticBezierTo(w * 0.66, h * 0.35, w * 0.58, h * 0.35)
      ..close();

    canvas.drawPath(flexPose, paint);
  }

  @override
  bool shouldRepaint(covariant _MuscularManPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Stock chart going up with an arrow icon.
class _StockUpIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _StockUpIcon({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StockUpPainter(color),
    );
  }
}

class _StockUpPainter extends CustomPainter {
  final Color color;
  _StockUpPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Paint linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final Path stockLine = Path()
      ..moveTo(w * 0.10, h * 0.74)
      ..lineTo(w * 0.36, h * 0.48)
      ..lineTo(w * 0.54, h * 0.62)
      ..lineTo(w * 0.84, h * 0.28);

    canvas.drawPath(stockLine, linePaint);

    final Path arrowHead = Path()
      ..moveTo(w * 0.64, h * 0.26)
      ..lineTo(w * 0.88, h * 0.24)
      ..lineTo(w * 0.86, h * 0.48);

    canvas.drawPath(arrowHead, linePaint);
  }

  @override
  bool shouldRepaint(covariant _StockUpPainter oldDelegate) =>
      oldDelegate.color != color;
}
