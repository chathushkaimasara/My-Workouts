import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workout_state.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/liquid_pill_indicator.dart';
import '../widgets/running_shoe_icon.dart';
import 'home_page.dart';
import 'running_page.dart';
import 'nutrition_page.dart';
import 'measurements_page.dart';
import 'progress_page.dart';

class MainShellPage extends StatefulWidget {
  final WorkoutState appState;

  const MainShellPage({super.key, required this.appState});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _currentIndex = 0;
  String _currentTabId = 'home';
  int? _programmaticTarget;
  int _navAnimToken = 0;

  late final PageController _pageController;
  final ValueNotifier<bool> _lockOuterSwipeNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _runningPageActiveNotifier = ValueNotifier<bool>(false);
  late final Widget _homeTab;
  late final Widget _runningTab;
  late final Widget _nutritionTab;
  late final Widget _measurementsTab;
  late final Widget _progressTab;
  late String _lastTabsSig;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);

    _homeTab = _KeepAliveTabPage(
      key: const ValueKey('tab_slot_0'),
      child: HomePage(appState: widget.appState),
    );
    _runningTab = _KeepAliveTabPage(
      key: const ValueKey('tab_slot_1'),
      child: RunningPage(
        appState: widget.appState,
        isActiveListenable: _runningPageActiveNotifier,
        onMapTouchActiveChanged: (active) {
          if (!mounted) return;
          if (_lockOuterSwipeNotifier.value != active) {
            _lockOuterSwipeNotifier.value = active;
          }
        },
      ),
    );
    _nutritionTab = _KeepAliveTabPage(
      key: const ValueKey('tab_slot_nutrition'),
      child: NutritionPage(appState: widget.appState, showBackButton: false),
    );
    _measurementsTab = _KeepAliveTabPage(
      key: const ValueKey('tab_slot_2'),
      child: MeasurementsPage(appState: widget.appState, showBackButton: false),
    );
    _progressTab = _KeepAliveTabPage(
      key: const ValueKey('tab_slot_3'),
      child: ProgressPage(appState: widget.appState, showBackButton: false),
    );
    _lastTabsSig = _computeTabsSig();
    widget.appState.addListener(_onAppStateChanged);
  }

  String _computeTabsSig() =>
      '${widget.appState.navTabOrder.join(",")}|${widget.appState.showRunningTab}|${widget.appState.showNutritionTab}|${widget.appState.showMeasurementsTab}|${widget.appState.showProgressTab}';

  List<({String id, Widget page})> _visibleTabs() {
    final List<({String id, Widget page})> ordered = [];
    final List<String> order =
        WorkoutState.normalizeNavTabOrder(widget.appState.navTabOrder);
    for (final id in order) {
      switch (id) {
        case 'home':
          ordered.add((id: 'home', page: _homeTab));
          break;
        case 'running':
          if (widget.appState.showRunningTab) {
            ordered.add((id: 'running', page: _runningTab));
          }
          break;
        case 'nutrition':
          if (widget.appState.showNutritionTab) {
            ordered.add((id: 'nutrition', page: _nutritionTab));
          }
          break;
        case 'measurements':
          if (widget.appState.showMeasurementsTab) {
            ordered.add((id: 'measurements', page: _measurementsTab));
          }
          break;
        case 'progress':
          if (widget.appState.showProgressTab) {
            ordered.add((id: 'progress', page: _progressTab));
          }
          break;
      }
    }
    return ordered;
  }

  void _onAppStateChanged() {
    final String sig = _computeTabsSig();
    if (sig == _lastTabsSig) return;
    _lastTabsSig = sig;
    if (!mounted) return;

    final tabs = _visibleTabs();
    int nextIndex = tabs.indexWhere((t) => t.id == _currentTabId);
    if (nextIndex < 0) {
      nextIndex = 0;
      _currentTabId = 'home';
    }
    _programmaticTarget = null;
    setState(() {
      _currentIndex = nextIndex;
    });
    _runningPageActiveNotifier.value = (tabs[nextIndex].id == 'running');
    if (_lockOuterSwipeNotifier.value && tabs[nextIndex].id != 'running') {
      _lockOuterSwipeNotifier.value = false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      _pageController.jumpToPage(nextIndex);
    });
  }

  @override
  void dispose() {
    widget.appState.removeListener(_onAppStateChanged);
    _pageController.dispose();
    _lockOuterSwipeNotifier.dispose();
    _runningPageActiveNotifier.dispose();
    super.dispose();
  }

  void _selectTab(int index, List<({String id, Widget page})> tabs) {
    if (index < 0 || index >= tabs.length) return;
    final bool isAnimating = _programmaticTarget != null;
    if (_currentIndex == index && !isAnimating) return;

    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();

    final int currentPage = _pageController.hasClients
        ? (_pageController.page?.round() ?? _currentIndex)
        : _currentIndex;
    final int distance = (index - currentPage).abs();
    final int token = ++_navAnimToken;

    _runningPageActiveNotifier.value = false;
    setState(() {
      _currentIndex = index;
      _currentTabId = tabs[index].id;
      if (_pageController.hasClients) {
        _programmaticTarget = index;
      } else {
        _programmaticTarget = null;
      }
    });

    if (!_pageController.hasClients) return;
    final int durationMs = (250 + distance * 45).clamp(280, 360);
    _pageController
        .animateToPage(
          index,
          duration: Duration(milliseconds: durationMs),
          curve: const Cubic(0.28, 0.80, 0.28, 1.0),
        )
        .whenComplete(() {
      if (!mounted || token != _navAnimToken) return;
      _programmaticTarget = null;
      final currentTabs = _visibleTabs();
      final bool isRunningActive = _currentIndex < currentTabs.length &&
          currentTabs[_currentIndex].id == 'running';
      _runningPageActiveNotifier.value = isRunningActive;
    });
  }

  void _onPageChanged(int page) {
    if (_programmaticTarget != null) {
      // Ignore intermediate pages crossed during a multi-tab programmatic slide.
      return;
    }
    final tabs = _visibleTabs();
    if (page < 0 || page >= tabs.length) return;
    if (_currentIndex != page) {
      HapticFeedback.selectionClick();
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _currentIndex = page;
        _currentTabId = tabs[page].id;
      });
    }
    _runningPageActiveNotifier.value = (tabs[page].id == 'running');
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final tabs = _visibleTabs();
    final int safeIndex = _currentIndex.clamp(0, tabs.length - 1);

    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: _lockOuterSwipeNotifier,
            builder: (context, lockSwipe, _) {
              return PageView(
                key: const Key('main_shell_page_view'),
                controller: _pageController,
                allowImplicitScrolling: false,
                physics: (lockSwipe || tabs.length <= 1)
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(parent: PageScrollPhysics()),
                onPageChanged: _onPageChanged,
                children: tabs.map((t) => t.page).toList(),
              );
            },
          ),
          if (tabs.length > 1)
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

                  final navTabs = _visibleTabs();
                  final int activeIdx = safeIndex.clamp(0, navTabs.length - 1);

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
                          itemCount: navTabs.length,
                          selectedIndex: activeIdx,
                          borderRadius: BorderRadius.circular(28),
                          color: activePillBg,
                          border: Border.all(
                            color: activePillBorder,
                            width: 0.7,
                          ),
                        ),
                        Row(
                          children: [
                            for (int i = 0; i < navTabs.length; i++)
                              _NavBarIconItem(
                                isSelected: activeIdx == i,
                                onTap: () => _selectTab(i, navTabs),
                                builder: (color, size) {
                                  switch (navTabs[i].id) {
                                    case 'running':
                                      return RunningShoeIcon(color: color, size: size);
                                    case 'nutrition':
                                      return Icon(
                                        Icons.restaurant_rounded,
                                        color: color,
                                        size: size - 2,
                                      );
                                    case 'measurements':
                                      return _MuscularManIcon(color: color, size: size);
                                    case 'progress':
                                      return _StockUpIcon(color: color, size: size);
                                    case 'home':
                                    default:
                                      return Icon(
                                        Icons.fitness_center_rounded,
                                        color: color,
                                        size: size,
                                      );
                                  }
                                },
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
    final double targetScale = _isPressed ? 0.78 : (widget.isSelected ? 1.16 : 1.0);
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
            child: AnimatedScale(
              scale: targetScale,
              duration: Duration(milliseconds: _isPressed ? 80 : 300),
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

class _KeepAliveTabPage extends StatefulWidget {
  final Widget child;

  const _KeepAliveTabPage({super.key, required this.child});

  @override
  State<_KeepAliveTabPage> createState() => _KeepAliveTabPageState();
}

class _KeepAliveTabPageState extends State<_KeepAliveTabPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(child: widget.child);
  }
}
