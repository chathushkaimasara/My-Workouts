import 'dart:async';
import 'dart:ui';
import 'dart:io';
import 'dart:math' as math; 
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'; 
import 'package:fl_chart/fl_chart.dart'; 
import 'package:confetti/confetti.dart'; 
import 'package:path_provider/path_provider.dart'; 
import 'package:share_plus/share_plus.dart'; 
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../data/map_tile_config.dart';
import '../state/workout_state.dart';
import '../models/workout_models.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/liquid_pill_indicator.dart';
import '../widgets/live_pulse_dot.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/route_preview_canvas.dart';
import '../widgets/running_shoe_icon.dart';
import '../widgets/health_heart_icon.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/gym_days_card.dart';
import 'google_health_page.dart';

class ProgressPage extends StatefulWidget {
  final WorkoutState appState;
  final bool showBackButton;

  const ProgressPage({
    super.key,
    required this.appState,
    this.showBackButton = true,
  });

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {

  int _selectedTab = 0; // 0 = Exercises, 1 = Sessions
  late final PageController _tabPageController;
  final ValueNotifier<String?> _selectedFilterNotifier = ValueNotifier(null); 
  final ValueNotifier<bool> _pageReadyNotifier = ValueNotifier(false); 
  
  late ConfettiController _confettiController; 

  OverlayEntry? _addWeightOverlayEntry; 
  TextEditingController? _weightController; 
  TextEditingController? _repsController; 
  Timer? _readyTimer;
  NetworkTileProvider? _dialogTileProvider;
  String? _dialogTileProviderKey;

  @override
  void initState() {
    super.initState();
    _tabPageController = PageController(initialPage: 0);
    _confettiController = ConfettiController(duration: const Duration(seconds: 2));
    _readyTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted) _pageReadyNotifier.value = true;
    });
  }

  @override
  void dispose() {
    _readyTimer?.cancel();
    _tabPageController.dispose();
    _confettiController.dispose();
    _selectedFilterNotifier.dispose();
    _pageReadyNotifier.dispose(); 
    _closeAddWeightDialog(); 
    super.dispose();
  }

  void _switchTab(int tab) {
    if (_selectedTab == tab) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedTab = tab);
    _tabPageController.animateToPage(
      tab,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  void _closeAddWeightDialog() {
    if (_addWeightOverlayEntry != null && _addWeightOverlayEntry!.mounted) {
      _addWeightOverlayEntry!.remove();
    }
    _addWeightOverlayEntry = null;
    _weightController?.dispose();
    _weightController = null;
    _repsController?.dispose();
    _repsController = null;
  }

  void _showAddWeightDialog(
    BuildContext context,
    String exerciseName, {
    BuildContext? anchorContext,
  }) {
    if (_addWeightOverlayEntry != null) return;
    
    _weightController = TextEditingController();
    _repsController = TextEditingController(text: "1"); 
    final Alignment originAlignment = computeSourceAlignment(anchorContext);

    _addWeightOverlayEntry = OverlayEntry(
      builder: (overlayCtx) {
        return Material(
          color: Colors.black.withValues(alpha: 0.72),
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: _closeAddWeightDialog,
                  behavior: HitTestBehavior.opaque,
                  child: Container(color: Colors.transparent),
                ),
              ),
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 240),
                  curve: const Cubic(0.20, 1.12, 0.36, 1.0),
                  builder: (context, value, child) {
                    if (value >= 0.995) return child!;
                    final Widget scaled = Transform.scale(
                      scale: 0.78 + (0.22 * value),
                      alignment: originAlignment,
                      child: child,
                    );
                    final double alpha = (value / 0.32).clamp(0.0, 1.0);
                    return alpha < 0.99
                        ? Opacity(opacity: alpha, child: scaled)
                        : scaled;
                  },
                  child: GestureDetector(
                    onTap: () {}, 
                    child: ListenableBuilder(
                      listenable: widget.appState,
                      builder: (context, child) {
                        final bool isDark = widget.appState.isDarkMode;
                        final bool useMaterialYou = widget.appState.useMaterialYou;
                        final ColorScheme scheme = Theme.of(this.context).colorScheme;
                        final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';

                        final Color dialogBg = isPremiumBlack ? (isDark ? const Color(0xFF121212) : Colors.white) : scheme.surfaceContainerHigh;
                        final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
                        final Color hintColor = isPremiumBlack ? Colors.grey : scheme.onSurfaceVariant;
                        final Color underlineColor = isPremiumBlack ? Colors.grey.shade600 : scheme.outline;
                        final Color prAccent = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
                        final Color onPrAccent = isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;

                        final bool isKg = widget.appState.isKg;
                        final String currentUnit = isKg ? "kg" : "lbs";

                        return AlertDialog(
                          backgroundColor: dialogBg,
                          surfaceTintColor: Colors.transparent, 
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          title: PopupStaggerItem(
                            index: 0,
                            child: Text('Record Set', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PopupStaggerItem(
                                index: 1,
                                child: Row(
                                  children: [
                                    // WEIGHT INPUT
                                    Expanded(
                                      flex: 2,
                                      child: TextField(
                                        controller: _weightController,
                                        style: TextStyle(color: textColor, fontSize: 20, fontWeight: FontWeight.bold),
                                        cursorColor: textColor,
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                                        autofocus: true,
                                        decoration: InputDecoration(
                                          labelText: 'Weight',
                                          labelStyle: TextStyle(color: hintColor, fontSize: 14, fontWeight: FontWeight.normal),
                                          suffixText: currentUnit,
                                          suffixStyle: TextStyle(color: hintColor),
                                          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: underlineColor)),
                                          focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: textColor, width: 2)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 20),
                                    // REPS INPUT
                                    Expanded(
                                      flex: 1,
                                      child: TextField(
                                        controller: _repsController,
                                        style: TextStyle(color: textColor, fontSize: 20, fontWeight: FontWeight.bold),
                                        cursorColor: textColor,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                        decoration: InputDecoration(
                                          labelText: 'Reps',
                                          labelStyle: TextStyle(color: hintColor, fontSize: 14, fontWeight: FontWeight.normal),
                                          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: underlineColor)),
                                          focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: textColor, width: 2)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 30),
                              PopupStaggerItem(
                                index: 2,
                                child: _buildUnitToggle(isDark, isKg, useMaterialYou, scheme),
                              ),
                            ],
                          ),
                          actions: [
                            BouncingWidget(
                              onTap: _closeAddWeightDialog,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                child: Text('Cancel', style: TextStyle(color: hintColor, fontWeight: FontWeight.w600)),
                              ),
                            ),
                            BouncingWidget(
                              onTap: () {
                                if (_weightController != null && _weightController!.text.trim().isNotEmpty) {
                                  double? weight = double.tryParse(_weightController!.text.trim());
                                  int reps = int.tryParse(_repsController?.text.trim() ?? "1") ?? 1;
                                  
                                  if (weight != null) {
                                    String activeUnit = widget.appState.isKg ? "kg" : "lbs";
                                    bool isPR = widget.appState.addWeightRecord(exerciseName, weight, activeUnit, reps);
                                    
                                    if (isPR) {
                                      HapticFeedback.heavyImpact();
                                      _confettiController.play();
                                      ScaffoldMessenger.of(this.context).showSnackBar(
                                        SnackBar(
                                          content: Text('🎉 New Personal Record on $exerciseName!', style: TextStyle(fontWeight: FontWeight.bold, color: onPrAccent)),
                                          backgroundColor: prAccent,
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                          duration: const Duration(seconds: 3),
                                        )
                                      );
                                    }
                                  }
                                }
                                _closeAddWeightDialog();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                child: Text('Save', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        );
                      }
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    Overlay.of(context).insert(_addWeightOverlayEntry!);
  }

  Widget _buildUnitToggle(bool isDark, bool isKg, bool useMaterialYou, ColorScheme scheme) {
    final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color bg = !isPremiumBlack ? scheme.surfaceContainerHighest : (isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade200);
    final Color thumbBg = !isPremiumBlack ? scheme.primary : (isDark ? const Color(0xFF48484A) : Colors.white);
    final Color activeText = !isPremiumBlack ? scheme.onPrimary : (isDark ? Colors.white : Colors.black);
    final Color inactiveText = !isPremiumBlack ? scheme.onSurfaceVariant : Colors.grey;

    return BouncingWidget(
      pressedScale: 0.94,
      onTap: () {
        HapticFeedback.lightImpact();
        widget.appState.toggleWeightUnit();
      },
      child: Container(
        width: 130,
        height: 40,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              left: isKg ? 65 : 2,
              top: 2,
              bottom: 2,
              child: Container(
                width: 63,
                decoration: BoxDecoration(
                  color: thumbBg,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4, offset: const Offset(0, 2))]
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: !isKg ? activeText : inactiveText),
                      child: const Text('lbs'),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isKg ? activeText : inactiveText),
                      child: const Text('kg'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, child) {
        
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        
        final String globalUnit = widget.appState.isKg ? "kg" : "lbs"; 

        final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
        final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
        final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF141414) : Colors.white) : scheme.surfaceContainer;
        final Color primaryColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
        final Color invertedColor = isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;
        final Color btnBg = isPremiumBlack ? (isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade200) : scheme.surfaceContainerHigh;

        final Color unselectedChipBg = isPremiumBlack ? (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.05)) : scheme.surfaceContainerHigh;
        final Color chipBorderColor = isPremiumBlack ? (isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.08)) : scheme.outlineVariant.withValues(alpha: 0.5);
        final Color subTextColor = isPremiumBlack ? (isDark ? Colors.grey : Colors.grey.shade600) : scheme.onSurfaceVariant;

        final double exercisesTopPadding = MediaQuery.of(context).padding.top + 225.0;
        final double sessionsTopPadding = MediaQuery.of(context).padding.top + 165.0;

        final bool showHealthFab = _selectedTab == 1 || _selectedTab == 2;
        final bool hcConnected = widget.appState.healthConnectEnabled;
        final Color liveFabDot = widget.appState.liveIndicatorColorValue == 0
            ? invertedColor
            : widget.appState.resolveLiveIndicatorColor(context);

        return Scaffold(
          backgroundColor: bgColor,
          floatingActionButton: IgnorePointer(
            ignoring: !showHealthFab,
            child: AnimatedScale(
              scale: showHealthFab ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 240),
              curve: showHealthFab ? Curves.easeOutBack : Curves.easeInCubic,
              child: AnimatedOpacity(
                opacity: showHealthFab ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Padding(
                  padding: EdgeInsets.only(bottom: widget.showBackButton ? 0 : 74),
                  child: Builder(
                    builder: (fabCtx) => BouncingWidget(
                      pressedScale: 0.80,
                      releaseOvershoot: 1.14,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _showGoogleHealthFabDialog(
                          context: context,
                          anchorContext: fabCtx,
                          dialogBg: cardColor,
                          textColor: textColor,
                          subTextColor: subTextColor,
                          primaryColor: primaryColor,
                          invertedColor: invertedColor,
                        );
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: primaryColor,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Center(
                              child: HealthHeartIcon(
                                size: 28,
                                color: invertedColor,
                              ),
                            ),
                          ),
                          if (hcConnected || widget.appState.isSyncingHealth)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: LivePulseDot(
                                color: liveFabDot,
                                size: 7.5,
                                isAnimating: true,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          body: Stack(
            children: [
              Positioned.fill(
                child: PageView(
                  controller: _tabPageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _KeepAliveProgressTab(
                      child: ValueListenableBuilder<String?>(
                        valueListenable: _selectedFilterNotifier,
                        builder: (context, selectedFilter, child) {
                          List<String> exercises = widget.appState.getUniqueExercises(dayId: selectedFilter);
                          
                          if (exercises.isEmpty) {
                            return Padding(
                              padding: EdgeInsets.only(top: exercisesTopPadding + 20),
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: Text(
                                  selectedFilter == null ? 'Add exercises to your schedule first' : 'No exercises in this workout', 
                                  style: TextStyle(color: useMaterialYou ? scheme.onSurfaceVariant : Colors.grey.shade600)
                                ),
                              ),
                            );
                          }

                          return ValueListenableBuilder<bool>(
                            valueListenable: _pageReadyNotifier,
                            builder: (context, isReady, _) {
                              return ListView.builder(
                                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                                cacheExtent: 600,
                                padding: EdgeInsets.only(top: exercisesTopPadding, bottom: widget.showBackButton ? 40 : 120, left: 20, right: 20),
                                itemCount: exercises.length,
                                itemBuilder: (context, index) {
                                  String name = exercises[index];
                                  List<WeightRecord> records = widget.appState.exerciseProgress[name] ?? [];
                                  
                                  String displayWeight = "--";
                                  if (records.isNotEmpty) {
                                    WeightRecord highest = records.first;
                                    double highestNorm = highest.unit == 'kg' ? highest.weight * 2.20462 : highest.weight;
                                    
                                    for (var r in records) {
                                      double norm = r.unit == 'kg' ? r.weight * 2.20462 : r.weight;
                                      if (norm >= highestNorm) {
                                        highest = r;
                                        highestNorm = norm;
                                      }
                                    }
                                    displayWeight = "${highest.weight} ${highest.unit} x ${highest.reps}";
                                  }

                                  final Widget cardWidget = RepaintBoundary(
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      decoration: BoxDecoration(
                                        color: cardColor,
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: !isDark && !useMaterialYou ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                   Text(name, style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                                                   const SizedBox(height: 4),
                                                   MicroValueSwitcher(
                                                     alignment: Alignment.centerLeft,
                                                     child: Text(
                                                       'Highest: $displayWeight',
                                                       key: ValueKey('highest_${name}_$displayWeight'),
                                                       style: TextStyle(color: useMaterialYou ? scheme.onSurfaceVariant : Colors.grey.shade500, fontSize: 14),
                                                     ),
                                                   ),
                                                ],
                                              ),
                                            ),
                                            Row(
                                              children: [
                                                Builder(
                                                  builder: (addBtnCtx) {
                                                    return BouncyActionButton(
                                                      pressedScale: 0.78,
                                                      releaseOvershoot: 1.15,
                                                      twistTurns: 0.25,
                                                      cumulativeTwist: true,
                                                      onTap: () => _showAddWeightDialog(
                                                        context,
                                                        name,
                                                        anchorContext: addBtnCtx,
                                                      ),
                                                      child: CircleAvatar(
                                                        radius: 20,
                                                        backgroundColor: btnBg,
                                                        child: Icon(Icons.add, color: textColor, size: 20),
                                                      ),
                                                    );
                                                  },
                                                ),
                                                const SizedBox(width: 12),
                                                Builder(
                                                  builder: (chartBtnCtx) {
                                                    return BouncyActionButton(
                                                      pressedScale: 0.80,
                                                      releaseOvershoot: 1.14,
                                                      twistTurns: -0.05,
                                                      cumulativeTwist: false,
                                                      onTap: () {
                                                        if (records.isNotEmpty) {
                                                          HapticFeedback.lightImpact();
                                                          Navigator.push(
                                                            context,
                                                            buildSlidePageRoute(
                                                              builder: (context) => ChartPage(
                                                                appState: widget.appState,
                                                                exerciseName: name,
                                                                globalUnitPreference: globalUnit,
                                                              ),
                                                            ),
                                                          );
                                                        }
                                                      },
                                                      child: CircleAvatar(
                                                        radius: 20,
                                                        backgroundColor: btnBg,
                                                        child: Icon(Icons.show_chart, color: records.isNotEmpty ? textColor : (useMaterialYou ? scheme.outline : Colors.grey), size: 20),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                            )
                                          ],
                                        ),
                                      ),
                                    ),
                                  );

                                  return cardWidget;
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                    _KeepAliveProgressTab(
                      child: _buildSessionsView(
                        context: context,
                        topPadding: sessionsTopPadding,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        cardColor: cardColor,
                        primaryColor: primaryColor,
                        invertedColor: invertedColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                        scheme: scheme,
                      ),
                    ),
                    _KeepAliveProgressTab(
                      child: _buildRunsView(
                        context: context,
                        topPadding: sessionsTopPadding,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        cardColor: cardColor,
                        primaryColor: primaryColor,
                        dialogBg: isDark
                            ? (useMaterialYou ? scheme.surfaceContainerHigh : const Color(0xFF141416))
                            : (useMaterialYou ? scheme.surfaceContainerHigh : Colors.white),
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                        scheme: scheme,
                      ),
                    ),
                    _KeepAliveProgressTab(
                      child: ListView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: EdgeInsets.only(
                          top: sessionsTopPadding,
                          left: 20,
                          right: 20,
                          bottom: widget.showBackButton ? 40 : 120,
                        ),
                        children: [
                          GymDaysCard(
                            appState: widget.appState,
                            isDark: isDark,
                            useMaterialYou: useMaterialYou,
                            isPremiumBlack: isPremiumBlack,
                            scheme: scheme,
                            cardColor: cardColor,
                            dialogBg: isDark
                                ? (useMaterialYou ? scheme.surfaceContainerHigh : const Color(0xFF141416))
                                : (useMaterialYou ? scheme.surfaceContainerHigh : Colors.white),
                            textColor: textColor,
                            subTextColor: subTextColor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AppFrostedSurface(
                  enabled: widget.appState.frostedBlurEnabled,
                  intensity: widget.appState.blurIntensity,
                  baseColor: bgColor.withValues(alpha: 0.94),
                  isDark: isDark,
                  border: widget.appState.frostedBlurEnabled
                      ? Border(
                          bottom: BorderSide(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
                            width: 0.6,
                          ),
                        )
                      : null,
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 25,
                    left: 20,
                    right: 20,
                    bottom: 18,
                  ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 44,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (widget.showBackButton) ...[
                                  BouncingWidget(
                                    onTap: () => Navigator.pop(context),
                                    child: CircleAvatar(
                                      radius: 20, 
                                      backgroundColor: useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF1C1C1E) : Colors.white), 
                                      child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18)
                                    ),
                                  ),
                                  const SizedBox(width: 15),
                                ],
                                Expanded(
                                  child: Text(
                                    'Progress',
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 30,
                                      fontWeight: FontWeight.bold,
                                      height: 1.0,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (!widget.showBackButton) ...[
                                  const SizedBox(width: 12),
                                  ProfileAvatarButton(
                                    appState: widget.appState,
                                    textColor: textColor,
                                    borderColor: isPremiumBlack
                                        ? (isDark ? Colors.white24 : Colors.black12)
                                        : scheme.outlineVariant,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Tab selector: Exercises vs Sessions vs Runs (borderless pill with liquid wall-hit indicator)
                          Container(
                            height: 44,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: unselectedChipBg,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Stack(
                              children: [
                                LiquidPillIndicator(
                                  itemCount: 4,
                                  selectedIndex: _selectedTab,
                                  borderRadius: BorderRadius.circular(18),
                                  color: primaryColor,
                                  duration: const Duration(milliseconds: 380),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: BouncingWidget(
                                        pressedScale: 0.95,
                                        onTap: () => _switchTab(0),
                                        child: Center(
                                          child: AnimatedScale(
                                            scale: _selectedTab == 0 ? 1.05 : 1.0,
                                            duration: const Duration(milliseconds: 200),
                                            curve: Curves.easeOutBack,
                                            child: AnimatedDefaultTextStyle(
                                              duration: const Duration(milliseconds: 220),
                                              style: TextStyle(
                                                color: _selectedTab == 0 ? invertedColor : textColor,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12.5,
                                              ),
                                              child: const Text('Exercises', maxLines: 1, overflow: TextOverflow.ellipsis),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: BouncingWidget(
                                        pressedScale: 0.95,
                                        onTap: () => _switchTab(1),
                                        child: Center(
                                          child: AnimatedScale(
                                            scale: _selectedTab == 1 ? 1.05 : 1.0,
                                            duration: const Duration(milliseconds: 200),
                                            curve: Curves.easeOutBack,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Flexible(
                                                  child: AnimatedDefaultTextStyle(
                                                    duration: const Duration(milliseconds: 220),
                                                    style: TextStyle(
                                                      color: _selectedTab == 1 ? invertedColor : textColor,
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 12.5,
                                                    ),
                                                    child: const Text('Sessions', maxLines: 1, overflow: TextOverflow.ellipsis),
                                                  ),
                                                ),
                                                if (widget.appState.activeSession != null) ...[
                                                  const SizedBox(width: 5),
                                                  LivePulseDot(
                                                    color: widget.appState.resolveLiveIndicatorColor(context),
                                                    size: 6.5,
                                                    isAnimating: true,
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: BouncingWidget(
                                        pressedScale: 0.95,
                                        onTap: () => _switchTab(2),
                                        child: Center(
                                          child: AnimatedScale(
                                            scale: _selectedTab == 2 ? 1.05 : 1.0,
                                            duration: const Duration(milliseconds: 200),
                                            curve: Curves.easeOutBack,
                                            child: AnimatedDefaultTextStyle(
                                              duration: const Duration(milliseconds: 220),
                                              style: TextStyle(
                                                color: _selectedTab == 2 ? invertedColor : textColor,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12.5,
                                              ),
                                              child: const Text('Runs', maxLines: 1, overflow: TextOverflow.ellipsis),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: BouncingWidget(
                                        key: const Key('progress_days_tab'),
                                        pressedScale: 0.95,
                                        onTap: () => _switchTab(3),
                                        child: Center(
                                          child: AnimatedScale(
                                            scale: _selectedTab == 3 ? 1.05 : 1.0,
                                            duration: const Duration(milliseconds: 200),
                                            curve: Curves.easeOutBack,
                                            child: AnimatedDefaultTextStyle(
                                              duration: const Duration(milliseconds: 220),
                                              style: TextStyle(
                                                color: _selectedTab == 3 ? invertedColor : textColor,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12.5,
                                              ),
                                              child: const Text('Days', maxLines: 1, overflow: TextOverflow.ellipsis),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          
                          AnimatedSize(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: _selectedTab == 0
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 14),
                                    child: SizedBox(
                                      height: 40,
                                      child: ListView(
                                        scrollDirection: Axis.horizontal,
                                        physics: const BouncingScrollPhysics(),
                                        clipBehavior: Clip.none,
                                        children: [
                                          _FilterChip(
                                            label: "All",
                                            dayId: null,
                                            selectedFilterNotifier: _selectedFilterNotifier,
                                            isDark: isDark,
                                            useMaterialYou: useMaterialYou,
                                            primaryColor: primaryColor,
                                            invertedColor: invertedColor,
                                            unselectedBg: unselectedChipBg,
                                            borderColor: chipBorderColor,
                                          ),
                                          ...widget.appState.days.map((d) => _FilterChip(
                                            label: d.name,
                                            dayId: d.id,
                                            selectedFilterNotifier: _selectedFilterNotifier,
                                            isDark: isDark,
                                            useMaterialYou: useMaterialYou,
                                            primaryColor: primaryColor,
                                            invertedColor: invertedColor,
                                            unselectedBg: unselectedChipBg,
                                            borderColor: chipBorderColor,
                                          )),
                                        ],
                                      ),
                                    ),
                                  )
                                : const SizedBox(width: double.infinity),
                          ),
                        ],
                      ),
                ),
              ),

              Align(
                alignment: Alignment.topCenter,
                child: ConfettiWidget(
                  confettiController: _confettiController,
                  blastDirection: math.pi / 2, 
                  maxBlastForce: 5,
                  minBlastForce: 2,
                  emissionFrequency: 0.05,
                  numberOfParticles: 20,
                  gravity: 0.1,
                  colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange, Colors.purple],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDateTime(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    final min = dt.minute.toString().padLeft(2, '0');
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} • $hour:$min $ampm';
  }

  void _confirmDeleteSession(
    BuildContext context,
    WorkoutSession session,
    bool isDark,
    bool useMaterialYou,
    ColorScheme scheme,
    Color dialogBg,
    Color textColor, {
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Text('Delete Session', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          ),
          content: PopupStaggerItem(
            index: 1,
            child: Text('Remove this ${session.dayName} session from your workout history?', style: TextStyle(color: textColor.withValues(alpha: 0.8))),
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(dialogContext),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Cancel', style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.w600)),
              ),
            ),
            BouncingWidget(
              onTap: () {
                widget.appState.deleteSession(session);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Delete', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSessionsView({
    required BuildContext context,
    required double topPadding,
    required Color textColor,
    required Color subTextColor,
    required Color cardColor,
    required Color primaryColor,
    required Color invertedColor,
    required bool isDark,
    required bool useMaterialYou,
    required ColorScheme scheme,
  }) {
    final activeSession = widget.appState.activeSession;
    final sessions = widget.appState.sessionHistory.reversed.toList();
    final avgDuration = widget.appState.getAverageSessionDuration();
    final weeklyCount = widget.appState.getWeeklySessionCount();
    final monthlyCount = widget.appState.getMonthlySessionCount();
    final totalCount = widget.appState.totalSessions;

    final double bottomPad = widget.showBackButton ? 40 : 120;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      cacheExtent: 600,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(
            top: topPadding,
            left: 20,
            right: 20,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Stats 2x2 Grid
                Row(
                  children: [
                    Expanded(
                      child: _buildSessionStatCard(
                        icon: Icons.timer_outlined,
                        label: 'Avg Duration',
                        value: avgDuration > 0 ? '${avgDuration.round()}m' : '--',
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSessionStatCard(
                        icon: Icons.calendar_today,
                        label: 'This Week',
                        value: '$weeklyCount',
                        unit: 'workouts',
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildSessionStatCard(
                        icon: Icons.event_note,
                        label: 'This Month',
                        value: '$monthlyCount',
                        unit: 'workouts',
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSessionStatCard(
                        icon: Icons.fitness_center,
                        label: 'All-Time',
                        value: '$totalCount',
                        unit: 'sessions',
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                  ],
                ),
                if (widget.appState.healthConnectEnabled ||
                    sessions.any((s) => s.healthData?.displayCalories != null)) ...[
                  const SizedBox(height: 12),
                  (() {
                    final int burnedTotal = widget.appState.totalWorkoutCaloriesBurned;
                    final int activeMinTotal = sessions.fold<int>(
                      0,
                      (sum, s) => sum + (s.healthData?.activeMinutes ?? 0),
                    );
                    return Row(
                      children: [
                        Expanded(
                          child: _buildSessionStatCard(
                            icon: Icons.local_fire_department_rounded,
                            label: 'Burned Calories',
                            value: '$burnedTotal',
                            unit: 'kcal',
                            cardColor: cardColor,
                            textColor: textColor,
                            subTextColor: subTextColor,
                            primaryColor: primaryColor,
                            isDark: isDark,
                            useMaterialYou: useMaterialYou,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildSessionStatCard(
                            icon: Icons.bolt_rounded,
                            label: 'Active Time',
                            value: '$activeMinTotal',
                            unit: 'min',
                            cardColor: cardColor,
                            textColor: textColor,
                            subTextColor: subTextColor,
                            primaryColor: primaryColor,
                            isDark: isDark,
                            useMaterialYou: useMaterialYou,
                          ),
                        ),
                      ],
                    );
                  })(),
                ],
                const SizedBox(height: 24),

                // Live Active Session Banner if active
                if (activeSession != null) ...[
                  (() {
                    final Color liveColor = widget.appState.resolveLiveIndicatorColor(context);
                    final Color onLive = liveColor.computeLuminance() > 0.55 ? Colors.black : Colors.white;
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: liveColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          LivePulseDot(color: liveColor, size: 10, isAnimating: true),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Active Workout: ${activeSession.dayName}', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 15)),
                                const SizedBox(height: 2),
                                Text('Duration: ${activeSession.durationFormatted}', style: TextStyle(color: subTextColor, fontSize: 13)),
                              ],
                            ),
                          ),
                          BouncingWidget(
                            onTap: () {
                              HapticFeedback.heavyImpact();
                              widget.appState.endSession();
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: liveColor,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              child: Text('End Session', style: TextStyle(color: onLive, fontSize: 13, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    );
                  })(),
                  const SizedBox(height: 24),
                ],

                Text(
                  'Workout History',
                  style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),

                if (sessions.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: !isDark && !useMaterialYou ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.history, size: 48, color: subTextColor),
                        const SizedBox(height: 12),
                        Text('No Workout Sessions Yet', style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(
                          'Tap "Start Session" when working out to track duration, frequency, and your full history.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: subTextColor, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (sessions.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.only(left: 20, right: 20, bottom: bottomPad),
            sliver: SliverList.builder(
              itemCount: sessions.length,
              itemBuilder: (context, idx) {
                final session = sessions[idx];
                final HealthSessionMetrics? watchData = session.healthData;
                final bool hasWatch = watchData != null && watchData.hasMetrics;

                return RepaintBoundary(
                  key: ValueKey('sess_${session.id}_${session.startTime.millisecondsSinceEpoch}'),
                  child: Builder(
                    builder: (sessionCardCtx) => BouncingWidget(
                      pressedScale: 0.96,
                      onTap: () => _showSessionDetailDialog(
                        context: context,
                        session: session,
                        dialogBg: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        invertedColor: invertedColor,
                        isDark: isDark,
                        anchorContext: sessionCardCtx,
                      ),
                      child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: !isDark && !useMaterialYou
                                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                                : [],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: primaryColor.withValues(alpha: 0.12),
                                    child: Icon(
                                      session.dayId == 'health_connect'
                                          ? Icons.watch_rounded
                                          : Icons.fitness_center,
                                      color: textColor,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          session.dayName,
                                          style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _formatDateTime(session.startTime),
                                          style: TextStyle(color: subTextColor, fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: primaryColor.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.timer_outlined, size: 13, color: textColor),
                                        const SizedBox(width: 4),
                                        Text(
                                          session.durationFormatted,
                                          style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Builder(
                                    builder: (delSessCtx) {
                                      return BouncingWidget(
                                        onTap: () => _confirmDeleteSession(
                                          context,
                                          session,
                                          isDark,
                                          useMaterialYou,
                                          scheme,
                                          cardColor,
                                          textColor,
                                          anchorContext: delSessCtx,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Icon(Icons.delete_outline, size: 20, color: Colors.red.shade400),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              if (hasWatch) ...[
                                const SizedBox(height: 11),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (watchData.avgHeartRate != null)
                                      _buildHealthMetricPill(
                                        icon: Icons.favorite_rounded,
                                        label: '${watchData.avgHeartRate} bpm',
                                        tint: const Color(0xFFEF4444),
                                        textColor: textColor,
                                      ),
                                    if (watchData.displayCalories != null)
                                      _buildHealthMetricPill(
                                        icon: Icons.local_fire_department_rounded,
                                        label: '${watchData.displayCalories} kcal',
                                        tint: const Color(0xFFF97316),
                                        textColor: textColor,
                                      ),
                                    if (watchData.activeMinutes != null)
                                      _buildHealthMetricPill(
                                        icon: Icons.bolt_rounded,
                                        label: '${watchData.activeMinutes}m active',
                                        tint: primaryColor,
                                        textColor: textColor,
                                      ),
                                    if (watchData.sourceName != null && watchData.sourceName!.isNotEmpty)
                                      _buildHealthMetricPill(
                                        icon: Icons.watch_rounded,
                                        label: watchData.sourceName!,
                                        tint: subTextColor,
                                        textColor: subTextColor,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
            ),
          )
        else
          SliverToBoxAdapter(child: SizedBox(height: bottomPad)),
      ],
    );
  }

  Widget _buildSessionStatCard({
    IconData? icon,
    Widget? iconWidget,
    required String label,
    required String value,
    String? unit,
    required Color cardColor,
    required Color textColor,
    required Color subTextColor,
    required Color primaryColor,
    required bool isDark,
    required bool useMaterialYou,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        boxShadow: !isDark && !useMaterialYou ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (iconWidget != null)
                iconWidget
              else
                Icon(icon ?? Icons.analytics_outlined, size: 16, color: subTextColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: subTextColor, fontSize: 12, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                alignment: Alignment.centerLeft,
                child: child,
              ),
            ),
            child: FittedBox(
              key: ValueKey('stat_${label}_${value}_${unit ?? ''}'),
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(value, style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.bold)),
                  if (unit != null) ...[
                    const SizedBox(width: 4),
                    Text(unit, style: TextStyle(color: subTextColor, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRunsView({
    required BuildContext context,
    required double topPadding,
    required Color textColor,
    required Color subTextColor,
    required Color cardColor,
    required Color primaryColor,
    required Color dialogBg,
    required bool isDark,
    required bool useMaterialYou,
    required ColorScheme scheme,
  }) {
    final bool inMiles = widget.appState.runUseMiles;
    final double unitDiv = inMiles ? 1609.344 : 1000.0;
    final String unitLabel = inMiles ? 'mi' : 'km';

    final runs = widget.appState.runHistory.reversed.toList();
    final double weeklyDist = widget.appState.getWeeklyRunDistanceMeters() / unitDiv;
    final double monthlyDist = widget.appState.getMonthlyRunDistanceMeters() / unitDiv;
    final double totalDist = widget.appState.getTotalRunDistanceMeters() / unitDiv;
    final double avgPaceSecPerKm = widget.appState.getAverageRunPaceSecPerKm();
    final double avgPaceUnit = inMiles ? avgPaceSecPerKm * 1.609344 : avgPaceSecPerKm;

    String avgPaceStr = '--:--';
    if (avgPaceUnit > 0) {
      final totalSec = avgPaceUnit.round().clamp(0, 5999);
      avgPaceStr = '${totalSec ~/ 60}:${(totalSec % 60).toString().padLeft(2, '0')}';
    }

    final Color routeColor = (!useMaterialYou && widget.appState.themePresetId == 'default_black')
        ? (isDark ? Colors.white : Colors.black)
        : primaryColor;

    final recentRuns = widget.appState.runHistory.length > 7
        ? widget.appState.runHistory.sublist(widget.appState.runHistory.length - 7)
        : widget.appState.runHistory;

    final double bottomPad = widget.showBackButton ? 40 : 120;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      cacheExtent: 600,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(
            top: topPadding,
            left: 20,
            right: 20,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildSessionStatCard(
                        icon: Icons.calendar_today,
                        label: 'This Week',
                        value: weeklyDist.toStringAsFixed(1),
                        unit: unitLabel,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSessionStatCard(
                        icon: Icons.speed_rounded,
                        label: 'Avg Pace',
                        value: avgPaceStr,
                        unit: '/$unitLabel',
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildSessionStatCard(
                        icon: Icons.event_note,
                        label: 'This Month',
                        value: monthlyDist.toStringAsFixed(1),
                        unit: unitLabel,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSessionStatCard(
                        iconWidget: RunningShoeIcon(size: 18, color: subTextColor),
                        label: 'Total (${runs.length})',
                        value: totalDist.toStringAsFixed(1),
                        unit: unitLabel,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                      ),
                    ),
                  ],
                ),
                if (recentRuns.length >= 2) ...[
                  const SizedBox(height: 18),
                  RepaintBoundary(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: !isDark && !useMaterialYou
                            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                            : [],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Recent Distance ($unitLabel)',
                            style: TextStyle(color: textColor, fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            height: 130,
                            child: BarChart(
                              BarChartData(
                                gridData: const FlGridData(show: false),
                                borderData: FlBorderData(show: false),
                                titlesData: FlTitlesData(
                                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      getTitlesWidget: (val, _) {
                                        final i = val.toInt();
                                        if (i < 0 || i >= recentRuns.length) return const SizedBox.shrink();
                                        final d = recentRuns[i].startTime;
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 6),
                                          child: Text(
                                            '${d.month}/${d.day}',
                                            style: TextStyle(color: subTextColor, fontSize: 10),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                barGroups: recentRuns.asMap().entries.map((entry) {
                                  final double dist = entry.value.distanceMeters / unitDiv;
                                  return BarChartGroupData(
                                    x: entry.key,
                                    barRods: [
                                      BarChartRodData(
                                        toY: dist > 0 ? dist : 0.05,
                                        width: 18,
                                        color: routeColor,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                  'Run History',
                  style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                if (runs.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: !isDark && !useMaterialYou
                          ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                          : [],
                    ),
                    child: Column(
                      children: [
                        RunningShoeIcon(size: 48, color: subTextColor),
                        const SizedBox(height: 12),
                        Text(
                          'No Runs Tracked Yet',
                          style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Head to the Running tab and tap RUN to track distance, pace, route, and time.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: subTextColor, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (runs.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.only(left: 20, right: 20, bottom: bottomPad),
            sliver: SliverList.builder(
              itemCount: runs.length,
              itemBuilder: (context, idx) {
                final run = runs[idx];
                return RepaintBoundary(
                  key: ValueKey('run_hist_${run.id}'),
                  child: Builder(
                    builder: (runCardCtx) {
                      return BouncingWidget(
                        pressedScale: 0.96,
                        onTap: () => _showRunDetailDialog(
                          context: context,
                          run: run,
                          inMiles: inMiles,
                          textColor: textColor,
                          subTextColor: subTextColor,
                          dialogBg: dialogBg,
                          routeColor: routeColor,
                          isDark: isDark,
                          anchorContext: runCardCtx,
                        ),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: !isDark && !useMaterialYou
                                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                                : [],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.black : const Color(0xFFF2F2F7),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: run.routePoints.length >= 2
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: RoutePreviewCanvas(
                                          points: run.routePoints,
                                          routeColor: routeColor,
                                          gridColor: Colors.transparent,
                                          showGrid: false,
                                          strokeWidth: 2.2,
                                          padding: const EdgeInsets.all(8),
                                        ),
                                      )
                                    : RunningShoeIcon(color: routeColor, size: 24),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      run.title,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _formatDateTime(run.startTime),
                                      style: TextStyle(color: subTextColor, fontSize: 12),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      run.usedGps
                                          ? '${run.formattedDistance(inMiles: inMiles)} • ${run.formattedDuration()} • ${run.formattedPace(inMiles: inMiles)}'
                                          : '${run.formattedDuration()} • Timer Mode • ${run.healthData?.displayCalories ?? run.calories} kcal',
                                      style: TextStyle(
                                        color: routeColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (run.healthData != null && run.healthData!.avgHeartRate != null) ...[
                                      const SizedBox(height: 5),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _buildHealthMetricPill(
                                            icon: Icons.favorite_rounded,
                                            label: '${run.healthData!.avgHeartRate} bpm',
                                            tint: const Color(0xFFEF4444),
                                            textColor: textColor,
                                          ),
                                          if (run.healthData!.sourceName != null &&
                                              run.healthData!.sourceName!.isNotEmpty)
                                            _buildHealthMetricPill(
                                              icon: Icons.watch_rounded,
                                              label: run.healthData!.sourceName!,
                                              tint: subTextColor,
                                              textColor: subTextColor,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Builder(
                                builder: (delRunCtx) {
                                  return BouncingWidget(
                                    onTap: () => _confirmDeleteRun(
                                      context,
                                      run,
                                      dialogBg,
                                      textColor,
                                      anchorContext: delRunCtx,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Icon(Icons.delete_outline, color: subTextColor, size: 20),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          )
        else
          SliverToBoxAdapter(child: SizedBox(height: bottomPad)),
      ],
    );
  }

  void _confirmDeleteRun(
    BuildContext context,
    RunSession run,
    Color dialogBg,
    Color textColor, {
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Text('Delete Run', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          ),
          content: PopupStaggerItem(
            index: 1,
            child: Text(
              'Remove this ${run.title} from your run history?',
              style: TextStyle(color: textColor.withValues(alpha: 0.8)),
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(dialogContext),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Cancel', style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.w600)),
              ),
            ),
            BouncingWidget(
              onTap: () {
                widget.appState.deleteRunSession(run);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Delete', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showRunDetailDialog({
    required BuildContext context,
    required RunSession run,
    required bool inMiles,
    required Color textColor,
    required Color subTextColor,
    required Color dialogBg,
    required Color routeColor,
    required bool isDark,
    BuildContext? anchorContext,
  }) {
    final bool canUseLiveMap = widget.appState.runMapEnabled &&
        widget.appState.runMapConsentAccepted &&
        run.routePoints.length >= 2;
    final List<LatLng> mapPoints =
        run.routePoints.map((p) => LatLng(p.lat, p.lng)).toList();

    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(run.title, style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(_formatDateTime(run.startTime), style: TextStyle(color: subTextColor, fontSize: 12)),
              ],
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (run.routePoints.length >= 2)
                  PopupStaggerItem(
                    index: 1,
                    child: Container(
                      height: 190,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black : const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: canUseLiveMap
                            ? (() {
                                final providerId = widget.appState.runMapProvider;
                                final providerOpt = MapTileConfig.getOption(providerId);
                                final mapColorId = widget.appState.runMapColorId;
                                final customMapColor = widget.appState.runMapCustomColorValue;
                                final tileUrl = MapTileConfig.buildTileUrl(
                                  providerId: providerId,
                                  isDark: isDark,
                                  cartoApiKey: widget.appState.runCartoApiKey,
                                  mapColorId: mapColorId,
                                );
                                final subdomains = MapTileConfig.getSubdomains(providerId);
                                final providerCacheKey = '${providerId}_$isDark';
                                if (_dialogTileProviderKey != providerCacheKey ||
                                    _dialogTileProvider == null) {
                                  _dialogTileProviderKey = providerCacheKey;
                                  _dialogTileProvider = NetworkTileProvider(
                                    headers: MapTileConfig.buildHeaders(),
                                  );
                                }
                                Widget layer = TileLayer(
                                  urlTemplate: tileUrl,
                                  subdomains: subdomains,
                                  tileProvider: _dialogTileProvider!,
                                  userAgentPackageName: 'com.chathushka.workouts',
                                  minZoom: providerOpt.minZoom,
                                  maxZoom: providerOpt.maxZoom,
                                  maxNativeZoom: providerOpt.maxNativeZoom,
                                  evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                                );
                                final ColorFilter? colorFilter = MapTileConfig.resolveColorFilter(
                                  providerId: providerId,
                                  isDark: isDark,
                                  mapColorId: mapColorId,
                                  customColorValue: customMapColor,
                                );
                                if (colorFilter != null) {
                                  layer = ColorFiltered(
                                    colorFilter: colorFilter,
                                    child: layer,
                                  );
                                }
                                return RepaintBoundary(
                                  child: FlutterMap(
                                    options: MapOptions(
                                      minZoom: providerOpt.minZoom,
                                      maxZoom: providerOpt.maxZoom,
                                      interactionOptions: const InteractionOptions(
                                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                                      ),
                                      initialCameraFit: CameraFit.bounds(
                                        bounds: LatLngBounds.fromPoints(mapPoints),
                                        padding: const EdgeInsets.all(24),
                                        maxZoom: providerOpt.maxZoom,
                                      ),
                                    ),
                                    children: [
                                      layer,
                                      PolylineLayer(
                                        polylines: [
                                          Polyline(points: mapPoints, strokeWidth: 4.5, color: routeColor),
                                        ],
                                      ),
                                      Align(
                                        alignment: Alignment.bottomLeft,
                                        child: IgnorePointer(
                                          child: Padding(
                                            padding: const EdgeInsets.all(6),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.65),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                providerOpt.attribution,
                                                style: TextStyle(
                                                  color: isDark ? Colors.white70 : Colors.black87,
                                                  fontSize: 8.5,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              })()
                            : RoutePreviewCanvas(
                                points: run.routePoints,
                                routeColor: routeColor,
                                gridColor: isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : Colors.black.withValues(alpha: 0.05),
                              ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                PopupStaggerItem(
                  index: 2,
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _runDetailMetric('Time', run.formattedDuration(), textColor, subTextColor),
                          _runDetailMetric(
                            'Distance',
                            run.usedGps ? run.formattedDistance(inMiles: inMiles) : 'Timer',
                            textColor,
                            subTextColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _runDetailMetric(
                            'Avg Pace',
                            run.usedGps ? run.formattedPace(inMiles: inMiles) : '--',
                            textColor,
                            subTextColor,
                          ),
                          _runDetailMetric(
                            'Calories',
                            '${run.healthData?.displayCalories ?? run.calories} kcal',
                            textColor,
                            subTextColor,
                          ),
                        ],
                      ),
                      if (run.healthData != null && run.healthData!.hasMetrics) ...[
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _runDetailMetric(
                              'Watch Heart Rate',
                              run.healthData!.avgHeartRate != null
                                  ? '${run.healthData!.avgHeartRate} bpm'
                                  : '--',
                              textColor,
                              subTextColor,
                            ),
                            _runDetailMetric(
                              'Active Time',
                              run.healthData!.activeMinutes != null
                                  ? '${run.healthData!.activeMinutes} min'
                                  : (run.healthData!.sourceName ?? '--'),
                              textColor,
                              subTextColor,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(dialogContext),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Close', style: TextStyle(color: routeColor, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showGoogleHealthFabDialog({
    required BuildContext context,
    required BuildContext anchorContext,
    required Color dialogBg,
    required Color textColor,
    required Color subTextColor,
    required Color primaryColor,
    required Color invertedColor,
  }) {
    widget.appState.verifyGoogleHealthConnectivity();
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) {
        return ListenableBuilder(
          listenable: widget.appState,
          builder: (ctx, _) {
            final bool connected = widget.appState.healthConnectEnabled;
            final bool syncing = widget.appState.isSyncingHealth;
            final Color liveColor =
                widget.appState.resolveLiveIndicatorColor(ctx);
            final int workoutKcal = widget.appState.totalWorkoutCaloriesBurned;
            final int syncedSessions = widget.appState.sessionHistory
                .where((s) => s.healthData != null && s.healthData!.hasMetrics)
                .length;
            final int syncedRuns = widget.appState.runHistory
                .where((r) => r.healthData != null && r.healthData!.hasMetrics)
                .length;

            return AlertDialog(
              backgroundColor: dialogBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: PopupStaggerItem(
                index: 0,
                child: Row(
                  children: [
                    HealthHeartIcon(size: 24, color: textColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Google Health',
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              LivePulseDot(
                                color: connected ? liveColor : subTextColor,
                                size: 6,
                                isAnimating: connected || syncing,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  syncing
                                      ? 'Syncing...'
                                      : (connected ? 'Connected' : 'Not connected'),
                                  style: TextStyle(
                                    color: connected ? liveColor : subTextColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              content: PopupStaggerItem(
                index: 1,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _sessionDialogStatTile(
                            label: 'Workout Burn',
                            value: connected ? '$workoutKcal kcal' : '-- kcal',
                            tileBg: textColor.withValues(alpha: 0.06),
                            textColor: textColor,
                            subTextColor: subTextColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _sessionDialogStatTile(
                            label: 'Enriched',
                            value: '$syncedSessions w · $syncedRuns r',
                            tileBg: textColor.withValues(alpha: 0.06),
                            textColor: textColor,
                            subTextColor: subTextColor,
                          ),
                        ),
                      ],
                    ),
                    if (widget.appState.healthSyncStatus.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        widget.appState.healthSyncStatus,
                        style: TextStyle(color: subTextColor, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                BouncingWidget(
                  onTap: () {
                    Navigator.pop(dialogCtx);
                    Navigator.push(
                      context,
                      buildSlidePageRoute(
                        builder: (_) => GoogleHealthPage(appState: widget.appState),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      'Overview Panel',
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                BouncingWidget(
                  onTap: syncing
                      ? null
                      : () async {
                          HapticFeedback.mediumImpact();
                          if (connected) {
                            await widget.appState.syncHealthData(
                              importWatchRuns: true,
                            );
                          } else {
                            await widget.appState.connectGoogleHealth(
                              requestRunWrite: true,
                            );
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      syncing
                          ? 'Syncing...'
                          : (connected ? 'Sync Now' : 'Connect'),
                      style: TextStyle(
                        color: invertedColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildHealthMetricPill({
    required IconData icon,
    required String label,
    required Color tint,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: tint),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showSessionDetailDialog({
    required BuildContext context,
    required WorkoutSession session,
    required Color dialogBg,
    required Color textColor,
    required Color subTextColor,
    required Color primaryColor,
    required Color invertedColor,
    required bool isDark,
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        bool syncingThis = false;
        String? statusNote;
        return StatefulBuilder(
          builder: (sbCtx, setDialogState) {
            final HealthSessionMetrics? watch = session.healthData;
            final bool hasWatch = watch != null && watch.hasMetrics;
            final Color tileBg = isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.04);

            return AlertDialog(
              backgroundColor: dialogBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: PopupStaggerItem(
                index: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.dayName,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDateTime(session.startTime),
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                    if (watch?.sourceName != null &&
                        watch!.sourceName!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _buildHealthMetricPill(
                        icon: Icons.watch_rounded,
                        label: 'Synced from ${watch.sourceName}',
                        tint: primaryColor,
                        textColor: textColor,
                      ),
                    ],
                  ],
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PopupStaggerItem(
                        index: 1,
                        child: Row(
                          children: [
                            Expanded(
                              child: _sessionDialogStatTile(
                                label: 'Duration',
                                value: session.durationFormatted,
                                tileBg: tileBg,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _sessionDialogStatTile(
                                label: 'Active Time',
                                value: watch?.activeMinutes != null
                                    ? '${watch!.activeMinutes} min'
                                    : '--',
                                tileBg: tileBg,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      PopupStaggerItem(
                        index: 2,
                        child: Row(
                          children: [
                            Expanded(
                              child: _sessionDialogStatTile(
                                label: 'Avg / Peak HR',
                                value: watch?.avgHeartRate != null
                                    ? '${watch!.avgHeartRate}'
                                        '${watch.maxHeartRate != null ? " / ${watch.maxHeartRate}" : ""} bpm'
                                    : '-- bpm',
                                tileBg: tileBg,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _sessionDialogStatTile(
                                label: 'Calories',
                                value: watch?.displayCalories != null
                                    ? '${watch!.displayCalories} kcal'
                                    : '-- kcal',
                                tileBg: tileBg,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (watch != null &&
                          (watch.steps != null || watch.distanceMeters != null)) ...[
                        const SizedBox(height: 8),
                        PopupStaggerItem(
                          index: 3,
                          child: Row(
                            children: [
                              Expanded(
                                child: _sessionDialogStatTile(
                                  label: 'Watch Steps',
                                  value: watch.steps != null ? '${watch.steps}' : '--',
                                  tileBg: tileBg,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _sessionDialogStatTile(
                                  label: 'Watch Distance',
                                  value: watch.distanceMeters != null
                                      ? '${(watch.distanceMeters! / 1000.0).toStringAsFixed(2)} km'
                                      : '--',
                                  tileBg: tileBg,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (hasWatch && watch.heartRateSamples.length >= 2) ...[
                        const SizedBox(height: 14),
                        PopupStaggerItem(
                          index: 4,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: tileBg,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Heart Rate Curve (${watch.minHeartRate ?? "--"}–${watch.maxHeartRate ?? "--"} bpm)',
                                  style: TextStyle(
                                    color: subTextColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 110,
                                  child: _buildSessionHrChart(watch.heartRateSamples),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ] else if (!hasWatch) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: tileBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            statusNote ??
                                'No smartwatch data mapped to this workout yet. Tap Sync Watch below to pull matching HR, calories, and active minutes from Google Health.',
                            style: TextStyle(color: subTextColor, fontSize: 12, height: 1.35),
                          ),
                        ),
                      ] else if (statusNote != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          statusNote!,
                          style: TextStyle(color: subTextColor, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                BouncingWidget(
                  onTap: syncingThis
                      ? null
                      : () async {
                          HapticFeedback.selectionClick();
                          setDialogState(() {
                            syncingThis = true;
                            statusNote = null;
                          });
                          final synced = await widget.appState
                              .syncSingleWorkoutSession(session);
                          if (!sbCtx.mounted) return;
                          setDialogState(() {
                            syncingThis = false;
                            statusNote = synced != null
                                ? 'Watch data mapped!'
                                : widget.appState.healthSyncStatus;
                          });
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text(
                      syncingThis
                          ? 'Syncing...'
                          : (hasWatch ? 'Re-Sync Watch' : 'Sync Watch Data'),
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                BouncingWidget(
                  onTap: () => Navigator.pop(dialogContext),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Done',
                      style: TextStyle(
                        color: invertedColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _sessionDialogStatTile({
    required String label,
    required String value,
    required Color tileBg,
    required Color textColor,
    required Color subTextColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: subTextColor, fontSize: 11, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: textColor,
              fontSize: 15,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSessionHrChart(List<int> hrSamples) {
    final int minVal = hrSamples.reduce(math.min);
    final int maxVal = hrSamples.reduce(math.max);
    final double minY = math.max(30.0, (minVal - 10).toDouble());
    final double maxY = math.min(240.0, (maxVal + 10).toDouble());
    const Color hrColor = Color(0xFFEF4444);

    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY > minY ? maxY : minY + 20,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: List<FlSpot>.generate(
              hrSamples.length,
              (i) => FlSpot(i.toDouble(), hrSamples[i].toDouble()),
            ),
            isCurved: true,
            curveSmoothness: 0.35,
            color: hrColor,
            barWidth: 2.6,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  hrColor.withValues(alpha: 0.28),
                  hrColor.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _runDetailMetric(String label, String val, Color textColor, Color subTextColor) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: subTextColor, fontSize: 12)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _KeepAliveProgressTab extends StatefulWidget {
  final Widget child;
  const _KeepAliveProgressTab({required this.child});

  @override
  State<_KeepAliveProgressTab> createState() => _KeepAliveProgressTabState();
}

class _KeepAliveProgressTabState extends State<_KeepAliveProgressTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(child: widget.child);
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final String? dayId;
  final ValueNotifier<String?> selectedFilterNotifier;
  final bool isDark;
  final bool useMaterialYou;
  final Color primaryColor;
  final Color invertedColor;
  final Color unselectedBg;
  final Color borderColor;

  const _FilterChip({
    required this.label,
    required this.dayId,
    required this.selectedFilterNotifier,
    required this.isDark,
    required this.useMaterialYou,
    required this.primaryColor,
    required this.invertedColor,
    required this.unselectedBg,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: selectedFilterNotifier,
      builder: (context, selectedFilter, _) {
        bool isSelected = selectedFilter == dayId;
        return BouncingWidget(
          pressedScale: 0.88,
          releaseOvershoot: 1.09,
          onTap: () {
            HapticFeedback.selectionClick();
            selectedFilterNotifier.value = dayId;
          },
          child: AnimatedScale(
            scale: isSelected ? 1.03 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: const Cubic(0.16, 1.0, 0.3, 1.0),
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? primaryColor : unselectedBg,
                borderRadius: BorderRadius.circular(20),
                boxShadow: !isDark && !useMaterialYou && !isSelected ? [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)] : [],
              ),
              child: Center(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(color: isSelected ? invertedColor : Colors.grey.shade500, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, fontSize: 14),
                  child: Text(label),
                ),
              ),
            ),
          ),
        );
      }
    );
  }
}

// -----------------------------------------------------------------------------
// ADVANCED CHART PAGE: Deferred Rendering & GPU Throttling fixes lag
// -----------------------------------------------------------------------------
class ChartPage extends StatefulWidget {
  final WorkoutState appState;
  final String exerciseName;
  final String globalUnitPreference; 

  const ChartPage({
    super.key,
    required this.appState,
    required this.exerciseName,
    required this.globalUnitPreference,
  });

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> {
  final ValueNotifier<bool> _animateChartNotifier = ValueNotifier(false);
  final GlobalKey _shareCardKey = GlobalKey();
  Timer? _navTimer;
  Timer? _chartAnimTimer;

  bool _show1RM = false;
  String _timeFilter = 'ALL'; 
  
  bool _isNavigating = true; 

  @override
  void initState() {
    super.initState();
    _navTimer = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() => _isNavigating = false);
      _chartAnimTimer = Timer(const Duration(milliseconds: 50), () {
        if (mounted) _animateChartNotifier.value = true;
      });
    });
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _chartAnimTimer?.cancel();
    _animateChartNotifier.dispose();
    super.dispose();
  }

  Future<void> _captureAndShare() async {
    HapticFeedback.mediumImpact();
    try {
      final RenderRepaintBoundary? boundary =
          _shareCardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final capturedImage = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await capturedImage.toByteData(format: ImageByteFormat.png);
      capturedImage.dispose();
      if (byteData == null) return;

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final directory = await getTemporaryDirectory();
      final File imageFile = await File('${directory.path}/share_pr.png').create();
      await imageFile.writeAsBytes(pngBytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(imageFile.path)],
          text: 'Check out my progress on ${widget.exerciseName}! 💪',
        ),
      );
    } catch (e) {
      debugPrint("Error sharing: $e");
    }
  }

  double _getCalculatedWeight(WeightRecord r) {
    bool targetIsKg = widget.globalUnitPreference == 'kg';
    double normW = r.weight;
    
    if (r.unit == 'kg' && !targetIsKg) normW = r.weight * 2.20462;
    if (r.unit == 'lbs' && targetIsKg) normW = r.weight / 2.20462;

    if (_show1RM && r.reps > 1) {
      return normW * (1 + (r.reps / 30.0)); 
    }
    return normW;
  }

  List<WeightRecord> _getFilteredRecords(List<WeightRecord> allRecords) {
    if (_timeFilter == 'ALL') return allRecords;
    
    DateTime now = DateTime.now();
    DateTime cutoff;
    
    if (_timeFilter == '1M') {
      cutoff = DateTime(now.year, now.month - 1, now.day);
    } else if (_timeFilter == '3M') {
      cutoff = DateTime(now.year, now.month - 3, now.day);
    } else if (_timeFilter == '6M') {
      cutoff = DateTime(now.year, now.month - 6, now.day);
    } else {
      cutoff = DateTime(now.year, 1, 1); 
    } 

    return allRecords.where((r) => r.date.isAfter(cutoff)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, child) {
        
        List<WeightRecord> rawRecords = widget.appState.exerciseProgress[widget.exerciseName] ?? [];
        if (rawRecords.isEmpty && !_isNavigating) {
          WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Navigator.pop(context); });
          return const Scaffold(backgroundColor: Colors.black, body: Center(child: CircularProgressIndicator()));
        }

        List<WeightRecord> currentRecords = _getFilteredRecords(rawRecords);

        double explicitMinY = 0, explicitMaxY = 100;
        List<FlSpot> finalChartSpots = [];
        List<FlSpot> startingSpots = [];

        if (currentRecords.isNotEmpty && !_isNavigating) {
          double minWeight = _getCalculatedWeight(currentRecords.first);
          double maxWeight = minWeight;
          
          for (var r in currentRecords) {
            double val = _getCalculatedWeight(r);
            if (val < minWeight) minWeight = val;
            if (val > maxWeight) maxWeight = val;
          }

          if (minWeight == maxWeight) {
            explicitMinY = (minWeight - 20) < 0 ? 0 : (minWeight - 20);
            explicitMaxY = maxWeight + 20;
          } else {
            double padding = (maxWeight - minWeight) * 0.15;
            explicitMinY = (minWeight - padding) < 0 ? 0 : (minWeight - padding);
            explicitMaxY = maxWeight + padding;
          }

          if (currentRecords.length == 1) {
            finalChartSpots = [
              FlSpot(0, _getCalculatedWeight(currentRecords.first)),
              FlSpot(1, _getCalculatedWeight(currentRecords.first)), 
            ];
          } else {
            finalChartSpots = currentRecords.asMap().entries.map((e) => FlSpot(e.key.toDouble(), _getCalculatedWeight(e.value))).toList();
          }
          startingSpots = finalChartSpots.map((spot) => FlSpot(spot.x, explicitMinY)).toList();
        }

        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;

        final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';
        final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
        final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
        final Color subTextColor = isPremiumBlack ? (isDark ? Colors.grey : Colors.grey.shade600) : scheme.onSurfaceVariant;
        final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF1C1C1E) : Colors.white) : scheme.surfaceContainer;
        
        final Color chartLineColor = !isPremiumBlack ? scheme.primary : textColor;
        final Color tooltipBgColor = useMaterialYou ? scheme.inverseSurface : (isDark ? Colors.white : Colors.black);
        final Color tooltipTextColor = useMaterialYou ? scheme.onInverseSurface : (isDark ? Colors.black : Colors.white);

        final double topPadding = MediaQuery.of(context).padding.top + 90.0;
        final List<String> monthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

        return Scaffold(
          backgroundColor: bgColor,
          body: Stack(
            children: [
              Positioned.fill(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.only(top: topPadding, left: 20, right: 20, bottom: 40),
                  
                  // THE FIX: Instantly renders a blank placeholder until navigation finishes, dropping CPU load!
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _isNavigating 
                      ? const SizedBox(height: 500) 
                      : Column(
                          key: const ValueKey('loadedContent'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RepaintBoundary(
                              key: _shareCardKey,
                              child: Container(
                                padding: const EdgeInsets.all(25),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: !isDark && !useMaterialYou ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(widget.exerciseName, style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold)),
                                        BouncingWidget(
                                          pressedScale: 0.92,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() => _show1RM = !_show1RM);
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 220),
                                            curve: Curves.easeOutCubic,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: _show1RM
                                                  ? chartLineColor
                                                  : (!isPremiumBlack
                                                      ? scheme.surfaceContainerHighest
                                                      : (isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade200)),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: AnimatedDefaultTextStyle(
                                              duration: const Duration(milliseconds: 200),
                                              style: TextStyle(
                                                color: _show1RM
                                                    ? (!isPremiumBlack ? scheme.onPrimary : (isDark ? Colors.black : Colors.white))
                                                    : subTextColor,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              child: const Text('Est. 1RM'),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 15),

                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: ['1M', '3M', '6M', 'YTD', 'ALL'].map((filter) {
                                        final bool isSel = _timeFilter == filter;
                                        return BouncingWidget(
                                          pressedScale: 0.92,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() => _timeFilter = filter);
                                          },
                                          child: AnimatedScale(
                                            scale: isSel ? 1.05 : 1.0,
                                            duration: const Duration(milliseconds: 200),
                                            curve: Curves.easeOutBack,
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 200),
                                              curve: Curves.easeOutCubic,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: isSel
                                                    ? chartLineColor.withValues(alpha: 0.14)
                                                    : Colors.transparent,
                                                borderRadius: BorderRadius.circular(14),
                                              ),
                                              child: AnimatedDefaultTextStyle(
                                                duration: const Duration(milliseconds: 180),
                                                style: TextStyle(
                                                  color: isSel ? textColor : subTextColor,
                                                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                                  fontSize: 13,
                                                ),
                                                child: Text(filter),
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 30),

                                    currentRecords.isEmpty 
                                      ? SizedBox(height: 250, child: Center(child: Text('No records in this time range', style: TextStyle(color: subTextColor))))
                                      : SizedBox(
                                          height: 250,
                                          width: double.infinity,
                                          child: ValueListenableBuilder<bool>(
                                            valueListenable: _animateChartNotifier,
                                            builder: (context, animate, child) {
                                              return RepaintBoundary(
                                                child: LineChart(
                                                  LineChartData(
                                                    minY: explicitMinY, 
                                                    maxY: explicitMaxY,
                                                    gridData: const FlGridData(show: false), 
                                                    titlesData: const FlTitlesData(show: false),
                                                    borderData: FlBorderData(show: false),
                                                    lineTouchData: LineTouchData(
                                                      touchTooltipData: LineTouchTooltipData(
                                                        getTooltipColor: (touchedSpot) => tooltipBgColor,
                                                        getTooltipItems: (touchedSpots) {
                                                          return touchedSpots.map((spot) {
                                                            int index = spot.x.toInt();
                                                            WeightRecord originalRecord = currentRecords[index];
                                                            
                                                            String lbl = _show1RM 
                                                              ? '${_getCalculatedWeight(originalRecord).toStringAsFixed(1)} ${widget.globalUnitPreference}'
                                                              : '${originalRecord.weight} ${originalRecord.unit} x ${originalRecord.reps}';
                                                            
                                                            return LineTooltipItem(lbl, TextStyle(color: tooltipTextColor, fontWeight: FontWeight.bold));
                                                          }).toList();
                                                        },
                                                      ),
                                                    ),
                                                    lineBarsData: [
                                                      LineChartBarData(
                                                        spots: animate ? finalChartSpots : startingSpots,
                                                        isCurved: true, 
                                                        curveSmoothness: 0.2,
                                                        color: chartLineColor, 
                                                        barWidth: 4,
                                                        isStrokeCapRound: true,
                                                        // THE FIX: GPU Throttling! Turns off memory-heavy dots automatically if you log > 30 records
                                                        dotData: FlDotData(
                                                          show: currentRecords.length <= 30,
                                                          getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                                                            radius: 4, color: chartLineColor, strokeWidth: 2, strokeColor: cardColor,
                                                          ),
                                                        ),
                                                        belowBarData: BarAreaData(show: true, color: chartLineColor.withValues(alpha: 0.1)),
                                                      )
                                                    ],
                                                  ),
                                                  duration: const Duration(milliseconds: 1200), 
                                                  curve: Curves.easeOutCubic, 
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 35),
                            Text('Log History', style: TextStyle(color: useMaterialYou ? scheme.onSurfaceVariant : Colors.grey.shade500, fontSize: 16)),
                            const SizedBox(height: 15),

                            Column(
                              children: rawRecords.reversed.map((record) {
                                String dateStr = "${monthNames[record.date.month - 1]} ${record.date.day}, ${record.date.year}";
                                return _AnimatedLogItem(
                                  key: ObjectKey(record), 
                                  record: record,
                                  dateStr: dateStr,
                                  cardColor: cardColor,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                  isDark: isDark,
                                  useMaterialYou: useMaterialYou,
                                  onDelete: () => widget.appState.deleteWeightRecord(widget.exerciseName, record),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                  ),
                ),
              ),

              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AppFrostedSurface(
                  enabled: widget.appState.frostedBlurEnabled,
                  intensity: widget.appState.blurIntensity,
                  baseColor: bgColor.withValues(alpha: 0.94),
                  isDark: isDark,
                  border: widget.appState.frostedBlurEnabled
                      ? Border(
                          bottom: BorderSide(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
                            width: 0.6,
                          ),
                        )
                      : null,
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 10,
                    left: 20,
                    right: 20,
                    bottom: 15,
                  ),
                  child: Row(
                      children: [
                        BouncingWidget(
                          onTap: () => Navigator.pop(context),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF1C1C1E) : Colors.white),
                            child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Text(
                            'Progress',
                            style: TextStyle(color: textColor, fontSize: 26, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        BouncingWidget(
                          onTap: _captureAndShare,
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: (!useMaterialYou && widget.appState.themePresetId == 'default_black') ? (isDark ? const Color(0xFF1C1C1E) : Colors.grey.shade200) : scheme.primaryContainer,
                            child: Icon(Icons.ios_share_rounded, color: (!useMaterialYou && widget.appState.themePresetId == 'default_black') ? textColor : scheme.onPrimaryContainer, size: 18),
                          ),
                        ),
                      ],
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

class _AnimatedLogItem extends StatefulWidget {
  final WeightRecord record;
  final String dateStr;
  final Color cardColor;
  final Color textColor;
  final Color subTextColor;
  final bool isDark;
  final bool useMaterialYou;
  final VoidCallback onDelete;

  const _AnimatedLogItem({
    super.key,
    required this.record,
    required this.dateStr,
    required this.cardColor,
    required this.textColor,
    required this.subTextColor,
    required this.isDark,
    required this.useMaterialYou,
    required this.onDelete,
  });

  @override
  State<_AnimatedLogItem> createState() => _AnimatedLogItemState();
}

class _AnimatedLogItemState extends State<_AnimatedLogItem> {
  bool _isDeleting = false;

  void _handleDelete() async {
    HapticFeedback.mediumImpact();
    setState(() => _isDeleting = true);
    await Future.delayed(const Duration(milliseconds: 250));
    if (mounted) widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOutCubic,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _isDeleting ? 0.0 : 1.0,
        child: _isDeleting 
          ? const SizedBox(width: double.infinity, height: 0) 
          : Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: widget.cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: !widget.isDark && !widget.useMaterialYou 
                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8)] 
                  : [],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${widget.record.weight} ${widget.record.unit} × ${widget.record.reps}', style: TextStyle(color: widget.textColor, fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(widget.dateStr, style: TextStyle(color: widget.subTextColor, fontSize: 13)),
                    ],
                  ),
                  BouncingWidget(
                    onTap: _handleDelete,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: widget.isDark ? Colors.redAccent.withValues(alpha: 0.15) : Colors.red.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}
