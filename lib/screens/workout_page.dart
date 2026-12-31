import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart'; 
import '../state/workout_state.dart';
import '../models/workout_models.dart';
import '../data/exercise_database.dart';
import '../data/rest_timer_service.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/high_craft_transitions.dart';
import '../widgets/live_pulse_dot.dart';

class WorkoutPage extends StatefulWidget {
  final WorkoutState appState;
  final String dayId;

  const WorkoutPage({super.key, required this.appState, required this.dayId});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> with WidgetsBindingObserver {
  String? _selectedWorkoutId;
  Offset _menuPosition = Offset.zero;
  final GlobalKey _plusButtonKey = GlobalKey();
  OverlayEntry? _addMenuOverlayEntry;

  Timer? _restTimer;
  StreamSubscription<RestTimerSnapshot>? _restEventsSub;
  final ValueNotifier<int> _restSecondsNotifier = ValueNotifier<int>(0);
  int _totalRestSeconds = 60;
  bool _isResting = false;
  int _restBumpTick = 0;
  int _resetSpinTurns = 0;
  bool _isAddMenuOpen = false;
  int _completionBurstCount = 0;

  // Session tracking
  Timer? _sessionTimer;
  final ValueNotifier<Duration> _sessionElapsedNotifier =
      ValueNotifier<Duration>(Duration.zero);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadRestTime();
    _startSessionTimerIfActive();
    _restEventsSub = RestTimerService.events.listen(_handleNativeRestSnapshot);
    _syncActiveRestState();
  }

  void _loadRestTime() async {
    final prefs = await SharedPreferences.getInstance();
    final int saved = prefs.getInt('workout_timer_duration') ?? 60;
    if (mounted && saved != _totalRestSeconds) {
      setState(() {
        _totalRestSeconds = saved;
      });
    }
  }

  Future<void> _syncActiveRestState() async {
    final snapshot = await RestTimerService.getActiveState();
    if (!mounted || snapshot == null) return;
    _handleNativeRestSnapshot(snapshot);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncActiveRestState();
    }
  }

  void _handleNativeRestSnapshot(RestTimerSnapshot snapshot) {
    if (!mounted) return;
    if (!snapshot.isResting || snapshot.remainingSeconds <= 0) {
      if (_isResting) {
        _restTimer?.cancel();
        _restTimer = null;
        _restSecondsNotifier.value = 0;
        setState(() => _isResting = false);
        if (snapshot.completed) {
          HapticFeedback.heavyImpact();
        }
      }
      return;
    }

    // Native RestTimerService ticks authoritatively on Android; only rebuild
    // whole page on active-state transition, never every 1-second tick.
    _restSecondsNotifier.value = snapshot.remainingSeconds;
    if (!_isResting) {
      setState(() => _isResting = true);
    }
  }

  void _startSessionTimerIfActive() {
    _sessionTimer?.cancel();
    _sessionTimer = null;
    if (widget.appState.activeSession != null && 
        widget.appState.activeSession!.dayId == widget.dayId) {
      _sessionElapsedNotifier.value = widget.appState.activeSession!.duration;
      _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && widget.appState.activeSession != null) {
          _sessionElapsedNotifier.value = widget.appState.activeSession!.duration;
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restEventsSub?.cancel();
    _closeAddMenu();
    _restTimer?.cancel();
    _sessionTimer?.cancel();
    _restSecondsNotifier.dispose();
    _sessionElapsedNotifier.dispose();
    super.dispose();
  }

  void _startRestTimer({String exerciseName = '', String dayName = ''}) {
    _restTimer?.cancel();
    _restTimer = null;
    final int duration = _totalRestSeconds > 0 ? _totalRestSeconds : 60;
    _restSecondsNotifier.value = duration;
    if (!_isResting) {
      setState(() => _isResting = true);
    }

    if (Platform.isAndroid) {
      final int progressColorArgb =
          widget.appState.resolveLiveIndicatorColor(context).toARGB32();
      RestTimerService.startRest(
        durationSeconds: duration,
        exerciseName: exerciseName,
        dayId: widget.dayId,
        dayName: dayName,
        progressColorArgb: progressColorArgb,
      ).then((started) {
        // Fallback to local Dart countdown if platform service could not start
        if (!started && mounted && _isResting && _restTimer == null) {
          _startLocalRestTimer();
        }
      }).catchError((_) {
        if (mounted && _isResting && _restTimer == null) {
          _startLocalRestTimer();
        }
      });
    } else {
      _startLocalRestTimer();
    }
  }

  void _startLocalRestTimer() {
    _restTimer?.cancel();
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restSecondsNotifier.value > 0) {
        if (mounted) {
          _restSecondsNotifier.value--;
        }
      } else {
        _stopRestTimer(notifyPlatform: true);
        HapticFeedback.heavyImpact();
      }
    });
  }

  void _addRestSeconds(int delta) {
    HapticFeedback.lightImpact();
    _restSecondsNotifier.value += delta;
    RestTimerService.addSeconds(delta);
    if (mounted) {
      setState(() => _restBumpTick++);
    }
  }

  void _stopRestTimer({bool notifyPlatform = true}) {
    _restTimer?.cancel();
    _restTimer = null;
    if (notifyPlatform) {
      RestTimerService.stopRest();
    }
    if (mounted && _isResting) {
      setState(() => _isResting = false);
    }
  }

  void _closeAddMenu() {
    // THE FIX: Strict mounted check strictly prevents overlay memory leaks on rapid navigation
    if (_addMenuOverlayEntry != null && _addMenuOverlayEntry!.mounted) {
      _addMenuOverlayEntry!.remove();
    }
    _addMenuOverlayEntry = null;
    if (mounted && _isAddMenuOpen) {
      setState(() => _isAddMenuOpen = false);
    } else {
      _isAddMenuOpen = false;
    }
  }

  void _closeMenu() {
    if (_selectedWorkoutId != null) {
      setState(() => _selectedWorkoutId = null);
    }
    _closeAddMenu(); 
  }

  void _openMenu(String id, Offset position) {
    setState(() {
      _selectedWorkoutId = id;
      _menuPosition = position;
    });
  }

  void _toggleSession() {
    if (widget.appState.activeSession != null && 
        widget.appState.activeSession!.dayId == widget.dayId) {
      // End session
      widget.appState.endSession();
      _sessionTimer?.cancel();
      _sessionTimer = null;
      HapticFeedback.mediumImpact();
    } else {
      // Start session
      _sessionTimer?.cancel();
      widget.appState.startSession(widget.dayId);
      _sessionElapsedNotifier.value = Duration.zero;
      _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && widget.appState.activeSession != null) {
          _sessionElapsedNotifier.value = widget.appState.activeSession!.duration;
        }
      });
      HapticFeedback.mediumImpact();
    }
    setState(() {});
  }

  void _shareWorkout(WorkoutDay day) {
    if (day.workouts.isEmpty) {
      SharePlus.instance.share(
        ShareParams(text: "I'm getting ready for my ${day.name} workout!"),
      );
      return;
    }
    String shareText = '🏋️‍♂️ ${day.name}\n\n';
    for (var item in day.workouts) {
      if (item.isDivider) {
        shareText += item.name.isNotEmpty ? '\n━━━ ${item.name} ━━━\n' : '\n━━━━━━━━━━━━━━━━\n';
      } else {
        shareText += '${item.isCompleted ? '✅' : '⚪'} ${item.name} - ${item.displayReps}\n';
      }
    }
    SharePlus.instance.share(ShareParams(text: shareText.trim()));
  }

  void _showScheduleDialog(
    BuildContext context,
    bool isDark,
    bool useMaterialYou,
    ColorScheme scheme,
    Color dialogBg,
    Color textColor, {
    BuildContext? anchorContext,
  }) {
    final dayMatches = widget.appState.days.where((d) => d.id == widget.dayId);
    if (dayMatches.isEmpty) return;
    final day = dayMatches.first;
    List<int> selectedDays = List<int>.from(day.scheduledDays);
    
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final Color hintColor = useMaterialYou ? scheme.onSurfaceVariant : Colors.grey;
            const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
            final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';
            
            return AlertDialog(
              backgroundColor: dialogBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: PopupStaggerItem(
                index: 0,
                child: Text('Weekly Schedule', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PopupStaggerItem(
                    index: 1,
                    child: Text('Assign ${day.name} to days:', style: TextStyle(color: hintColor, fontSize: 14)),
                  ),
                  const SizedBox(height: 16),
                  PopupStaggerItem(
                    index: 2,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(7, (index) {
                        int weekday = index + 1; // 1=Mon, 7=Sun
                        bool isSelected = selectedDays.contains(weekday);
                        final Color chipBg = isSelected 
                          ? (!isPremiumBlack ? scheme.primary : textColor) 
                          : (!isPremiumBlack ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF252529) : const Color(0xFFEBEBF0)));
                        final Color chipText = isSelected 
                          ? (!isPremiumBlack ? scheme.onPrimary : (isDark ? Colors.black : Colors.white)) 
                          : textColor;
                        
                        return BouncingWidget(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setDialogState(() {
                              if (isSelected) {
                                selectedDays.remove(weekday);
                              } else {
                                selectedDays.add(weekday);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: chipBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(weekdays[index], style: TextStyle(color: chipText, fontWeight: FontWeight.w600, fontSize: 14)),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
              actions: [
                BouncingWidget(
                  onTap: () => Navigator.pop(dialogContext),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text('Cancel', style: TextStyle(color: hintColor, fontWeight: FontWeight.w600)),
                  ),
                ),
                BouncingWidget(
                  onTap: () {
                    widget.appState.setScheduledDays(widget.dayId, selectedDays);
                    Navigator.pop(dialogContext);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text('Save', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showExerciseDatabasePicker(BuildContext context, bool isDark, bool useMaterialYou, ColorScheme scheme, Color dialogBg, Color textColor, {
    required Function(String name) onPicked,
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (bottomContext) => _ExerciseDatabasePickerDialog(
        isDark: isDark,
        useMaterialYou: useMaterialYou,
        scheme: scheme,
        textColor: textColor,
        onPicked: onPicked,
        categoryIconBuilder: _getCategoryIcon,
      ),
    );
  }

  Widget _buildCategoryChip(String label, String? category, String? selected, Color textColor, Color chipBg, bool useMaterialYou, ColorScheme scheme, bool isDark, Function(String?) onTap) {
    bool isSelected = selected == category;
    return BouncingWidget(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap(category);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? ((!useMaterialYou && widget.appState.themePresetId == 'default_black') ? textColor : scheme.primary)
              : chipBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: TextStyle(
          color: isSelected
              ? ((!useMaterialYou && widget.appState.themePresetId == 'default_black') ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary)
              : textColor.withValues(alpha: 0.7),
          fontSize: 13, fontWeight: FontWeight.w600,
        )),
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Chest': return Icons.expand;
      case 'Back': return Icons.airline_seat_flat;
      case 'Shoulders': return Icons.accessibility_new;
      case 'Arms': return Icons.fitness_center;
      case 'Legs': return Icons.directions_walk;
      case 'Core': return Icons.circle_outlined;
      case 'Full Body': return Icons.sports_gymnastics;
      default: return Icons.fitness_center;
    }
  }

  void _showAddWorkoutDialog(BuildContext context, bool isDark, bool useMaterialYou, ColorScheme scheme, Color dialogBg, Color textColor) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: _plusButtonKey.currentContext,
      builder: (_) => _WorkoutFormDialog(
        title: 'Add Exercise',
        nameHint: 'e.g., Bench Press',
        confirmLabel: 'Add',
        initialSets: '3',
        initialReps: '10',
        dialogBg: dialogBg,
        textColor: textColor,
        hintColor: useMaterialYou ? scheme.onSurfaceVariant : Colors.grey,
        underlineColor: useMaterialYou ? scheme.outline : Colors.grey.shade600,
        onPickExercise: (btnCtx, onPicked) {
          _showExerciseDatabasePicker(
            context,
            isDark,
            useMaterialYou,
            scheme,
            dialogBg,
            textColor,
            onPicked: onPicked,
            anchorContext: btnCtx,
          );
        },
        onSave: (name, sets, reps, rpe) {
          if (name.isNotEmpty) {
            widget.appState.addWorkout(
              widget.dayId,
              name,
              sets: sets ?? 3,
              reps: reps ?? 10,
              rpe: rpe,
            );
          }
        },
      ),
    );
  }

  void _showEditDialog(BuildContext context, WorkoutItem item, bool isDark, bool useMaterialYou, ColorScheme scheme, Color dialogBg, Color textColor) {
    showAnchoredGeneralDialog(
      context: context,
      builder: (_) => _WorkoutFormDialog(
        title: item.isDivider ? 'Edit Divider Text' : 'Edit Exercise',
        nameHint: item.isDivider ? 'Optional text' : 'Name',
        confirmLabel: 'Save',
        initialName: item.name,
        initialSets: item.sets.toString(),
        initialReps: item.reps.toString(),
        initialRpe: item.rpe ?? '',
        isDivider: item.isDivider,
        dialogBg: dialogBg,
        textColor: textColor,
        hintColor: useMaterialYou ? scheme.onSurfaceVariant : Colors.grey,
        underlineColor: useMaterialYou ? scheme.outline : Colors.grey.shade600,
        onSave: (name, sets, reps, rpe) {
          if (item.isDivider || name.isNotEmpty) {
            widget.appState.renameWorkout(
              widget.dayId,
              item.id,
              name,
              newSets: sets,
              newReps: reps,
              newRpe: rpe,
            );
          }
        },
      ),
    );
  }

  void _showAddMenu(bool isDark, bool useMaterialYou, ColorScheme scheme, Color textColor) {
    if (_addMenuOverlayEntry != null) {
      _closeAddMenu();
      return;
    }

    final RenderBox? renderBox = _plusButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    if (mounted) {
      setState(() => _isAddMenuOpen = true);
    }
    
    final position = renderBox.localToGlobal(Offset.zero);

    final Color menuBg = useMaterialYou ? scheme.surfaceContainer : (isDark ? const Color(0xFF1C1C1E) : Colors.white);
    final Color dividerColor = useMaterialYou ? scheme.outlineVariant : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.1));
    final Color dialogBg = useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF121212) : Colors.white);

    _addMenuOverlayEntry = OverlayEntry(
      builder: (context) {
        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _closeAddMenu,
                  onPanStart: (_) => _closeAddMenu(),
                  child: Container(color: Colors.transparent),
                ),
              ),
              Positioned(
                top: position.dy + 50,
                right: 20,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 230),
                  curve: const Cubic(0.20, 1.12, 0.36, 1.0),
                  builder: (context, value, child) {
                    if (value >= 0.995) return child!;
                    return Transform.scale(
                      scale: 0.78 + (0.22 * value),
                      alignment: Alignment.topRight,
                      child: child,
                    );
                  },
                  child: AppFrostedSurface(
                    enabled: widget.appState.frostedBlurEnabled,
                    intensity: widget.appState.blurIntensity,
                    baseColor: menuBg,
                    isDark: isDark,
                    width: 200,
                    borderRadius: BorderRadius.circular(16),
                    border: widget.appState.frostedBlurEnabled
                        ? Border.all(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                            width: 0.7,
                          )
                        : null,
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15), blurRadius: 20, offset: const Offset(0, 10))],
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BouncingWidget(
                          onTap: () {
                            _closeAddMenu();
                            if (!mounted) return;
                            _showAddWorkoutDialog(this.context, isDark, useMaterialYou, scheme, dialogBg, textColor);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            child: Row(
                              children: [
                                Icon(Icons.fitness_center, color: textColor, size: 20),
                                const SizedBox(width: 12),
                                Text('Add Workout', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                        ),
                        Divider(height: 1, color: dividerColor, indent: 16, endIndent: 16),
                        BouncingWidget(
                          onTap: () { 
                            _closeAddMenu(); 
                            widget.appState.addDivider(widget.dayId); 
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            child: Row(
                              children: [
                                Icon(Icons.remove, color: textColor, size: 20),
                                const SizedBox(width: 12),
                                Text('Add Divider', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    Overlay.of(context).insert(_addMenuOverlayEntry!);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, child) {
        
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;

        final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
        final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
        final Color dialogBg = isPremiumBlack ? (isDark ? const Color(0xFF121212) : Colors.white) : scheme.surfaceContainerHigh;
        final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF1C1C1E) : Colors.white) : scheme.surfaceContainerHigh;
        final Color primaryColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
        final Color invertedColor = isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;

        final day = widget.appState.days.firstWhere((d) => d.id == widget.dayId, orElse: () => WorkoutDay(id: '', name: 'Error', workouts: []));
        final bool hasCompleted = widget.appState.hasCompletedWorkouts(widget.dayId);
        
        // Session state
        final bool hasActiveSession = widget.appState.activeSession != null && widget.appState.activeSession!.dayId == widget.dayId;
        final String scheduleLabel = widget.appState.getScheduleLabel(day);
        
        final int titleLength = day.name.length;
        final double extraPadding = titleLength > 30 ? 80.0 : (titleLength > 15 ? 40.0 : 0.0);
        final double schedulePadding = scheduleLabel.isNotEmpty || hasActiveSession ? 30.0 : 0.0;
        final double topPadding = MediaQuery.of(context).padding.top + 129.0 + extraPadding + schedulePadding;

        return Scaffold(
          backgroundColor: bgColor,
          body: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: GestureDetector(
                    onTap: _closeMenu,
                    onPanStart: (_) => _closeMenu(),
                    behavior: HitTestBehavior.translucent,
                    child: ReorderableListView.builder(
                    padding: EdgeInsets.only(top: topPadding, bottom: 100, left: 20, right: 20),
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    cacheExtent: 500,
                    buildDefaultDragHandles: false,
                    clipBehavior: Clip.none, 
                    proxyDecorator: (Widget child, int index, Animation<double> animation) {
                      return Material(type: MaterialType.transparency, elevation: 0, color: Colors.transparent, child: child);
                    },
                    itemCount: day.workouts.length,
                    onReorder: (oldIndex, newIndex) {
                      _closeMenu();
                      widget.appState.reorderWorkouts(widget.dayId, oldIndex, newIndex);
                    },
                    itemBuilder: (context, index) {
                      final item = day.workouts[index];
                      return _WorkoutRow(
                        key: ValueKey(item.id),
                        item: item,
                        index: index,
                        isSelected: _selectedWorkoutId == item.id,
                        isDark: isDark,
                        useMaterialYou: useMaterialYou,
                        scheme: scheme,
                        textColor: textColor,
                        onToggleComplete: () {
                          _closeMenu();
                          if (!item.isDivider) {
                            bool wasCompleted = item.isCompleted;
                            widget.appState.toggleWorkoutCompletion(widget.dayId, item.id);
                            
                            if (!wasCompleted) {
                              HapticFeedback.lightImpact();
                              final bool allDone = day.workouts
                                  .where((w) => !w.isDivider)
                                  .every((w) => w.isCompleted);
                              if (allDone &&
                                  day.workouts.any((w) => !w.isDivider)) {
                                setState(() => _completionBurstCount++);
                                CraftToast.show(
                                  context,
                                  message: '${day.name} completed!',
                                  accentColor: primaryColor,
                                  bottomOffset: 128.0,
                                );
                              }
                              _startRestTimer(
                                exerciseName: item.name,
                                dayName: day.name,
                              );
                            } else {
                              if (_isResting) _stopRestTimer();
                            }
                          }
                        },
                        onOpenMenu: (pos) => _openMenu(item.id, pos),
                        onCloseMenu: _closeMenu,
                      );
                    },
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
                    bottom: 20,
                  ),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                BouncingWidget(
                                  onTap: () {
                                    _closeAddMenu();
                                    Navigator.pop(context);
                                  },
                                  child: CircleAvatar(radius: 20, backgroundColor: cardColor, child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18)),
                                ),
                                SizedBox(
                                  width: 196, 
                                  height: 40,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    alignment: Alignment.centerRight,
                                    children: [
                                      AnimatedPositioned(
                                        duration: const Duration(milliseconds: 400),
                                        curve: Curves.easeOutBack,
                                        right: hasCompleted ? 156.0 : 104.0, 
                                        child: IgnorePointer(
                                          ignoring: !hasCompleted,
                                          child: AnimatedOpacity(
                                            duration: const Duration(milliseconds: 250),
                                            opacity: hasCompleted ? 1.0 : 0.0, 
                                            child: BouncingWidget(
                                              onTap: () {
                                                setState(() => _resetSpinTurns++);
                                                widget.appState.resetCompletedWorkouts(widget.dayId);
                                                if (_isResting) {
                                                  _stopRestTimer();
                                                }
                                              },
                                              child: CircleAvatar(
                                                radius: 20,
                                                backgroundColor: cardColor,
                                                child: AnimatedRotation(
                                                  turns: _resetSpinTurns.toDouble(),
                                                  duration: const Duration(milliseconds: 420),
                                                  curve: Curves.easeOutBack,
                                                  child: Icon(Icons.refresh, color: textColor, size: 22),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 104.0,
                                        child: Builder(
                                          builder: (calBtnCtx) {
                                            return BouncingWidget(
                                              pressedScale: 0.80,
                                              releaseOvershoot: 1.14,
                                              onTap: () => _showScheduleDialog(
                                                context,
                                                isDark,
                                                useMaterialYou,
                                                scheme,
                                                dialogBg,
                                                textColor,
                                                anchorContext: calBtnCtx,
                                              ),
                                              child: CircleAvatar(radius: 20, backgroundColor: cardColor, child: Icon(Icons.calendar_today, color: textColor, size: 18)),
                                            );
                                          },
                                        ),
                                      ),
                                      Positioned(
                                        right: 52.0,
                                        child: BouncingWidget(
                                          pressedScale: 0.80,
                                          releaseOvershoot: 1.14,
                                          onTap: () => _shareWorkout(day),
                                          child: CircleAvatar(radius: 20, backgroundColor: cardColor, child: Icon(Icons.ios_share, color: textColor, size: 20)),
                                        ),
                                      ),
                                      Positioned(
                                        right: 0.0,
                                        child: BouncingWidget(
                                          key: _plusButtonKey, 
                                          pressedScale: 0.80,
                                          releaseOvershoot: 1.15,
                                          onTap: () => _showAddMenu(isDark, useMaterialYou, scheme, textColor),
                                          child: CircleAvatar(
                                            radius: 20,
                                            backgroundColor: cardColor,
                                            child: AnimatedRotation(
                                              turns: _isAddMenuOpen ? 0.125 : 0.0,
                                              duration: const Duration(milliseconds: 220),
                                              curve: Curves.easeOutBack,
                                              child: Icon(Icons.add, color: textColor, size: 22),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              ],
                            ),
                            const SizedBox(height: 25),
                            
                            Text(
                              day.name, 
                              maxLines: 3, 
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor, 
                                fontSize: 34, 
                                fontWeight: FontWeight.bold,
                                height: 1.15, 
                              ),
                            ),

                            // Schedule label + Session controls
                            if (scheduleLabel.isNotEmpty || hasActiveSession) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  if (scheduleLabel.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: primaryColor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.calendar_today, color: primaryColor, size: 12),
                                          const SizedBox(width: 5),
                                          Text(scheduleLabel, style: TextStyle(color: primaryColor, fontSize: 12, fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                  const Spacer(),
                                  CraftParticleBurst(
                                    burstCount: _completionBurstCount,
                                    accentColor: primaryColor,
                                    radius: 36,
                                    child: BouncingWidget(
                                      pressedScale: 0.94,
                                      onTap: _toggleSession,
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 220),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: hasActiveSession ? Colors.redAccent.withValues(alpha: 0.2) : primaryColor.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (hasActiveSession) ...[
                                              LivePulseDot(
                                                color: widget.appState.resolveLiveIndicatorColor(context),
                                                size: 7,
                                              ),
                                              const SizedBox(width: 6),
                                            ],
                                            CraftStateSwap(
                                              child: Icon(
                                                hasActiveSession ? Icons.stop_rounded : Icons.play_arrow_rounded,
                                                key: ValueKey('session_ico_$hasActiveSession'),
                                                color: hasActiveSession ? Colors.redAccent : primaryColor,
                                                size: 16,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            hasActiveSession
                                                ? ValueListenableBuilder<Duration>(
                                                    valueListenable: _sessionElapsedNotifier,
                                                    builder: (context, elapsed, _) {
                                                      return CraftShimmerSweep(
                                                        active: true,
                                                        baseColor: Colors.redAccent,
                                                        highlightColor: Colors.white,
                                                        child: Text(
                                                          'End ${_formatDuration(elapsed)}',
                                                          style: const TextStyle(
                                                            color: Colors.redAccent,
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.bold,
                                                            fontFeatures: [FontFeature.tabularFigures()],
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  )
                                                : CraftStateSwap(
                                                    alignment: Alignment.centerLeft,
                                                    child: Text(
                                                      'Start Session',
                                                      key: const ValueKey('session_start_lbl'),
                                                      style: TextStyle(
                                                        color: primaryColor,
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.bold,
                                                        fontFeatures: const [FontFeature.tabularFigures()],
                                                      ),
                                                    ),
                                                  ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                ),
              ),

              // THE FIX: Changed the anchor to pop up perfectly from the bottom of the screen!
              AnimatedPositioned(
                bottom: _isResting ? MediaQuery.paddingOf(context).bottom + 30 : -150,
                left: 15,
                right: 15,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                child: AppFrostedSurface(
                  enabled: _isResting && widget.appState.frostedBlurEnabled,
                  intensity: widget.appState.blurIntensity,
                  baseColor: useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF141414) : Colors.white),
                  isDark: isDark,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  borderRadius: BorderRadius.circular(50),
                  border: widget.appState.frostedBlurEnabled
                      ? Border.all(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.14 : 0.08),
                          width: 0.7,
                        )
                      : null,
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 15, offset: const Offset(0, 8))],
                  child: Row(
                    children: [
                      BouncingWidget(
                        onTap: _stopRestTimer,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: Color(0xFFB74B4B), 
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.stop_rounded, color: Colors.white, size: 28),
                        ),
                      ),
                      const SizedBox(width: 14),
                      
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                LivePulseDot(
                                  color: widget.appState.resolveLiveIndicatorColor(context),
                                  size: 6,
                                  isAnimating: _isResting,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'ACTIVE REST',
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            ValueListenableBuilder<int>(
                              valueListenable: _restSecondsNotifier,
                              builder: (context, remaining, _) {
                                final String formatted =
                                    '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}';
                                final double ratio = _totalRestSeconds > 0
                                    ? (remaining / _totalRestSeconds).clamp(0.0, 1.0)
                                    : 0.0;
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 220),
                                      switchInCurve: Curves.easeOutBack,
                                      switchOutCurve: Curves.easeInCubic,
                                      transitionBuilder: (child, anim) => ScaleTransition(
                                        scale: Tween<double>(begin: 0.90, end: 1.0).animate(anim),
                                        child: FadeTransition(opacity: anim, child: child),
                                      ),
                                      child: Text(
                                        formatted,
                                        key: ValueKey('rest_time_bump_$_restBumpTick'),
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(99),
                                      child: Container(
                                        height: 3,
                                        width: double.infinity,
                                        color: textColor.withValues(alpha: 0.12),
                                        alignment: Alignment.centerLeft,
                                        child: AnimatedFractionallySizedBox(
                                          duration: const Duration(milliseconds: 350),
                                          curve: Curves.easeOutCubic,
                                          widthFactor: ratio,
                                          child: Container(
                                            color: primaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      BouncingWidget(
                        pressedScale: 0.82,
                        releaseOvershoot: 1.14,
                        onTap: () => _addRestSeconds(15),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            '+15s',
                            style: TextStyle(
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),

                      BouncingWidget(
                        pressedScale: 0.78,
                        releaseOvershoot: 1.15,
                        onTap: _stopRestTimer,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: invertedColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.skip_next_rounded, color: primaryColor, size: 26), 
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              if (_selectedWorkoutId != null) ...[
                Builder(builder: (context) {
                  final matches = day.workouts.where((w) => w.id == _selectedWorkoutId);
                  if (matches.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  final w = matches.first;
                  
                  String? highestDisplay;
                  if (!w.isDivider && w.name.trim().isNotEmpty) {
                    String cleanName = w.name.trim();
                    cleanName = cleanName[0].toUpperCase() + cleanName.substring(1).toLowerCase();
                    
                    List<WeightRecord> records = widget.appState.exerciseProgress[cleanName] ?? [];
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
                      highestDisplay = "${highest.weight} ${highest.unit}";
                    }
                  }

                  return _CustomFloatingMenu(
                    position: _menuPosition,
                    isDivider: w.isDivider,
                    dividerHasText: w.name.isNotEmpty, 
                    isDark: isDark,
                    useMaterialYou: useMaterialYou,
                    frostedEnabled: widget.appState.frostedBlurEnabled,
                    blurIntensity: widget.appState.blurIntensity,
                    scheme: scheme,
                    textColor: textColor,
                    highestWeight: highestDisplay, 
                    onEdit: () {
                      _closeMenu();
                      _showEditDialog(context, w, isDark, useMaterialYou, scheme, dialogBg, textColor);
                    },
                    onRemove: () {
                      widget.appState.deleteWorkout(widget.dayId, _selectedWorkoutId!);
                      _closeMenu();
                    },
                  );
                })
              ],
            ],
          ),
        );
      },
    );
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

class _WorkoutRow extends StatefulWidget {
  final WorkoutItem item;
  final int index;
  final bool isSelected;
  final bool isDark;
  final bool useMaterialYou;
  final ColorScheme scheme;
  final Color textColor;
  final VoidCallback onToggleComplete;
  final Function(Offset) onOpenMenu;
  final VoidCallback onCloseMenu;

  const _WorkoutRow({
    super.key,
    required this.item,
    required this.index,
    required this.isSelected,
    required this.isDark,
    required this.useMaterialYou,
    required this.scheme,
    required this.textColor,
    required this.onToggleComplete,
    required this.onOpenMenu,
    required this.onCloseMenu,
  });

  @override
  State<_WorkoutRow> createState() => _WorkoutRowState();
}

class _WorkoutRowState extends State<_WorkoutRow> {
  bool _isPressed = false;
  Timer? _menuTimer;
  Offset _tapPosition = Offset.zero;
  DateTime _downTime = DateTime.now();

  @override
  void dispose() {
    _menuTimer?.cancel();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    widget.onCloseMenu(); 
    _tapPosition = event.position; 
    _downTime = DateTime.now();
    setState(() => _isPressed = true);
    
    _menuTimer?.cancel();
    _menuTimer = Timer(const Duration(milliseconds: 300), () {
      if (_isPressed) {
        setState(() => _isPressed = false);
        widget.onOpenMenu(_tapPosition);
      }
    });
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if ((event.position - _tapPosition).distance > 10) {
      _menuTimer?.cancel();
      if (_isPressed) setState(() => _isPressed = false);
      if (widget.isSelected) widget.onCloseMenu();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    _menuTimer?.cancel();
    if (_isPressed) setState(() => _isPressed = false);
    
    final duration = DateTime.now().difference(_downTime).inMilliseconds;
    if (duration < 300 && (event.position - _tapPosition).distance < 10) {
      widget.onToggleComplete();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _menuTimer?.cancel();
    if (_isPressed) setState(() => _isPressed = false);
    widget.onCloseMenu(); 
  }

  @override
  Widget build(BuildContext context) {
    final double baseScale = _isPressed ? 0.965 : (widget.isSelected ? 1.03 : 1.0);
    final Color rowHighlightBase = widget.useMaterialYou
        ? widget.scheme.primary
        : (widget.isDark ? Colors.white : Colors.black);

    return RepaintBoundary(
      child: ReorderableDelayedDragStartListener(
        index: widget.index,
        child: Listener(
          onPointerDown: _handlePointerDown,
          onPointerMove: _handlePointerMove,
          onPointerUp: _handlePointerUp,
          onPointerCancel: _handlePointerCancel,
          behavior: HitTestBehavior.opaque,
          child: AnimatedScale(
            scale: baseScale,
            duration: Duration(milliseconds: _isPressed ? 90 : 190),
            curve: _isPressed ? Curves.easeOutCubic : Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(vertical: 18.0, horizontal: 8.0),
              decoration: BoxDecoration(
                color: _isPressed
                    ? rowHighlightBase.withValues(alpha: 0.08)
                    : (widget.item.isCompleted && !widget.item.isDivider
                        ? rowHighlightBase.withValues(alpha: 0.04)
                        : Colors.transparent),
                borderRadius: BorderRadius.circular(14),
              ),
              child: widget.item.isDivider
                  ? _buildDividerUI()
                  : _buildWorkoutUI(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWorkoutUI() {
    final Color itemColor = widget.item.isCompleted
        ? (widget.useMaterialYou
            ? widget.scheme.onSurfaceVariant.withValues(alpha: 0.6)
            : Colors.grey)
        : widget.textColor;

    final Color lineStrikeColor = widget.useMaterialYou
        ? widget.scheme.outlineVariant
        : (widget.isDark ? const Color(0xFF3A3A3C) : Colors.grey.shade400);

    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                widget.item.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: itemColor, fontSize: 20),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              widget.item.displayReps,
              style: TextStyle(
                color: itemColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: widget.item.isCompleted ? 1.0 : 0.0),
              duration: const Duration(milliseconds: 340),
              curve: Curves.easeOutQuart,
              builder: (context, progress, child) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress.clamp(0.0, 1.0),
                    child: child,
                  ),
                );
              },
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: lineStrikeColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDividerUI() {
    Color divColor = widget.useMaterialYou ? widget.scheme.outlineVariant : (widget.isDark ? Colors.white24 : Colors.black26);
    Color divTextColor = widget.useMaterialYou ? widget.scheme.onSurfaceVariant : Colors.grey;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(child: Divider(color: divColor, thickness: 1)),
          if (widget.item.name.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(widget.item.name, style: TextStyle(color: divTextColor, fontSize: 13, fontWeight: FontWeight.bold)),
            ),
            Expanded(child: Divider(color: divColor, thickness: 1)),
          ]
        ],
      ),
    );
  }
}

class _CustomFloatingMenu extends StatelessWidget {
  final Offset position;
  final bool isDivider;
  final bool dividerHasText;
  final bool isDark;
  final bool useMaterialYou;
  final bool frostedEnabled;
  final double blurIntensity;
  final ColorScheme scheme;
  final Color textColor;
  final String? highestWeight; 
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const _CustomFloatingMenu({
    required this.position,
    required this.isDivider,
    required this.dividerHasText,
    required this.isDark,
    required this.useMaterialYou,
    this.frostedEnabled = false,
    this.blurIntensity = 0.55,
    required this.scheme,
    required this.textColor,
    this.highestWeight,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    
    double menuHeight = highestWeight != null ? 180.0 : 115.0;
    
    double topPos = (position.dy - menuHeight - 15).clamp(50.0, MediaQuery.of(context).size.height - menuHeight);
    double leftPos = (position.dx - 100).clamp(15.0, screenWidth - 215.0);

    final String renameText = isDivider ? (dividerHasText ? 'Rename' : 'Add text') : 'Rename';
    
    final Color menuBg = useMaterialYou ? scheme.surfaceContainer : (isDark ? const Color(0xFF1C1C1E) : Colors.white);
    final Color dividerColor = useMaterialYou ? scheme.outlineVariant : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.1));

    return Positioned(
      top: topPos,
      left: leftPos,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 230),
        curve: const Cubic(0.20, 1.12, 0.36, 1.0),
        builder: (context, value, child) {
          if (value >= 0.995) return child!;
          return Transform.scale(
            scale: 0.78 + (0.22 * value),
            alignment: Alignment.bottomCenter,
            child: child,
          );
        },
        child: AppFrostedSurface(
          enabled: frostedEnabled,
          intensity: blurIntensity,
          baseColor: menuBg,
          isDark: isDark,
          width: 200,
          borderRadius: BorderRadius.circular(18),
          border: frostedEnabled
              ? Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                  width: 0.7,
                )
              : null,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15), blurRadius: 20, offset: const Offset(0, 10))],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              
              if (highestWeight != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: const BoxDecoration(
                    color: Colors.transparent, 
                    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.emoji_events, color: textColor.withValues(alpha: 0.6), size: 20),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('All-Time High', style: TextStyle(color: textColor.withValues(alpha: 0.5), fontSize: 12, fontWeight: FontWeight.w600)),
                            Text(highestWeight!, style: TextStyle(color: textColor.withValues(alpha: 0.8), fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: dividerColor),
              ],
              
              _buildMenuItem(Icons.edit_outlined, renameText, textColor, onEdit),
              Divider(height: 1, color: dividerColor),
              _buildMenuItem(Icons.delete_outline, 'Remove', Colors.redAccent, onRemove),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String title, Color color, VoidCallback onTap) {
    return BouncingWidget(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 14),
            Text(title, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _WorkoutFormDialog extends StatefulWidget {
  final String title;
  final String nameHint;
  final String confirmLabel;
  final String initialName;
  final String initialSets;
  final String initialReps;
  final String initialRpe;
  final bool isDivider;
  final Color dialogBg;
  final Color textColor;
  final Color hintColor;
  final Color underlineColor;
  final void Function(BuildContext btnCtx, ValueChanged<String> onPicked)? onPickExercise;
  final void Function(String name, int? sets, int? reps, String? rpe) onSave;

  const _WorkoutFormDialog({
    required this.title,
    required this.nameHint,
    required this.confirmLabel,
    this.initialName = '',
    this.initialSets = '3',
    this.initialReps = '10',
    this.initialRpe = '',
    this.isDivider = false,
    required this.dialogBg,
    required this.textColor,
    required this.hintColor,
    required this.underlineColor,
    this.onPickExercise,
    required this.onSave,
  });

  @override
  State<_WorkoutFormDialog> createState() => _WorkoutFormDialogState();
}

class _WorkoutFormDialogState extends State<_WorkoutFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _setsController;
  late final TextEditingController _repsController;
  late final TextEditingController _rpeController;
  late final CraftErrorShakeController _nameShakeController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName)
      ..selection = TextSelection.collapsed(offset: widget.initialName.length);
    _setsController = TextEditingController(text: widget.initialSets)
      ..selection = TextSelection.collapsed(offset: widget.initialSets.length);
    _repsController = TextEditingController(text: widget.initialReps)
      ..selection = TextSelection.collapsed(offset: widget.initialReps.length);
    _rpeController = TextEditingController(text: widget.initialRpe)
      ..selection = TextSelection.collapsed(offset: widget.initialRpe.length);
    _nameShakeController = CraftErrorShakeController();
  }

  @override
  void dispose() {
    _nameShakeController.dispose();
    _nameController.dispose();
    _setsController.dispose();
    _repsController.dispose();
    _rpeController.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String hint, {
    TextInputType? keyboardType,
    bool showClear = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      style: TextStyle(color: widget.textColor),
      cursorColor: widget.textColor,
      autofocus: controller == _nameController,
      selectAllOnFocus: false,
      keyboardType: keyboardType,
      onChanged: onChanged,
      inputFormatters: keyboardType == TextInputType.number
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: widget.hintColor),
        suffixIcon: showClear
            ? CraftClearButton(
                controller: controller,
                iconColor: widget.hintColor,
                onCleared: () => onChanged?.call(''),
              )
            : null,
        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.underlineColor)),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.textColor)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: PopupStaggerItem(
        index: 0,
        child: Text(widget.title, style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold)),
      ),
      content: PopupStaggerItem(
        index: 1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: CraftErrorShake(
                    controller: _nameShakeController,
                    child: _field(
                      _nameController,
                      widget.nameHint,
                      showClear: true,
                      onChanged: (_) => _nameShakeController.clearError(),
                    ),
                  ),
                ),
                if (widget.onPickExercise != null) ...[
                  const SizedBox(width: 8),
                  Builder(
                    builder: (searchBtnCtx) => BouncingWidget(
                      onTap: () => widget.onPickExercise!(
                        searchBtnCtx,
                        (picked) => _nameController.value = TextEditingValue(
                          text: picked,
                          selection: TextSelection.collapsed(offset: picked.length),
                        ),
                      ),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: widget.textColor.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.search, color: widget.textColor, size: 20),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (!widget.isDivider) ...[
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(child: _field(_setsController, 'Sets', keyboardType: TextInputType.number)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text('×', style: TextStyle(color: widget.textColor, fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(child: _field(_repsController, 'Reps', keyboardType: TextInputType.number)),
                  const SizedBox(width: 15),
                  Expanded(child: _field(_rpeController, 'RPE')),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        BouncingWidget(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text('Cancel', style: TextStyle(color: widget.hintColor, fontWeight: FontWeight.w600)),
          ),
        ),
        BouncingWidget(
          onTap: () {
            final String name = _nameController.text.trim();
            if (!widget.isDivider && name.isEmpty) {
              _nameShakeController.shake('Enter an exercise name');
              return;
            }
            FocusManager.instance.primaryFocus?.unfocus();
            final String rpeRaw = _rpeController.text.trim();
            widget.onSave(
              name,
              int.tryParse(_setsController.text.trim()),
              int.tryParse(_repsController.text.trim()),
              rpeRaw.isNotEmpty ? rpeRaw : null,
            );
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(widget.confirmLabel, style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
}

/// Owns its [TextEditingController] so disposal runs in [State.dispose] after the
/// dialog exit animation completes instead of prematurely when Navigator.pop resolves.
class _ExerciseDatabasePickerDialog extends StatefulWidget {
  final bool isDark;
  final bool useMaterialYou;
  final ColorScheme scheme;
  final Color textColor;
  final Function(String name) onPicked;
  final IconData Function(String category) categoryIconBuilder;

  const _ExerciseDatabasePickerDialog({
    required this.isDark,
    required this.useMaterialYou,
    required this.scheme,
    required this.textColor,
    required this.onPicked,
    required this.categoryIconBuilder,
  });

  @override
  State<_ExerciseDatabasePickerDialog> createState() =>
      _ExerciseDatabasePickerDialogState();
}

class _ExerciseDatabasePickerDialogState
    extends State<_ExerciseDatabasePickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildChip(String label, String? category, Color chipBg) {
    final bool isSelected = _selectedCategory == category;
    return BouncingWidget(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _selectedCategory = category;
          if (category != null) {
            _searchQuery = '';
            _searchController.clear();
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (widget.useMaterialYou
                  ? widget.scheme.primary
                  : (widget.isDark ? Colors.white : Colors.black))
              : chipBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected
                  ? (widget.useMaterialYou
                      ? widget.scheme.onPrimary
                      : (widget.isDark ? Colors.black : Colors.white))
                  : widget.textColor,
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<ExerciseInfo> filtered = _selectedCategory != null
        ? getExercisesByCategory(_selectedCategory!)
        : searchExercises(_searchQuery);
    final Size screenSize = MediaQuery.sizeOf(context);
    final Color sheetBg = widget.useMaterialYou
        ? widget.scheme.surfaceContainerHigh
        : (widget.isDark ? const Color(0xFF1C1C1E) : Colors.white);
    final Color chipBg = widget.useMaterialYou
        ? widget.scheme.surfaceContainerHighest
        : (widget.isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.black.withValues(alpha: 0.05));
    final Color hintColor =
        widget.useMaterialYou ? widget.scheme.onSurfaceVariant : Colors.grey;

    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: screenSize.width * 0.92,
          height: screenSize.height * 0.72,
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PopupStaggerItem(
                      index: 0,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Exercise Database',
                              style: TextStyle(
                                color: widget.textColor,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          BouncingWidget(
                            onTap: () => Navigator.pop(context),
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: chipBg,
                              child: Icon(Icons.close_rounded,
                                  color: widget.textColor, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    PopupStaggerItem(
                      index: 1,
                      child: TextField(
                        controller: _searchController,
                        style: TextStyle(color: widget.textColor),
                        cursorColor: widget.textColor,
                        onChanged: (v) => setState(() {
                          _searchQuery = v;
                          _selectedCategory = null;
                        }),
                        decoration: InputDecoration(
                          hintText: 'Search exercises...',
                          hintStyle: TextStyle(color: hintColor),
                          prefixIcon: Icon(Icons.search, color: hintColor),
                          suffixIcon: CraftClearButton(
                            controller: _searchController,
                            iconColor: hintColor,
                            onCleared: () => setState(() {
                              _searchQuery = '';
                              _selectedCategory = null;
                            }),
                          ),
                          filled: true,
                          fillColor: chipBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PopupStaggerItem(
                      index: 2,
                      child: SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _buildChip('All', null, chipBg),
                            ...getExerciseCategories()
                                .map((cat) => _buildChip(cat, cat, chipBg)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final exercise = filtered[index];
                    return BouncingWidget(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(context);
                        widget.onPicked(exercise.name);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: chipBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  widget.categoryIconBuilder(exercise.category),
                                  color: widget.textColor.withValues(alpha: 0.7),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    exercise.name,
                                    style: TextStyle(
                                      color: widget.textColor,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color:
                                        widget.textColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    exercise.category,
                                    style: TextStyle(
                                      color:
                                          widget.textColor.withValues(alpha: 0.7),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              exercise.muscleGroups,
                              style: TextStyle(color: hintColor, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
