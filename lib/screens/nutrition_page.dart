import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/food_database.dart';
import '../data/gemini_workout_agent.dart';
import '../models/nutrition_models.dart';
import '../state/workout_state.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/body_profile_dialog.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/high_craft_transitions.dart';
import 'ai_workout_agent_sheet.dart';
import 'food_scanner_page.dart';

class NutritionPage extends StatefulWidget {
  final WorkoutState appState;
  final bool showBackButton;

  const NutritionPage({
    super.key,
    required this.appState,
    this.showBackButton = false,
  });

  @override
  State<NutritionPage> createState() => _NutritionPageState();
}

class _NutritionPageState extends State<NutritionPage> {
  late DateTime _selectedDate;

  static const Color _proteinColor = Color(0xFF3B82F6);
  static const Color _carbsColor = Color(0xFF22C55E);
  static const Color _fatColor = Color(0xFFF59E0B);
  static const Color _waterColor = Color(0xFF38BDF8);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final tomorrow = today.add(const Duration(days: 1));
    if (_isSameDay(date, today)) return 'Today';
    if (_isSameDay(date, yesterday)) return 'Yesterday';
    if (_isSameDay(date, tomorrow)) return 'Tomorrow';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}';
  }

  void _shiftDay(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: delta));
    });
  }

  void _openCalculatorSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: craftSheetAnimationStyle,
      builder: (_) => _CalorieCalculatorSheet(appState: widget.appState),
    );
  }

  void _openAddFoodSheet(MealCategory meal) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: craftSheetAnimationStyle,
      builder: (_) => _AddFoodSheet(
        appState: widget.appState,
        date: _selectedDate,
        initialMeal: meal,
      ),
    );
  }

  Future<void> _openDatePicker() async {
    HapticFeedback.selectionClick();
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 30)),
      builder: (ctx, child) {
        final Widget themed = !isPremiumBlack
            ? child!
            : Theme(
                data: Theme.of(ctx).copyWith(
                  colorScheme: isDark
                      ? const ColorScheme.dark(
                          primary: Colors.white,
                          onPrimary: Colors.black,
                          surface: Color(0xFF141416),
                          onSurface: Colors.white,
                        )
                      : const ColorScheme.light(
                          primary: Colors.black,
                          onPrimary: Colors.white,
                          surface: Colors.white,
                          onSurface: Colors.black,
                        ),
                ),
                child: child!,
              );
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.92, end: 1.0),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          builder: (_, scale, c) => Transform.scale(scale: scale, child: c),
          child: themed,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  void _openWaterTargetDialog({BuildContext? anchorContext}) {
    HapticFeedback.selectionClick();
    final int currentTarget = widget.appState.nutritionSettings.waterTargetMl;
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color fieldBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
        : scheme.surfaceContainerHighest;

    showAnchoredGeneralDialog<void>(
      context: context,
      anchorContext: anchorContext,
      builder: (dlgCtx) => CraftDialogTextController(
        initialText: currentTarget.toString(),
        builder: (ctrlCtx, controller) => StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: Text(
            'Daily Water Target',
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in const [1500, 2000, 2500, 3000, 3500, 4000])
                    BouncingWidget(
                      onTap: () {
                        setDlgState(() => controller.text = preset.toString());
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: controller.text.trim() == preset.toString()
                              ? _waterColor
                              : fieldBg,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          '${preset % 1000 == 0 ? (preset ~/ 1000) : (preset / 1000).toStringAsFixed(1)}L',
                          style: TextStyle(
                            color: controller.text.trim() == preset.toString()
                                ? Colors.black
                                : textColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('water_target_dialog_field'),
                controller: controller,
                keyboardType: TextInputType.number,
                maxLength: 5,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setDlgState(() {}),
                style: TextStyle(color: textColor, fontSize: 16),
                cursorColor: _waterColor,
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: fieldBg,
                  hintText: 'e.g., 2800',
                  hintStyle: TextStyle(color: subTextColor, fontSize: 13),
                  suffixText: 'ml',
                  suffixStyle: TextStyle(color: subTextColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            BouncingWidget(
              pressedScale: 0.94,
              onTap: () => Navigator.pop(dlgCtx),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Cancel', style: TextStyle(color: subTextColor, fontWeight: FontWeight.w500)),
              ),
            ),
            BouncingWidget(
              key: const Key('water_target_save_btn'),
              pressedScale: 0.94,
              onTap: () {
                final int? ml = int.tryParse(controller.text.trim());
                if (ml != null && ml >= 500 && ml <= 10000) {
                  widget.appState.updateNutritionSettings(
                    widget.appState.nutritionSettings.copyWith(waterTargetMl: ml),
                  );
                  CraftToast.show(context, message: 'Water target updated');
                  Navigator.pop(dlgCtx);
                }
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  'Save',
                  style: TextStyle(
                    color: _waterColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  void _openCustomWaterSheet(int currentMl, {BuildContext? anchorContext}) {
    HapticFeedback.selectionClick();
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color fieldBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
        : scheme.surfaceContainerHighest;

    showAnchoredGeneralDialog<void>(
      context: context,
      anchorContext: anchorContext,
      builder: (dlgCtx) => CraftDialogTextController(
        builder: (ctrlCtx, controller) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Add Water',
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          key: const Key('custom_water_ml_field'),
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 5,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(color: textColor, fontSize: 16),
          cursorColor: _waterColor,
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: fieldBg,
            hintText: 'Amount to add (e.g., 350)',
            hintStyle: TextStyle(color: subTextColor, fontSize: 13),
            suffixText: 'ml',
            suffixStyle: TextStyle(color: subTextColor),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          if (currentMl > 0)
            BouncingWidget(
              pressedScale: 0.94,
              onTap: () {
                widget.appState.setWaterForDate(_selectedDate, 0);
                Navigator.pop(dlgCtx);
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(
                  'Reset',
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          BouncingWidget(
            pressedScale: 0.94,
            onTap: () => Navigator.pop(dlgCtx),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Cancel', style: TextStyle(color: subTextColor, fontWeight: FontWeight.w500)),
            ),
          ),
          BouncingWidget(
            pressedScale: 0.94,
            onTap: () {
              final int? ml = int.tryParse(controller.text.trim());
              if (ml != null && ml > 0) {
                widget.appState.addWater(_selectedDate, ml);
              }
              Navigator.pop(dlgCtx);
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                'Add',
                style: TextStyle(
                  color: _waterColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _openEditEntrySheet(FoodLogEntry entry) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: craftSheetAnimationStyle,
      builder: (_) => _EditEntrySheet(
        appState: widget.appState,
        entry: entry,
      ),
    );
  }

  void _quickLogProtein(int grams, {int? calories, String? label}) {
    final int safeGrams = grams.clamp(1, 300);
    final int kcal = (calories ?? (safeGrams * 4)).clamp(0, 5000);
    widget.appState.addFoodLog(
      FoodLogEntry(
        id: 'fl_p_${DateTime.now().microsecondsSinceEpoch}',
        dateKey: CalorieCalculator.dateKey(_selectedDate),
        meal: MealCategory.snack,
        name: (label != null && label.trim().isNotEmpty)
            ? label.trim()
            : 'Protein (+${safeGrams}g)',
        servingLabel: '1 boost',
        servings: 1.0,
        calories: kcal,
        protein: safeGrams.toDouble(),
        carbs: 0.0,
        fat: 0.0,
        loggedAt: DateTime.now(),
      ),
    );
    HapticFeedback.lightImpact();
    CraftToast.show(context, message: 'Added +${safeGrams}g protein');
  }

  void _openCustomProteinSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: craftSheetAnimationStyle,
      builder: (_) => _CustomProteinSheet(
        appState: widget.appState,
        onLog: (grams, calories, label) =>
            _quickLogProtein(grams, calories: calories, label: label),
      ),
    );
  }

  String _formatNum(int value) {
    final bool neg = value < 0;
    final String digits = value.abs().toString();
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return neg ? '-$out' : out.toString();
  }

  String _goalBadgeLabel(CaloriePlan plan) {
    final goal = widget.appState.nutritionSettings.goalType;
    if (plan.isCustomTarget) return 'Custom goal';
    if (goal == NutritionGoalType.maintain || plan.dailyOffset == 0) {
      return 'Maintain';
    }
    final String sign = plan.dailyOffset > 0 ? '+' : '';
    return '${goal.label} • $sign${plan.dailyOffset} kcal';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final bool isPremiumBlack =
            !useMaterialYou && widget.appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack
            ? (isDark ? Colors.black : const Color(0xFFF6F6F8))
            : scheme.surface;
        final Color cardColor = isPremiumBlack
            ? (isDark ? const Color(0xFF141416) : Colors.white)
            : scheme.surfaceContainer;
        final Color textColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.onSurface;
        final Color subTextColor = isPremiumBlack
            ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
            : scheme.onSurfaceVariant;
        final Color hairlineColor = isPremiumBlack
            ? (isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.07))
            : scheme.outlineVariant.withValues(alpha: 0.45);
        final Color accent = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.primary;

        final CaloriePlan plan = widget.appState.computeCaloriePlan();
        final List<FoodLogEntry> dayEntries =
            widget.appState.foodLogsForDate(_selectedDate);
        final NutritionDayTotals totals =
            widget.appState.nutritionTotalsForDate(_selectedDate);
        final int burned = widget.appState.burnedCaloriesForDate(_selectedDate);

        final int remaining = plan.targetCalories - totals.calories;
        final bool isOver = remaining < 0;
        final double ringProgress = plan.targetCalories > 0
            ? (totals.calories / plan.targetCalories).clamp(0.0, 1.0)
            : 0.0;
        final Color ringColor = isOver ? const Color(0xFFEF4444) : accent;

        final double topPad = MediaQuery.paddingOf(context).top;
        final double bottomPad = MediaQuery.paddingOf(context).bottom;

        final Color invertedAccent = isPremiumBlack
            ? (isDark ? Colors.black : Colors.white)
            : scheme.onPrimary;

        return Scaffold(
          backgroundColor: bgColor,
          floatingActionButton: IgnorePointer(
            ignoring: !widget.appState.aiAgentEnabled,
            child: AnimatedScale(
              scale: widget.appState.aiAgentEnabled ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutBack,
              child: AnimatedOpacity(
                opacity: widget.appState.aiAgentEnabled ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: widget.showBackButton ? 16 : 74,
                  ),
                  child: BouncyPlusFab(
                    key: const Key('nutrition_scan_btn'),
                    backgroundColor: accent,
                    iconColor: invertedAccent,
                    icon: Icons.center_focus_strong_rounded,
                    iconSize: 27,
                    spinOnTap: false,
                    onTap: () => Navigator.push(
                      context,
                      buildSlidePageRoute(
                        builder: (_) => FoodScannerPage(
                          appState: widget.appState,
                          targetDate: _selectedDate,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          body: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad + 14, 14, 8),
                  child: Row(
                    children: [
                      if (widget.showBackButton) ...[
                        BouncingWidget(
                          onTap: () => Navigator.pop(context),
                          child: SizedBox(
                            width: 38,
                            height: 38,
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: textColor,
                              size: 19,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          'My Nutrition',
                          style: TextStyle(
                            fontFamily: 'WorkoutFont',
                            color: textColor,
                            fontSize: 30,
                            height: 1.0,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutBack,
                        transitionBuilder: (child, anim) => ScaleTransition(
                          scale: anim,
                          child: FadeTransition(opacity: anim, child: child),
                        ),
                        child: widget.appState.aiAgentEnabled
                            ? Padding(
                                key: const ValueKey('nutrition_ai_btn_on'),
                                padding: const EdgeInsets.only(right: 4),
                                child: BouncingWidget(
                                  key: const Key('nutrition_ai_btn'),
                                  onTap: () => Navigator.push(
                                    context,
                                    buildSlidePageRoute(
                                      builder: (_) => AiWorkoutAgentPage(
                                        appState: widget.appState,
                                        mode: AiAgentMode.nutrition,
                                      ),
                                    ),
                                  ),
                                  child: SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: Icon(
                                      Icons.auto_awesome_rounded,
                                      color: textColor,
                                      size: 21,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('nutrition_ai_btn_off'),
                              ),
                      ),
                      BouncingWidget(
                        key: const Key('nutrition_goal_btn'),
                        onTap: _openCalculatorSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(22),
                            border:
                                Border.all(color: hairlineColor, width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.tune_rounded,
                                color: textColor,
                                size: 15,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Goal',
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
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

              // Date switcher
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      BouncingWidget(
                        onTap: () => _shiftDay(-1),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(
                            Icons.chevron_left_rounded,
                            color: subTextColor,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      BouncingWidget(
                        key: const Key('nutrition_date_picker_btn'),
                        onTap: _openDatePicker,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(20),
                            border:
                                Border.all(color: hairlineColor, width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                color: subTextColor,
                                size: 13.5,
                              ),
                              const SizedBox(width: 7),
                              CraftStateSwap(
                                child: Text(
                                  _formatDateLabel(_selectedDate),
                                  key: ValueKey(_formatDateLabel(_selectedDate)),
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      BouncingWidget(
                        onTap: () => _shiftDay(1),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: subTextColor,
                            size: 24,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Daily summary ring & macros
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: AnimatedEntrance(
                    index: 0,
                    delay: const Duration(milliseconds: 40),
                    slideOffset: 14,
                    child: RepaintBoundary(
                    child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: hairlineColor, width: 0.8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            // Ring gauge
                            SizedBox(
                              width: 112,
                              height: 112,
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(end: ringProgress),
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutCubic,
                                builder: (context, value, _) {
                                  return CustomPaint(
                                    painter: _CalorieRingPainter(
                                      progress: value,
                                      trackColor:
                                          textColor.withValues(alpha: 0.08),
                                      fillColor: ringColor,
                                      strokeWidth: 9,
                                    ),
                                    child: Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          MicroValueSwitcher(
                                            key: const Key('nutrition_remaining_kcal'),
                                            child: Text(
                                              _formatNum(remaining.abs()),
                                              key: ValueKey('rem_${remaining.abs()}_$isOver'),
                                              style: TextStyle(
                                                color: isOver
                                                    ? const Color(0xFFEF4444)
                                                    : textColor,
                                                fontSize: 22,
                                                fontWeight: FontWeight.bold,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                          CraftStateSwap(
                                            child: Text(
                                              isOver ? 'over' : 'left',
                                              key: ValueKey('nutrition_rem_lbl_$isOver'),
                                              style: TextStyle(
                                                color: subTextColor,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 22),
                            // Goal / Food / Burned summary
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BouncingWidget(
                                    pressedScale: 0.96,
                                    releaseOvershoot: 1.0,
                                    onTap: _openCalculatorSheet,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            textColor.withValues(alpha: 0.07),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: CraftStateSwap(
                                        child: Text(
                                          _goalBadgeLabel(plan),
                                          key: ValueKey(_goalBadgeLabel(plan)),
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _StatMiniRow(
                                    label: 'Target',
                                    value: '${_formatNum(plan.targetCalories)} kcal',
                                    textColor: textColor,
                                    subTextColor: subTextColor,
                                  ),
                                  const SizedBox(height: 6),
                                  _StatMiniRow(
                                    label: 'Food',
                                    value: '${_formatNum(totals.calories)} kcal',
                                    textColor: textColor,
                                    subTextColor: subTextColor,
                                  ),
                                  if (burned > 0) ...[
                                    const SizedBox(height: 6),
                                    _StatMiniRow(
                                      label: 'Exercise',
                                      value: '${_formatNum(burned)} kcal',
                                      textColor: const Color(0xFF22C55E),
                                      subTextColor: subTextColor,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Divider(height: 1, color: hairlineColor),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _MacroBar(
                                label: 'Protein',
                                current: totals.protein,
                                target: plan.proteinGrams,
                                color: _proteinColor,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _MacroBar(
                                label: 'Carbs',
                                current: totals.carbs,
                                target: plan.carbsGrams,
                                color: _carbsColor,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _MacroBar(
                                label: 'Fat',
                                current: totals.fat,
                                target: plan.fatGrams,
                                color: _fatColor,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              ),
                            ),
                          ],
                        ),
                        if (plan.usingEstimatedProfile) ...[
                          const SizedBox(height: 14),
                          Builder(
                            builder: (profCtx) => BouncingWidget(
                              onTap: () => showBodyProfileDialog(
                                context: context,
                                appState: widget.appState,
                                anchorContext: profCtx,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.person_outline_rounded,
                                    size: 14,
                                    color: subTextColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Add weight, height & age for exact targets',
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 14)),

              // Dedicated Protein Tracker card
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: AnimatedEntrance(
                    index: 1,
                    delay: const Duration(milliseconds: 40),
                    slideOffset: 14,
                    child: RepaintBoundary(
                    child: _ProteinTrackerCard(
                    appState: widget.appState,
                    selectedDate: _selectedDate,
                    currentGrams: totals.protein,
                    targetGrams: plan.proteinGrams,
                    cardColor: cardColor,
                    textColor: textColor,
                    subTextColor: subTextColor,
                    hairlineColor: hairlineColor,
                    accentColor: _proteinColor,
                    onQuickAdd: (g) => _quickLogProtein(g),
                    onCustomAdd: _openCustomProteinSheet,
                    onEditGoal: _openCalculatorSheet,
                  ),
                  ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 12)),

              // Compact minimalist Water Tracker strip
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: AnimatedEntrance(
                    index: 2,
                    delay: const Duration(milliseconds: 40),
                    slideOffset: 14,
                    child: RepaintBoundary(
                    child: _WaterTrackerCard(
                    currentMl: widget.appState.waterMlForDate(_selectedDate),
                    targetMl: widget.appState.nutritionSettings.waterTargetMl,
                    cardColor: cardColor,
                    textColor: textColor,
                    subTextColor: subTextColor,
                    hairlineColor: hairlineColor,
                    accentColor: _waterColor,
                    onDelta: (delta) {
                      HapticFeedback.selectionClick();
                      widget.appState.addWater(_selectedDate, delta);
                    },
                    onCustom: (ctx) => _openCustomWaterSheet(
                      widget.appState.waterMlForDate(_selectedDate),
                      anchorContext: ctx,
                    ),
                    onEditGoal: (ctx) => _openWaterTargetDialog(anchorContext: ctx),
                  ),
                  ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 16)),

              // Meal sections
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad + 110),
                sliver: SliverList.separated(
                  itemCount: MealCategory.values.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final meal = MealCategory.values[index];
                    final entries =
                        dayEntries.where((e) => e.meal == meal).toList();
                    final int mealKcal =
                        entries.fold<int>(0, (sum, e) => sum + e.calories);

                    return AnimatedEntrance(
                      index: 3 + index,
                      delay: const Duration(milliseconds: 40),
                      slideOffset: 14,
                      child: Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: hairlineColor, width: 0.8),
                      ),
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        clipBehavior: Clip.hardEdge,
                        child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    meal.label,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: mealKcal > 0
                                      ? Padding(
                                          key: ValueKey('meal_kcal_${meal.id}_$mealKcal'),
                                          padding: const EdgeInsets.only(right: 6),
                                          child: Text(
                                            '${_formatNum(mealKcal)} kcal',
                                            style: TextStyle(
                                              color: subTextColor,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(key: ValueKey('meal_kcal_empty')),
                                ),
                                BouncingWidget(
                                  key: Key('add_food_${meal.id}'),
                                  onTap: () => _openAddFoodSheet(meal),
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: textColor.withValues(alpha: 0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.add_rounded,
                                      color: textColor,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (entries.isNotEmpty) ...[
                            Divider(height: 1, color: hairlineColor),
                            for (int i = 0; i < entries.length; i++) ...[
                              Dismissible(
                                key: ValueKey('food_log_${entries[i].id}'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 18),
                                  color:
                                      Colors.redAccent.withValues(alpha: 0.14),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Colors.redAccent,
                                    size: 20,
                                  ),
                                ),
                                onDismissed: (_) {
                                  HapticFeedback.lightImpact();
                                  widget.appState.deleteFoodLog(entries[i].id);
                                },
                                child: BouncingWidget(
                                  pressedScale: 0.99,
                                  releaseOvershoot: 1.0,
                                  onTap: () => _openEditEntrySheet(entries[i]),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                entries[i].name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: textColor,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${_formatServings(entries[i].servings)} × ${entries[i].servingLabel}'
                                                '  •  P ${entries[i].protein.round()}  C ${entries[i].carbs.round()}  F ${entries[i].fat.round()}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: subTextColor,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          '${entries[i].calories}',
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (i < entries.length - 1)
                                Divider(
                                  height: 1,
                                  color: hairlineColor,
                                  indent: 16,
                                  endIndent: 16,
                                ),
                            ],
                          ],
                        ],
                      ),
                      ),
                    ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _formatServings(double servings) {
  if ((servings - servings.roundToDouble()).abs() < 0.01) {
    return servings.round().toString();
  }
  return servings.toStringAsFixed(1);
}

class _StatMiniRow extends StatelessWidget {
  final String label;
  final String value;
  final Color textColor;
  final Color subTextColor;

  const _StatMiniRow({
    required this.label,
    required this.value,
    required this.textColor,
    required this.subTextColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: subTextColor, fontSize: 12.5),
          ),
        ),
        MicroValueSwitcher(
          child: Text(
            value,
            key: ValueKey('stat_${label}_$value'),
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double current;
  final int target;
  final Color color;
  final Color textColor;
  final Color subTextColor;

  const _MacroBar({
    required this.label,
    required this.current,
    required this.target,
    required this.color,
    required this.textColor,
    required this.subTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final double ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: subTextColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: ratio),
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return LinearProgressIndicator(
                value: value,
                minHeight: 5,
                backgroundColor: textColor.withValues(alpha: 0.08),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              );
            },
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${current.round()} / ${target}g',
          style: TextStyle(
            color: textColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CalorieRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color fillColor;
  final double strokeWidth;

  const _CalorieRingPainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;
    final Paint fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CalorieRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.fillColor != fillColor;
}

// ─── PROTEIN TRACKER CARD & CUSTOM PROTEIN SHEET ───

class _ProteinTrackerCard extends StatelessWidget {
  final WorkoutState appState;
  final DateTime selectedDate;
  final double currentGrams;
  final int targetGrams;
  final Color cardColor;
  final Color textColor;
  final Color subTextColor;
  final Color hairlineColor;
  final Color accentColor;
  final ValueChanged<int> onQuickAdd;
  final VoidCallback onCustomAdd;
  final VoidCallback onEditGoal;

  const _ProteinTrackerCard({
    required this.appState,
    required this.selectedDate,
    required this.currentGrams,
    required this.targetGrams,
    required this.cardColor,
    required this.textColor,
    required this.subTextColor,
    required this.hairlineColor,
    required this.accentColor,
    required this.onQuickAdd,
    required this.onCustomAdd,
    required this.onEditGoal,
  });

  static const List<String> _weekdayInitials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final int current = currentGrams.round();
    final int remaining = targetGrams - current;
    final bool hitGoal = targetGrams > 0 && current >= targetGrams;
    final double ratio =
        targetGrams > 0 ? (currentGrams / targetGrams).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: hairlineColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Protein',
                style: TextStyle(
                  color: textColor,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              BouncingWidget(
                pressedScale: 0.96,
                releaseOvershoot: 1.0,
                onTap: onEditGoal,
                child: CraftStateSwap(
                  key: const Key('protein_remaining_label'),
                  child: Text(
                    hitGoal ? 'Goal hit' : '${remaining}g left',
                    key: ValueKey('prot_rem_${hitGoal}_$remaining'),
                    style: TextStyle(
                      color: hitGoal ? const Color(0xFF22C55E) : subTextColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              MicroValueSwitcher(
                key: const Key('protein_current_grams'),
                child: Text(
                  '$current',
                  key: ValueKey('prot_val_$current'),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/ ${targetGrams}g',
                style: TextStyle(
                  color: subTextColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              // Compact 7-day protein history mini bars
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (i) {
                  final DateTime day =
                      selectedDate.subtract(Duration(days: 6 - i));
                  final double dayP =
                      appState.nutritionTotalsForDate(day).protein;
                  final double barRatio = targetGrams > 0
                      ? (dayP / targetGrams).clamp(0.0, 1.0)
                      : 0.0;
                  final bool met = targetGrams > 0 && dayP >= targetGrams;
                  final bool isSelected = i == 6;
                  return Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 22,
                          alignment: Alignment.bottomCenter,
                          decoration: BoxDecoration(
                            color: textColor.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: FractionallySizedBox(
                            heightFactor: barRatio > 0 ? math.max(0.16, barRatio) : 0.0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: met
                                    ? const Color(0xFF22C55E)
                                    : accentColor.withValues(
                                        alpha: isSelected ? 1.0 : 0.55,
                                      ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _weekdayInitials[day.weekday - 1],
                          style: TextStyle(
                            color: isSelected ? textColor : subTextColor,
                            fontSize: 9.5,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: ratio),
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  backgroundColor: textColor.withValues(alpha: 0.08),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    hitGoal ? const Color(0xFF22C55E) : accentColor,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final grams in const [10, 25, 40]) ...[
                Expanded(
                  child: BouncingWidget(
                    key: Key('quick_protein_${grams}g'),
                    onTap: () => onQuickAdd(grams),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: textColor.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: Text(
                          '+${grams}g',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: BouncingWidget(
                  key: const Key('quick_protein_custom'),
                  onTap: onCustomAdd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Center(
                      child: Text(
                        'Custom',
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WaterTrackerCard extends StatelessWidget {
  final int currentMl;
  final int targetMl;
  final Color cardColor;
  final Color textColor;
  final Color subTextColor;
  final Color hairlineColor;
  final Color accentColor;
  final ValueChanged<int> onDelta;
  final ValueChanged<BuildContext> onCustom;
  final ValueChanged<BuildContext> onEditGoal;

  const _WaterTrackerCard({
    required this.currentMl,
    required this.targetMl,
    required this.cardColor,
    required this.textColor,
    required this.subTextColor,
    required this.hairlineColor,
    required this.accentColor,
    required this.onDelta,
    required this.onCustom,
    required this.onEditGoal,
  });

  String _formatMl(int ml) {
    if (ml >= 1000) {
      final double liters = ml / 1000.0;
      return '${liters == liters.roundToDouble() ? liters.toInt() : liters.toStringAsFixed(liters * 10 == (liters * 10).roundToDouble() ? 1 : 2)}L';
    }
    return '${ml}ml';
  }

  @override
  Widget build(BuildContext context) {
    final bool hitGoal = targetMl > 0 && currentMl >= targetMl;
    final double ratio =
        targetMl > 0 ? (currentMl / targetMl).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: hairlineColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.water_drop_rounded, color: accentColor, size: 15),
              const SizedBox(width: 6),
              Text(
                'Water',
                style: TextStyle(
                  color: textColor,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Builder(
                builder: (goalCtx) => BouncingWidget(
                  pressedScale: 0.96,
                  releaseOvershoot: 1.0,
                  onTap: () => onEditGoal(goalCtx),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CraftStateSwap(
                        key: const Key('water_status_label'),
                        child: Text(
                          hitGoal
                              ? '${_formatMl(currentMl)} • Goal hit'
                              : '${_formatMl(currentMl)} / ${_formatMl(targetMl)}',
                          key: ValueKey('water_lbl_${currentMl}_${targetMl}_$hitGoal'),
                          style: TextStyle(
                            color: hitGoal ? const Color(0xFF22C55E) : subTextColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_outlined,
                        size: 13,
                        color: subTextColor.withValues(alpha: 0.75),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: ratio),
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 5,
                  backgroundColor: textColor.withValues(alpha: 0.08),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    hitGoal ? const Color(0xFF22C55E) : accentColor,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              BouncingWidget(
                key: const Key('water_minus_250'),
                onTap: currentMl > 0 ? () => onDelta(-250) : null,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
                  decoration: BoxDecoration(
                    color: textColor.withValues(alpha: currentMl > 0 ? 0.06 : 0.03),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.remove_rounded,
                    size: 16,
                    color: currentMl > 0 ? textColor : subTextColor.withValues(alpha: 0.4),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              for (final ml in const [250, 500]) ...[
                Expanded(
                  child: BouncingWidget(
                    key: Key('water_plus_${ml}ml'),
                    onTap: () => onDelta(ml),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7.5),
                      decoration: BoxDecoration(
                        color: textColor.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: Text(
                          '+${ml}ml',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
              ],
              Builder(
                builder: (customCtx) => BouncingWidget(
                  key: const Key('water_custom_btn'),
                  onTap: () => onCustom(customCtx),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 13, vertical: 7.5),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      'Custom',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomProteinSheet extends StatefulWidget {
  final WorkoutState appState;
  final void Function(int grams, int calories, String label) onLog;

  const _CustomProteinSheet({
    required this.appState,
    required this.onLog,
  });

  @override
  State<_CustomProteinSheet> createState() => _CustomProteinSheetState();
}

class _CustomProteinSheetState extends State<_CustomProteinSheet> {
  final TextEditingController _nameController =
      TextEditingController(text: 'Protein Shake');
  final TextEditingController _gramsController = TextEditingController();
  final TextEditingController _kcalController = TextEditingController();
  bool _kcalManuallyEdited = false;

  @override
  void dispose() {
    _nameController.dispose();
    _gramsController.dispose();
    _kcalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color sheetBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color fieldBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
        : scheme.surfaceContainerHighest;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onAccent = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;
    final double viewInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, viewInset + bottomPad + 16),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: textColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Add Protein',
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameController,
            style: TextStyle(color: textColor, fontSize: 14.5),
            cursorColor: accent,
            decoration: InputDecoration(
              filled: true,
              fillColor: fieldBg,
              labelText: 'Label',
              labelStyle: TextStyle(color: subTextColor, fontSize: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _gramsController,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (raw) {
                    if (_kcalManuallyEdited) return;
                    final int? g = int.tryParse(raw.trim());
                    _kcalController.text =
                        (g != null && g > 0) ? (g * 4).toString() : '';
                  },
                  style: TextStyle(color: textColor, fontSize: 15),
                  cursorColor: accent,
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: fieldBg,
                    labelText: 'Protein',
                    labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                    suffixText: 'g',
                    suffixStyle: TextStyle(color: subTextColor),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _kcalController,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => _kcalManuallyEdited = true,
                  style: TextStyle(color: textColor, fontSize: 15),
                  cursorColor: accent,
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: fieldBg,
                    labelText: 'Calories',
                    labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                    suffixText: 'kcal',
                    suffixStyle: TextStyle(color: subTextColor),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          BouncingWidget(
            onTap: () {
              final int? grams = int.tryParse(_gramsController.text.trim());
              if (grams == null || grams <= 0) {
                CraftToast.show(context, message: 'Enter protein grams');
                return;
              }
              final int kcal =
                  int.tryParse(_kcalController.text.trim()) ?? (grams * 4);
              widget.onLog(grams, kcal, _nameController.text.trim());
              Navigator.pop(context);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Center(
                child: Text(
                  'Log Protein',
                  style: TextStyle(
                    color: onAccent,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── CALORIE GOAL & CALCULATOR BOTTOM SHEET ───

class _CalorieCalculatorSheet extends StatefulWidget {
  final WorkoutState appState;

  const _CalorieCalculatorSheet({required this.appState});

  @override
  State<_CalorieCalculatorSheet> createState() => _CalorieCalculatorSheetState();
}

class _CalorieCalculatorSheetState extends State<_CalorieCalculatorSheet> {
  late NutritionGoalType _goalType;
  late ActivityLevel _activityLevel;
  late double _weeklyRateKg;
  late final TextEditingController _customController;
  late final TextEditingController _customProteinController;
  late final TextEditingController _waterTargetController;

  static const List<double> _cutRatesKg = [0.25, 0.5, 0.75];
  static const List<double> _bulkRatesKg = [0.15, 0.25, 0.4];

  @override
  void initState() {
    super.initState();
    final s = widget.appState.nutritionSettings;
    _goalType = s.goalType;
    _activityLevel = s.activityLevel;
    _weeklyRateKg = s.weeklyRateKg;
    _customController = TextEditingController(
      text: s.customTargetCalories?.toString() ?? '',
    );
    _customProteinController = TextEditingController(
      text: s.customProteinGrams?.toString() ?? '',
    );
    _waterTargetController = TextEditingController(
      text: s.waterTargetMl.toString(),
    );
  }

  @override
  void dispose() {
    _customController.dispose();
    _customProteinController.dispose();
    _waterTargetController.dispose();
    super.dispose();
  }

  NutritionSettings _buildDraft() {
    final int? custom = int.tryParse(_customController.text.trim());
    final int? customProtein = int.tryParse(_customProteinController.text.trim());
    final int? water = int.tryParse(_waterTargetController.text.trim());
    return NutritionSettings(
      goalType: _goalType,
      activityLevel: _activityLevel,
      weeklyRateKg: _goalType == NutritionGoalType.maintain ? 0.0 : _weeklyRateKg,
      customTargetCalories:
          (custom != null && custom >= 1000 && custom <= 8000) ? custom : null,
      customProteinGrams:
          (customProtein != null && customProtein >= 20 && customProtein <= 500)
              ? customProtein
              : null,
      waterTargetMl:
          (water != null && water >= 500 && water <= 10000) ? water : 2500,
    );
  }

  String _formatRate(double kgPerWeek) {
    if (widget.appState.isKg) {
      return '${kgPerWeek.toStringAsFixed(kgPerWeek == 0.5 ? 1 : 2)} kg/wk';
    }
    final double lb = kgPerWeek * 2.20462;
    return '${lb.toStringAsFixed(1)} lb/wk';
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color sheetBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color fieldBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
        : scheme.surfaceContainerHighest;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onAccent = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;

    final draft = _buildDraft();
    final CaloriePlan preview = CalorieCalculator.computePlan(
      weightKg: widget.appState.effectiveWeightKg,
      heightCm: widget.appState.profileHeightCm ?? 170.0,
      age: widget.appState.profileAge ?? 25,
      sex: widget.appState.profileSex,
      settings: draft,
      usingEstimatedProfile: widget.appState.profileWeightKg == null ||
          widget.appState.profileHeightCm == null ||
          widget.appState.profileAge == null,
    );
    final double viewInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;
    final List<double> rates = _goalType == NutritionGoalType.cut
        ? _cutRatesKg
        : (_goalType == NutritionGoalType.bulk ? _bulkRatesKg : const []);

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 40),
      padding: EdgeInsets.fromLTRB(20, 12, 20, viewInset + bottomPad + 16),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Calorie Goal',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                BouncingWidget(
                  onTap: () async {
                    await showBodyProfileDialog(
                      context: context,
                      appState: widget.appState,
                    );
                    if (mounted) setState(() {});
                  },
                  child: Text(
                    'Body Profile',
                    style: TextStyle(
                      color: accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Live target summary
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: fieldBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Text(
                    '${preview.targetCalories} kcal / day',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'BMR ${preview.bmr}  •  TDEE ${preview.tdee}  •  '
                    'P ${preview.proteinGrams}g  C ${preview.carbsGrams}g  F ${preview.fatGrams}g',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: subTextColor, fontSize: 12),
                  ),
                  if (preview.belowSafetyFloor) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Clamped to a safe daily minimum.',
                      style: TextStyle(color: Color(0xFFF59E0B), fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Goal segmented selector
            Row(
              children: NutritionGoalType.values.map((goal) {
                final bool sel = goal == _goalType;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: goal == NutritionGoalType.bulk ? 0 : 8,
                    ),
                    child: BouncingWidget(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _goalType = goal;
                          _weeklyRateKg = goal == NutritionGoalType.cut
                              ? 0.5
                              : (goal == NutritionGoalType.bulk ? 0.25 : 0.0);
                          _customController.clear();
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: sel ? accent : fieldBg,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Center(
                          child: Text(
                            goal.label,
                            style: TextStyle(
                              color: sel ? onAccent : textColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            if (rates.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                _goalType == NutritionGoalType.cut ? 'Weight loss pace' : 'Weight gain pace',
                style: TextStyle(
                  color: subTextColor,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: rates.map((rate) {
                  final bool sel = (_weeklyRateKg - rate).abs() < 0.02;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: rate == rates.last ? 0 : 8),
                      child: BouncingWidget(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _weeklyRateKg = rate;
                            _customController.clear();
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: sel ? accent : fieldBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Center(
                            child: Text(
                              _formatRate(rate),
                              style: TextStyle(
                                color: sel ? onAccent : textColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 16),
            Text(
              'Activity level',
              style: TextStyle(
                color: subTextColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ActivityLevel.values.map((lvl) {
                final bool sel = lvl == _activityLevel;
                return BouncingWidget(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _activityLevel = lvl;
                      _customController.clear();
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: sel ? accent : fieldBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      lvl.label,
                      style: TextStyle(
                        color: sel ? onAccent : textColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _customController,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(color: textColor, fontSize: 14.5),
              cursorColor: accent,
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: fieldBg,
                labelText: 'Custom daily target (optional)',
                labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                hintText: 'Leave blank to auto-calculate',
                hintStyle: TextStyle(color: subTextColor, fontSize: 12.5),
                suffixText: 'kcal',
                suffixStyle: TextStyle(color: subTextColor, fontSize: 12.5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('custom_protein_target_field'),
              controller: _customProteinController,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              maxLength: 3,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(color: textColor, fontSize: 14.5),
              cursorColor: accent,
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: fieldBg,
                labelText: 'Custom protein target (optional)',
                labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                hintText: 'Auto-calculated from body weight',
                hintStyle: TextStyle(color: subTextColor, fontSize: 12.5),
                suffixText: 'g',
                suffixStyle: TextStyle(color: subTextColor, fontSize: 12.5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('water_target_field'),
              controller: _waterTargetController,
              keyboardType: TextInputType.number,
              maxLength: 5,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(color: textColor, fontSize: 14.5),
              cursorColor: accent,
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: fieldBg,
                labelText: 'Daily water target',
                labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                hintText: '2500',
                hintStyle: TextStyle(color: subTextColor, fontSize: 12.5),
                suffixText: 'ml',
                suffixStyle: TextStyle(color: subTextColor, fontSize: 12.5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 18),
            BouncingWidget(
              onTap: () {
                widget.appState.updateNutritionSettings(_buildDraft());
                Navigator.pop(context);
                CraftToast.show(context, message: 'Calorie goal saved');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Center(
                  child: Text(
                    'Save Goal',
                    style: TextStyle(
                      color: onAccent,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── ADD FOOD BOTTOM SHEET ───

class _AddFoodSheet extends StatefulWidget {
  final WorkoutState appState;
  final DateTime date;
  final MealCategory initialMeal;

  const _AddFoodSheet({
    required this.appState,
    required this.date,
    required this.initialMeal,
  });

  @override
  State<_AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends State<_AddFoodSheet> {
  static final RegExp _decimalRe = RegExp(r'^\d*\.?\d*');
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _servingsController =
      TextEditingController(text: '1');
  final TextEditingController _quickNameController = TextEditingController();
  final TextEditingController _quickKcalController = TextEditingController();
  final TextEditingController _quickServingController =
      TextEditingController(text: '1 serving');
  final TextEditingController _quickPController = TextEditingController();
  final TextEditingController _quickCController = TextEditingController();
  final TextEditingController _quickFController = TextEditingController();

  bool _quickMode = false;
  bool _saveAsCustom = true;
  FoodItem? _selectedFood;
  double _servings = 1.0;

  @override
  void dispose() {
    _searchController.dispose();
    _servingsController.dispose();
    _quickNameController.dispose();
    _quickKcalController.dispose();
    _quickServingController.dispose();
    _quickPController.dispose();
    _quickCController.dispose();
    _quickFController.dispose();
    super.dispose();
  }

  List<FoodItem> _filteredFoods() {
    final String q = _searchController.text.trim().toLowerCase();
    final List<FoodItem> all = [
      ...widget.appState.customFoods.reversed,
      ...builtInFoodDatabase,
    ];
    if (q.isEmpty) return all;
    return all
        .where((f) =>
            f.name.toLowerCase().contains(q) ||
            f.category.toLowerCase().contains(q))
        .toList();
  }

  void _logSelectedFood() {
    final food = _selectedFood;
    if (food == null) return;
    final double s = _servings.clamp(0.05, 50.0);
    widget.appState.addFoodLog(
      FoodLogEntry(
        id: 'fl_${DateTime.now().microsecondsSinceEpoch}',
        dateKey: CalorieCalculator.dateKey(widget.date),
        meal: widget.initialMeal,
        name: food.name,
        servingLabel: food.servingLabel,
        servings: s,
        calories: (food.calories * s).round(),
        protein: food.protein * s,
        carbs: food.carbs * s,
        fat: food.fat * s,
        loggedAt: DateTime.now(),
      ),
    );
    HapticFeedback.lightImpact();
    Navigator.pop(context);
  }

  void _logQuickAdd() {
    final String name = _quickNameController.text.trim();
    final int? kcal = int.tryParse(_quickKcalController.text.trim());
    if (name.isEmpty || kcal == null || kcal <= 0) {
      CraftToast.show(context, message: 'Enter a name and calories');
      return;
    }
    final String serving = _quickServingController.text.trim().isNotEmpty
        ? _quickServingController.text.trim()
        : '1 serving';
    final double p =
        (double.tryParse(_quickPController.text.trim()) ?? 0.0).clamp(0.0, 500.0);
    final double c =
        (double.tryParse(_quickCController.text.trim()) ?? 0.0).clamp(0.0, 1000.0);
    final double f =
        (double.tryParse(_quickFController.text.trim()) ?? 0.0).clamp(0.0, 500.0);
    final int safeKcal = kcal.clamp(1, 10000);
    final int ts = DateTime.now().microsecondsSinceEpoch;

    if (_saveAsCustom) {
      widget.appState.addCustomFood(
        FoodItem(
          id: 'cf_$ts',
          name: name,
          category: 'Custom',
          servingLabel: serving,
          calories: safeKcal,
          protein: p,
          carbs: c,
          fat: f,
          isCustom: true,
        ),
      );
    }

    widget.appState.addFoodLog(
      FoodLogEntry(
        id: 'fl_$ts',
        dateKey: CalorieCalculator.dateKey(widget.date),
        meal: widget.initialMeal,
        name: name,
        servingLabel: serving,
        servings: 1.0,
        calories: safeKcal,
        protein: p,
        carbs: c,
        fat: f,
        loggedAt: DateTime.now(),
      ),
    );
    HapticFeedback.lightImpact();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color sheetBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color fieldBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
        : scheme.surfaceContainerHighest;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color hairlineColor = isPremiumBlack
        ? (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.07))
        : scheme.outlineVariant.withValues(alpha: 0.45);
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onAccent = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;
    final double viewInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;
    final double maxH = MediaQuery.sizeOf(context).height * 0.84;

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      padding: EdgeInsets.fromLTRB(20, 12, 20, viewInset + bottomPad + 14),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: textColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              if (_selectedFood != null) ...[
                BouncingWidget(
                  onTap: () => setState(() => _selectedFood = null),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: textColor,
                      size: 18,
                    ),
                  ),
                ),
              ],
              Expanded(
                child: Text(
                  _selectedFood != null
                      ? _selectedFood!.name
                      : 'Add to ${widget.initialMeal.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_selectedFood != null)
            _buildServingsStep(
              food: _selectedFood!,
              fieldBg: fieldBg,
              textColor: textColor,
              subTextColor: subTextColor,
              accent: accent,
              onAccent: onAccent,
            )
          else ...[
            // Mode switch: Foods | Quick Add
            Row(
              children: [
                Expanded(
                  child: BouncingWidget(
                    onTap: () => setState(() => _quickMode = false),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: !_quickMode ? accent : fieldBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Text(
                          'Foods',
                          style: TextStyle(
                            color: !_quickMode ? onAccent : textColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: BouncingWidget(
                    onTap: () => setState(() => _quickMode = true),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _quickMode ? accent : fieldBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Text(
                          'Quick Add',
                          style: TextStyle(
                            color: _quickMode ? onAccent : textColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Flexible(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  clipBehavior: Clip.hardEdge,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        ...previousChildren,
                        if (currentChild != null) currentChild,
                      ],
                    ),
                    transitionBuilder: (child, anim) {
                      final bool incomingQuick =
                          (child.key as ValueKey<bool>?)?.value ?? false;
                      final Offset beginOffset =
                          Offset(incomingQuick ? 0.16 : -0.16, 0);
                      return SlideTransition(
                        position: Tween<Offset>(
                          begin: beginOffset,
                          end: Offset.zero,
                        ).animate(anim),
                        child: FadeTransition(opacity: anim, child: child),
                      );
                    },
                    child: _quickMode
                        ? SingleChildScrollView(
                            key: const ValueKey<bool>(true),
                            child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _quickNameController,
                        style: TextStyle(color: textColor, fontSize: 14.5),
                        cursorColor: accent,
                        decoration: _sheetInputDecoration(
                          'Food name',
                          fieldBg,
                          subTextColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _quickKcalController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              maxLength: 5,
                              style: TextStyle(color: textColor, fontSize: 14.5),
                              cursorColor: accent,
                              decoration: _sheetInputDecoration(
                                'Calories (kcal)',
                                fieldBg,
                                subTextColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _quickServingController,
                              style: TextStyle(color: textColor, fontSize: 14.5),
                              cursorColor: accent,
                              decoration: _sheetInputDecoration(
                                'Serving (e.g. 1 bowl)',
                                fieldBg,
                                subTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _quickPController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(_decimalRe),
                              ],
                              style: TextStyle(color: textColor, fontSize: 14),
                              cursorColor: accent,
                              decoration: _sheetInputDecoration(
                                'Protein (g)',
                                fieldBg,
                                subTextColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _quickCController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(_decimalRe),
                              ],
                              style: TextStyle(color: textColor, fontSize: 14),
                              cursorColor: accent,
                              decoration: _sheetInputDecoration(
                                'Carbs (g)',
                                fieldBg,
                                subTextColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _quickFController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(_decimalRe),
                              ],
                              style: TextStyle(color: textColor, fontSize: 14),
                              cursorColor: accent,
                              decoration: _sheetInputDecoration(
                                'Fat (g)',
                                fieldBg,
                                subTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Checkbox(
                            value: _saveAsCustom,
                            activeColor: accent,
                            checkColor: onAccent,
                            onChanged: (v) =>
                                setState(() => _saveAsCustom = v ?? false),
                          ),
                          Text(
                            'Save to My Foods for quick reuse',
                            style: TextStyle(color: subTextColor, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      BouncingWidget(
                        onTap: _logQuickAdd,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Center(
                            child: Text(
                              'Add to ${widget.initialMeal.label}',
                              style: TextStyle(
                                color: onAccent,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
                        : ConstrainedBox(
                            key: const ValueKey<bool>(false),
                            constraints: BoxConstraints(maxHeight: maxH * 0.56),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: textColor, fontSize: 14.5),
                cursorColor: accent,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: fieldBg,
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: subTextColor,
                    size: 19,
                  ),
                  hintText: 'Search foods (e.g. chicken, rice, egg)',
                  hintStyle: TextStyle(color: subTextColor, fontSize: 13.5),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Builder(
                  builder: (_) {
                    final items = _filteredFoods();
                    if (items.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'No matches — use Quick Add to log it.',
                            style: TextStyle(color: subTextColor, fontSize: 13),
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: hairlineColor),
                      itemBuilder: (context, idx) {
                        final item = items[idx];
                        return BouncingWidget(
                          pressedScale: 0.99,
                          releaseOvershoot: 1.0,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedFood = item;
                              _servings = 1.0;
                              _servingsController.text = '1';
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${item.servingLabel}  •  P ${item.protein.round()}  C ${item.carbs.round()}  F ${item.fat.round()}',
                                        style: TextStyle(
                                          color: subTextColor,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${item.calories}',
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                if (item.isCustom) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: subTextColor,
                                    ),
                                    onPressed: () {
                                      widget.appState.deleteCustomFood(item.id);
                                      setState(() {});
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
                            ],
                          ),
                        ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildServingsStep({
    required FoodItem food,
    required Color fieldBg,
    required Color textColor,
    required Color subTextColor,
    required Color accent,
    required Color onAccent,
  }) {
    final int kcal = (food.calories * _servings).round();
    final int p = (food.protein * _servings).round();
    final int c = (food.carbs * _servings).round();
    final int f = (food.fat * _servings).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Text(
                '$kcal kcal',
                style: TextStyle(
                  color: textColor,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'P ${p}g  •  C ${c}g  •  F ${f}g',
                style: TextStyle(color: subTextColor, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Servings (${food.servingLabel} each)',
          style: TextStyle(
            color: subTextColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [0.5, 1.0, 1.5, 2.0].map((v) {
            final bool sel = (_servings - v).abs() < 0.01;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: v == 2.0 ? 0 : 8),
                child: BouncingWidget(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _servings = v;
                      _servingsController.text = _formatServings(v);
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: sel ? accent : fieldBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Text(
                        _formatServings(v),
                        style: TextStyle(
                          color: sel ? onAccent : textColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _servingsController,
          onChanged: (raw) {
            final double? parsed = double.tryParse(raw.trim());
            if (parsed != null && parsed.isFinite && parsed > 0) {
              setState(() => _servings = parsed.clamp(0.05, 50.0));
            }
          },
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(_decimalRe)],
          style: TextStyle(color: textColor, fontSize: 15),
          cursorColor: accent,
          decoration: _sheetInputDecoration(
            'Custom servings',
            fieldBg,
            subTextColor,
          ),
        ),
        const SizedBox(height: 16),
        BouncingWidget(
          key: const Key('confirm_add_food_btn'),
          onTap: _logSelectedFood,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Center(
              child: Text(
                'Add to ${widget.initialMeal.label}',
                style: TextStyle(
                  color: onAccent,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _sheetInputDecoration(
    String label,
    Color fill,
    Color subTextColor,
  ) =>
      InputDecoration(
        counterText: '',
        isDense: true,
        filled: true,
        fillColor: fill,
        labelText: label,
        labelStyle: TextStyle(color: subTextColor, fontSize: 12.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      );
}

// ─── EDIT EXISTING FOOD ENTRY SHEET ───

class _EditEntrySheet extends StatefulWidget {
  final WorkoutState appState;
  final FoodLogEntry entry;

  const _EditEntrySheet({
    required this.appState,
    required this.entry,
  });

  @override
  State<_EditEntrySheet> createState() => _EditEntrySheetState();
}

class _EditEntrySheetState extends State<_EditEntrySheet> {
  static final RegExp _decimalRe = RegExp(r'^\d*\.?\d*');
  late final TextEditingController _servingsController;
  late double _servings;
  late MealCategory _meal;

  double get _baseKcal => widget.entry.calories / widget.entry.servings;
  double get _baseP => widget.entry.protein / widget.entry.servings;
  double get _baseC => widget.entry.carbs / widget.entry.servings;
  double get _baseF => widget.entry.fat / widget.entry.servings;

  @override
  void initState() {
    super.initState();
    _servings = widget.entry.servings;
    _meal = widget.entry.meal;
    _servingsController = TextEditingController(
      text: _formatServings(widget.entry.servings),
    );
  }

  @override
  void dispose() {
    _servingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color sheetBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color fieldBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
        : scheme.surfaceContainerHighest;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onAccent = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;
    final double viewInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, viewInset + bottomPad + 16),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: textColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            widget.entry.name,
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${(_baseKcal * _servings).round()} kcal  •  '
            'P ${(_baseP * _servings).round()}g  C ${(_baseC * _servings).round()}g  F ${(_baseF * _servings).round()}g',
            style: TextStyle(color: subTextColor, fontSize: 13),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: MealCategory.values.map((m) {
              final bool sel = m == _meal;
              return BouncingWidget(
                onTap: () => setState(() => _meal = m),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: sel ? accent : fieldBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    m.label,
                    style: TextStyle(
                      color: sel ? onAccent : textColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _servingsController,
            onChanged: (raw) {
              final double? parsed = double.tryParse(raw.trim());
              if (parsed != null && parsed.isFinite && parsed > 0) {
                setState(() => _servings = parsed.clamp(0.05, 50.0));
              }
            },
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(_decimalRe)],
            style: TextStyle(color: textColor, fontSize: 15),
            cursorColor: accent,
            decoration: InputDecoration(
              filled: true,
              fillColor: fieldBg,
              labelText: 'Servings (${widget.entry.servingLabel})',
              labelStyle: TextStyle(color: subTextColor, fontSize: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              BouncingWidget(
                onTap: () {
                  widget.appState.deleteFoodLog(widget.entry.id);
                  Navigator.pop(context);
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Text(
                    'Delete',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BouncingWidget(
                  onTap: () {
                    final double s = _servings.clamp(0.05, 50.0);
                    widget.appState.updateFoodLog(
                      widget.entry.copyWith(
                        meal: _meal,
                        servings: s,
                        calories: (_baseKcal * s).round(),
                        protein: _baseP * s,
                        carbs: _baseC * s,
                        fat: _baseF * s,
                      ),
                    );
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Center(
                      child: Text(
                        'Save',
                        style: TextStyle(
                          color: onAccent,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
