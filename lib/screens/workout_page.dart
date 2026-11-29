import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart'; 
import '../state/workout_state.dart';
import '../models/workout_models.dart';
import '../data/exercise_database.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/bouncing_widget.dart';

class WorkoutPage extends StatefulWidget {
  final WorkoutState appState;
  final String dayId;

  const WorkoutPage({super.key, required this.appState, required this.dayId});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  String? _selectedWorkoutId;
  Offset _menuPosition = Offset.zero;
  final GlobalKey _plusButtonKey = GlobalKey();
  OverlayEntry? _addMenuOverlayEntry;

  Timer? _restTimer;
  int _restSecondsRemaining = 0;
  int _totalRestSeconds = 60;
  bool _isResting = false;

  // Session tracking
  Timer? _sessionTimer;
  Duration _sessionElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _loadRestTime();
    _startSessionTimerIfActive();
  }

  void _loadRestTime() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _totalRestSeconds = prefs.getInt('workout_timer_duration') ?? 60;
      });
    }
  }

  void _startSessionTimerIfActive() {
    if (widget.appState.activeSession != null && 
        widget.appState.activeSession!.dayId == widget.dayId) {
      _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {
            _sessionElapsed = widget.appState.activeSession!.duration;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _closeAddMenu();
    _restTimer?.cancel();
    _sessionTimer?.cancel();
    super.dispose();
  }

  void _startRestTimer() {
    _restTimer?.cancel();
    setState(() {
      _restSecondsRemaining = _totalRestSeconds;
      _isResting = true;
    });
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restSecondsRemaining > 0) {
        setState(() => _restSecondsRemaining--);
      } else {
        _stopRestTimer();
        HapticFeedback.heavyImpact(); 
      }
    });
  }

  void _stopRestTimer() {
    _restTimer?.cancel();
    if (mounted) {
      setState(() => _isResting = false);
    }
  }

  void _closeAddMenu() {
    // THE FIX: Strict mounted check strictly prevents overlay memory leaks on rapid navigation
    if (_addMenuOverlayEntry != null && _addMenuOverlayEntry!.mounted) {
      _addMenuOverlayEntry!.remove();
    }
    _addMenuOverlayEntry = null;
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
      widget.appState.startSession(widget.dayId);
      _sessionElapsed = Duration.zero;
      _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && widget.appState.activeSession != null) {
          setState(() {
            _sessionElapsed = widget.appState.activeSession!.duration;
          });
        }
      });
      HapticFeedback.mediumImpact();
    }
    setState(() {});
  }

  void _shareWorkout(WorkoutDay day) {
    if (day.workouts.isEmpty) {
      Share.share("I'm getting ready for my ${day.name} workout!");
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
    Share.share(shareText.trim());
  }

  void _safeCloseDialog(BuildContext dialogContext, VoidCallback action) {
    FocusManager.instance.primaryFocus?.unfocus();
    action();
    Future.delayed(const Duration(milliseconds: 100), () {
      if (dialogContext.mounted) Navigator.pop(dialogContext);
    });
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
    final day = widget.appState.days.firstWhere((d) => d.id == widget.dayId);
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
    String searchQuery = '';
    String? selectedCategory;
    
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (bottomContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            List<ExerciseInfo> filtered = selectedCategory != null 
              ? getExercisesByCategory(selectedCategory!)
              : searchExercises(searchQuery);
            
            final Color sheetBg = useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF1C1C1E) : Colors.white);
            final Color chipBg = useMaterialYou ? scheme.surfaceContainerHighest : (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.05));
            final Color hintColor = useMaterialYou ? scheme.onSurfaceVariant : Colors.grey;

            return Center(
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  width: MediaQuery.of(context).size.width * 0.92,
                  height: MediaQuery.of(context).size.height * 0.72,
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
                                    child: Text('Exercise Database', style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold)),
                                  ),
                                  BouncingWidget(
                                    onTap: () => Navigator.pop(bottomContext),
                                    child: CircleAvatar(
                                      radius: 18,
                                      backgroundColor: chipBg,
                                      child: Icon(Icons.close_rounded, color: textColor, size: 18),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            PopupStaggerItem(
                              index: 1,
                              child: TextField(
                                style: TextStyle(color: textColor),
                                cursorColor: textColor,
                                onChanged: (v) => setSheetState(() {
                                  searchQuery = v;
                                  selectedCategory = null;
                                }),
                                decoration: InputDecoration(
                                  hintText: 'Search exercises...',
                                  hintStyle: TextStyle(color: hintColor),
                                  prefixIcon: Icon(Icons.search, color: hintColor),
                                  filled: true,
                                  fillColor: chipBg,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                                    _buildCategoryChip('All', null, selectedCategory, textColor, chipBg, useMaterialYou, scheme, isDark, (cat) => setSheetState(() => selectedCategory = cat)),
                                    ...getExerciseCategories().map((cat) =>
                                      _buildCategoryChip(cat, cat, selectedCategory, textColor, chipBg, useMaterialYou, scheme, isDark, (c) => setSheetState(() { selectedCategory = c; searchQuery = ''; })),
                                    ),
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
                                Navigator.pop(bottomContext);
                                onPicked(exercise.name);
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
                                        Icon(_getCategoryIcon(exercise.category), color: textColor.withValues(alpha: 0.7), size: 20),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(exercise.name, style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: textColor.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(exercise.category, style: TextStyle(color: textColor.withValues(alpha: 0.7), fontSize: 11, fontWeight: FontWeight.w600)),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(exercise.muscleGroups, style: TextStyle(color: hintColor, fontSize: 13)),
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
          },
        );
      },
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
    final TextEditingController nameController = TextEditingController();
    final TextEditingController setsController = TextEditingController(text: '3');
    final TextEditingController repsController = TextEditingController(text: '10');
    final TextEditingController rpeController = TextEditingController(); 
    
    final Color hintColor = useMaterialYou ? scheme.onSurfaceVariant : Colors.grey;
    final Color underlineColor = useMaterialYou ? scheme.outline : Colors.grey.shade600;

    showAnchoredGeneralDialog(
      context: context,
      anchorContext: _plusButtonKey.currentContext,
      builder: (dialogContext) { 
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent, 
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Text('Add Exercise', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          ),
          content: PopupStaggerItem(
            index: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildThemedTextField(controller: nameController, hint: 'e.g., Bench Press', textColor: textColor, hintColor: hintColor, underlineColor: underlineColor),
                    ),
                    const SizedBox(width: 8),
                    Builder(
                      builder: (searchBtnCtx) {
                        return BouncingWidget(
                          onTap: () {
                            _showExerciseDatabasePicker(
                              this.context,
                              isDark,
                              useMaterialYou,
                              scheme,
                              dialogBg,
                              textColor,
                              onPicked: (name) => nameController.text = name,
                              anchorContext: searchBtnCtx,
                            );
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: textColor.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.search, color: textColor, size: 20),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: _buildThemedTextField(
                        controller: setsController, 
                        hint: 'Sets', 
                        textColor: textColor, 
                        hintColor: hintColor, 
                        underlineColor: underlineColor,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('×', style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                    Expanded(
                      child: _buildThemedTextField(
                        controller: repsController, 
                        hint: 'Reps', 
                        textColor: textColor, 
                        hintColor: hintColor, 
                        underlineColor: underlineColor,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: _buildThemedTextField(controller: rpeController, hint: 'RPE', textColor: textColor, hintColor: hintColor, underlineColor: underlineColor),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => _safeCloseDialog(dialogContext, () {}),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Cancel', style: TextStyle(color: hintColor, fontWeight: FontWeight.w600)),
              ),
            ),
            BouncingWidget(
              onTap: () {
                _safeCloseDialog(dialogContext, () {
                  if (nameController.text.trim().isNotEmpty) {
                    int sets = int.tryParse(setsController.text.trim()) ?? 3;
                    int reps = int.tryParse(repsController.text.trim()) ?? 10;
                    String? rpe = rpeController.text.trim().isNotEmpty ? rpeController.text.trim() : null;
                    widget.appState.addWorkout(widget.dayId, nameController.text.trim(), sets: sets, reps: reps, rpe: rpe);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Add', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    ).then((_) {
      Future.delayed(const Duration(milliseconds: 400), () {
        nameController.dispose();
        setsController.dispose();
        repsController.dispose();
        rpeController.dispose();
      });
    });
  }

  void _showEditDialog(BuildContext context, WorkoutItem item, bool isDark, bool useMaterialYou, ColorScheme scheme, Color dialogBg, Color textColor) {
    final TextEditingController nameController = TextEditingController(text: item.name);
    final TextEditingController setsController = TextEditingController(text: item.sets.toString());
    final TextEditingController repsController = TextEditingController(text: item.reps.toString());
    final TextEditingController rpeController = TextEditingController(text: item.rpe ?? '');
    
    final Color hintColor = useMaterialYou ? scheme.onSurfaceVariant : Colors.grey;
    final Color underlineColor = useMaterialYou ? scheme.outline : Colors.grey.shade600;

    showAnchoredGeneralDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent, 
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Text(item.isDivider ? 'Edit Divider Text' : 'Edit Exercise', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          ),
          content: PopupStaggerItem(
            index: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildThemedTextField(controller: nameController, hint: item.isDivider ? 'Optional text' : 'Name', textColor: textColor, hintColor: hintColor, underlineColor: underlineColor),
                if (!item.isDivider) ...[
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: _buildThemedTextField(
                          controller: setsController, 
                          hint: 'Sets', 
                          textColor: textColor, 
                          hintColor: hintColor, 
                          underlineColor: underlineColor,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text('×', style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold)),
                      ),
                      Expanded(
                        child: _buildThemedTextField(
                          controller: repsController, 
                          hint: 'Reps', 
                          textColor: textColor, 
                          hintColor: hintColor, 
                          underlineColor: underlineColor,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: _buildThemedTextField(controller: rpeController, hint: 'RPE', textColor: textColor, hintColor: hintColor, underlineColor: underlineColor),
                      ),
                    ],
                  ),
                ]
              ],
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => _safeCloseDialog(dialogContext, () {}),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Cancel', style: TextStyle(color: hintColor, fontWeight: FontWeight.w600)),
              ),
            ),
            BouncingWidget(
              onTap: () {
                _safeCloseDialog(dialogContext, () {
                  if (item.isDivider || nameController.text.trim().isNotEmpty) {
                    int? sets = int.tryParse(setsController.text.trim());
                    int? reps = int.tryParse(repsController.text.trim());
                    String? rpe = rpeController.text.trim().isNotEmpty ? rpeController.text.trim() : null;
                    widget.appState.renameWorkout(widget.dayId, item.id, nameController.text.trim(), newSets: sets, newReps: reps, newRpe: rpe);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Save', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    ).then((_) {
      Future.delayed(const Duration(milliseconds: 400), () {
        nameController.dispose();
        setsController.dispose();
        repsController.dispose();
        rpeController.dispose();
      });
    });
  }

  Widget _buildThemedTextField({required TextEditingController controller, required String hint, required Color textColor, required Color hintColor, required Color underlineColor, TextInputType? keyboardType}) {
    return TextField(
      controller: controller,
      style: TextStyle(color: textColor),
      cursorColor: textColor,
      keyboardType: keyboardType,
      inputFormatters: keyboardType == TextInputType.number ? [FilteringTextInputFormatter.digitsOnly] : null,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: hintColor),
        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: underlineColor)),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: textColor)),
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
                  duration: const Duration(milliseconds: 250), 
                  curve: Curves.easeOutBack, 
                  builder: (context, value, child) {
                    return Transform.scale(
                      scale: value,
                      alignment: Alignment.topRight, 
                      child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
                    );
                  },
                  child: Container(
                    width: 200,
                    decoration: BoxDecoration(
                      color: menuBg, 
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15), blurRadius: 20, offset: const Offset(0, 10))],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () { 
                            _closeAddMenu(); 
                            _showAddWorkoutDialog(this.context, isDark, useMaterialYou, scheme, dialogBg, textColor); 
                          },
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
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
                        InkWell(
                          onTap: () { 
                            _closeAddMenu(); 
                            widget.appState.addDivider(widget.dayId); 
                          },
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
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
        final Color frostedBg = isPremiumBlack ? (isDark ? Colors.black.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.7)) : scheme.surface.withValues(alpha: 0.7);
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
        
        String timeFormatted = '${(_restSecondsRemaining ~/ 60).toString().padLeft(2, '0')}:${(_restSecondsRemaining % 60).toString().padLeft(2, '0')}';

        return Scaffold(
          backgroundColor: bgColor,
          body: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: _closeMenu,
                  onPanStart: (_) => _closeMenu(),
                  behavior: HitTestBehavior.translucent,
                  child: ReorderableListView.builder(
                    padding: EdgeInsets.only(top: topPadding, bottom: 100, left: 20, right: 20),
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), 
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
                              _startRestTimer();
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

              Positioned(
                top: 0,
                left: 0,
                right: 0,
                // THE FIX: Wrapped the expensive blur in a RepaintBoundary so the GPU doesn't recalculate it while scrolling
                child: RepaintBoundary(
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0), 
                      child: Container(
                        color: frostedBg, 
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
                                              onTap: () => widget.appState.resetCompletedWorkouts(widget.dayId),
                                              child: CircleAvatar(radius: 20, backgroundColor: cardColor, child: Icon(Icons.refresh, color: textColor, size: 22)),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 104.0,
                                        child: Builder(
                                          builder: (calBtnCtx) {
                                            return BouncingWidget(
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
                                          onTap: () => _shareWorkout(day),
                                          child: CircleAvatar(radius: 20, backgroundColor: cardColor, child: Icon(Icons.ios_share, color: textColor, size: 20)),
                                        ),
                                      ),
                                      Positioned(
                                        right: 0.0,
                                        child: BouncingWidget(
                                          key: _plusButtonKey, 
                                          onTap: () => _showAddMenu(isDark, useMaterialYou, scheme, textColor),
                                          child: CircleAvatar(radius: 20, backgroundColor: cardColor, child: Icon(Icons.add, color: textColor, size: 22)),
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
                                  BouncingWidget(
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
                                          Icon(
                                            hasActiveSession ? Icons.stop_rounded : Icons.play_arrow_rounded,
                                            color: hasActiveSession ? Colors.redAccent : primaryColor,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            hasActiveSession 
                                              ? 'End ${_formatDuration(_sessionElapsed)}'
                                              : 'Start Session',
                                            style: TextStyle(
                                              color: hasActiveSession ? Colors.redAccent : primaryColor,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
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
                  ),
                ),
              ),

              // THE FIX: Changed the anchor to pop up perfectly from the bottom of the screen!
              AnimatedPositioned(
                bottom: _isResting ? MediaQuery.of(context).padding.bottom + 30 : -150,
                left: 15,
                right: 15,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  decoration: BoxDecoration(
                    color: useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF141414) : Colors.white),
                    borderRadius: BorderRadius.circular(50),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 15, offset: const Offset(0, 8))],
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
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
                            Text(
                              'ACTIVE REST', 
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)
                            ),
                            const SizedBox(height: 2),
                            Text(
                              timeFormatted, 
                              style: TextStyle(color: textColor, fontSize: 20, fontWeight: FontWeight.bold)
                            ),
                          ],
                        ),
                      ),

                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() => _restSecondsRemaining += 15);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10.0),
                          child: Text('+15s', style: TextStyle(color: textColor.withValues(alpha: 0.7), fontWeight: FontWeight.bold, fontSize: 14)),
                        ),
                      ),
                      const SizedBox(width: 5),

                      GestureDetector(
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
                  final w = day.workouts.firstWhere((w) => w.id == _selectedWorkoutId);
                  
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

class _WorkoutRowState extends State<_WorkoutRow> with SingleTickerProviderStateMixin {
  bool _isPressed = false;
  late AnimationController _pulseController;
  Timer? _menuTimer;
  Offset _tapPosition = Offset.zero;
  DateTime _downTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  }

  @override
  void didUpdateWidget(covariant _WorkoutRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.isSelected && oldWidget.isSelected) {
      _pulseController.animateTo(0.0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _menuTimer?.cancel();
    _pulseController.dispose();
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
    final screenWidth = MediaQuery.of(context).size.width;
    double baseScale = _isPressed ? 0.96 : (widget.isSelected ? 1.04 : 1.0);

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
            duration: const Duration(milliseconds: 350), 
            curve: Curves.easeOutBack,
            child: ScaleTransition(
              scale: Tween<double>(begin: 1.0, end: 1.02).animate(_pulseController),
              alignment: Alignment.center,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 5.0),
                color: Colors.transparent, 
                child: widget.item.isDivider 
                  ? _buildDividerUI() 
                  : _buildWorkoutUI(screenWidth),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWorkoutUI(double screenWidth) {
    Color itemColor = widget.item.isCompleted 
      ? (widget.useMaterialYou ? widget.scheme.onSurfaceVariant.withValues(alpha: 0.6) : Colors.grey) 
      : widget.textColor;
      
    Color lineStrikeColor = widget.useMaterialYou ? widget.scheme.outlineVariant : (widget.isDark ? const Color(0xFF3A3A3C) : Colors.grey.shade400);
    
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(color: itemColor, fontSize: 20),
                child: Text(widget.item.name, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 12),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(color: itemColor, fontSize: 20, fontWeight: FontWeight.bold),
              child: Text(widget.item.displayReps),
            ),
          ],
        ),
        IgnorePointer( 
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutQuart,
            width: widget.item.isCompleted ? screenWidth - 50 : 0, 
            height: 2,
            decoration: BoxDecoration(
              color: lineStrikeColor, 
              borderRadius: BorderRadius.circular(2)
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
        duration: const Duration(milliseconds: 300), 
        curve: Curves.easeOutBack, 
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            alignment: Alignment.bottomCenter, 
            child: Opacity(opacity: (value * 1.5).clamp(0.0, 1.0), child: child),
          );
        },
        child: Container(
          width: 200,
          decoration: BoxDecoration(
            color: menuBg, 
            borderRadius: BorderRadius.circular(18), 
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15), blurRadius: 20, offset: const Offset(0, 10))],
          ),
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
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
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
