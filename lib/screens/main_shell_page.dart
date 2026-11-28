import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workout_state.dart';
import '../widgets/liquid_pill_indicator.dart';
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

class _MainShellPageState extends State<MainShellPage> {
  int _currentIndex = 0;
  int? _programmaticTargetPage;
  late final PageController _pageController;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _pages = [
      _KeepAlivePage(child: HomePage(appState: widget.appState)),
      _KeepAlivePage(child: RunningPage(appState: widget.appState)),
      _KeepAlivePage(child: MeasurementsPage(appState: widget.appState, showBackButton: false)),
      _KeepAlivePage(child: ProgressPage(appState: widget.appState, showBackButton: false)),
    ];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _currentIndex = index;
      _programmaticTargetPage = index;
    });
    _pageController
        .animateToPage(
          index,
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutQuart,
        )
        .whenComplete(() {
          if (mounted && _programmaticTargetPage == index) {
            _programmaticTargetPage = null;
          }
        });
  }

  void _onPageChanged(int index) {
    if (_programmaticTargetPage != null) {
      if (index == _programmaticTargetPage) {
        _programmaticTargetPage = null;
      }
      return;
    }
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final Widget pageView = PageView(
      controller: _pageController,
      allowImplicitScrolling: true,
      physics: const BouncingScrollPhysics(),
      onPageChanged: _onPageChanged,
      children: _pages,
    );

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          pageView,
          ListenableBuilder(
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
                  ? const Color(0xFF1C1C1E).withValues(alpha: 0.78)
                  : Colors.white.withValues(alpha: 0.85);
              final Color barBorder = isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: 0.08);
              final Color activePillBg = isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.black.withValues(alpha: 0.08);
              final Color activePillBorder = isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.05);

              final double bottomInset = MediaQuery.of(context).padding.bottom;

              return Positioned(
                left: 22,
                right: 22,
                bottom: bottomInset + 12,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Container(
                      height: 60,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: barBg,
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(color: barBorder, width: 0.8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          // Liquid hit-a-wall sliding active pill indicator
                          LiquidPillIndicator(
                            itemCount: 4,
                            selectedIndex: _currentIndex,
                            borderRadius: BorderRadius.circular(28),
                            color: activePillBg,
                            border: Border.all(
                              color: activePillBorder,
                              width: 0.6,
                            ),
                          ),
                          // Icon-only navigation items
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
                                builder: (color, size) => _RunningShoeIcon(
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
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  final Widget child;
  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(child: widget.child);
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
    final double targetScale = _isPressed ? 0.85 : (widget.isSelected ? 1.14 : 1.0);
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
              duration: Duration(milliseconds: _isPressed ? 90 : 340),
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

/// Crisp side-profile athletic running shoe icon.
class _RunningShoeIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _RunningShoeIcon({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _RunningShoePainter(color),
    );
  }
}

class _RunningShoePainter extends CustomPainter {
  final Color color;
  _RunningShoePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Paint fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Upper body of running shoe
    final Path upper = Path()
      ..moveTo(w * 0.10, h * 0.63)
      ..lineTo(w * 0.14, h * 0.34)
      ..quadraticBezierTo(w * 0.18, h * 0.30, w * 0.24, h * 0.36)
      ..quadraticBezierTo(w * 0.33, h * 0.44, w * 0.41, h * 0.34)
      ..lineTo(w * 0.45, h * 0.29)
      ..quadraticBezierTo(w * 0.48, h * 0.27, w * 0.51, h * 0.31)
      ..lineTo(w * 0.67, h * 0.47)
      ..quadraticBezierTo(w * 0.87, h * 0.50, w * 0.92, h * 0.59)
      ..quadraticBezierTo(w * 0.94, h * 0.64, w * 0.88, h * 0.65)
      ..lineTo(w * 0.10, h * 0.65)
      ..close();

    canvas.drawPath(upper, fillPaint);

    // Cushioned running midsole / outsole with slight separation gap
    final Path sole = Path()
      ..moveTo(w * 0.08, h * 0.70)
      ..lineTo(w * 0.89, h * 0.70)
      ..quadraticBezierTo(w * 0.94, h * 0.70, w * 0.93, h * 0.74)
      ..quadraticBezierTo(w * 0.90, h * 0.79, w * 0.77, h * 0.79)
      ..lineTo(w * 0.13, h * 0.79)
      ..quadraticBezierTo(w * 0.07, h * 0.79, w * 0.08, h * 0.70)
      ..close();

    canvas.drawPath(sole, fillPaint);

    // Subtle speed-lace accent lines on vamp (drawn as background-cutout via blend or thin bright lines)
    final Paint strokePaint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    canvas.drawLine(
      Offset(w * 0.05, h * 0.50),
      Offset(w * 0.10, h * 0.50),
      strokePaint,
    );
    canvas.drawLine(
      Offset(w * 0.02, h * 0.60),
      Offset(w * 0.07, h * 0.60),
      strokePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RunningShoePainter oldDelegate) =>
      oldDelegate.color != color;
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

    // Head
    canvas.drawCircle(Offset(w * 0.50, h * 0.21), w * 0.11, paint);

    // Muscular double-bicep torso & flexing arms
    final Path flexPose = Path()
      // Start at top of left shoulder/trap
      ..moveTo(w * 0.42, h * 0.35)
      ..quadraticBezierTo(w * 0.34, h * 0.35, w * 0.28, h * 0.39)
      // Left bicep upper peak
      ..quadraticBezierTo(w * 0.23, h * 0.32, w * 0.18, h * 0.36)
      // Left forearm up to fist
      ..lineTo(w * 0.19, h * 0.25)
      ..arcToPoint(
        Offset(w * 0.10, h * 0.25),
        radius: Radius.circular(w * 0.045),
        clockwise: false,
      )
      // Left outer forearm down to elbow
      ..lineTo(w * 0.09, h * 0.42)
      ..quadraticBezierTo(w * 0.09, h * 0.49, w * 0.18, h * 0.49)
      // Underarm to left lat / V-taper
      ..quadraticBezierTo(w * 0.26, h * 0.49, w * 0.31, h * 0.47)
      ..quadraticBezierTo(w * 0.33, h * 0.62, w * 0.36, h * 0.87)
      ..quadraticBezierTo(w * 0.36, h * 0.90, w * 0.40, h * 0.90)
      ..lineTo(w * 0.60, h * 0.90)
      ..quadraticBezierTo(w * 0.64, h * 0.90, w * 0.64, h * 0.87)
      // Right V-taper up to underarm
      ..quadraticBezierTo(w * 0.67, h * 0.62, w * 0.69, h * 0.47)
      ..quadraticBezierTo(w * 0.74, h * 0.49, w * 0.82, h * 0.49)
      // Right elbow up outer forearm
      ..quadraticBezierTo(w * 0.91, h * 0.49, w * 0.91, h * 0.42)
      ..lineTo(w * 0.90, h * 0.25)
      ..arcToPoint(
        Offset(w * 0.81, h * 0.25),
        radius: Radius.circular(w * 0.045),
        clockwise: false,
      )
      // Right inner forearm to bicep peak
      ..lineTo(w * 0.82, h * 0.36)
      ..quadraticBezierTo(w * 0.77, h * 0.32, w * 0.72, h * 0.39)
      // Right shoulder/trap to neck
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

    // Zig-zag rising stock line
    final Path stockLine = Path()
      ..moveTo(w * 0.10, h * 0.74)
      ..lineTo(w * 0.36, h * 0.48)
      ..lineTo(w * 0.54, h * 0.62)
      ..lineTo(w * 0.84, h * 0.28);

    canvas.drawPath(stockLine, linePaint);

    // Crisp upward-right arrowhead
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
