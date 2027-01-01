import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workout_state.dart';
import '../models/workout_models.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/body_anatomy_map.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/high_craft_transitions.dart';
import '../widgets/measurement_progress_chart.dart';
import '../widgets/profile_avatar_button.dart';

class MeasurementsPage extends StatefulWidget {
  final WorkoutState appState;
  final bool showBackButton;

  const MeasurementsPage({
    super.key,
    required this.appState,
    this.showBackButton = true,
  });

  @override
  State<MeasurementsPage> createState() => _MeasurementsPageState();
}

class _MeasurementsPageState extends State<MeasurementsPage> {
  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  late BodySex _selectedSex;
  BodyViewSide _selectedSide = BodyViewSide.front;
  String _selectedMuscleId = 'chest';
  String _quickUnit = 'cm';
  String _lastStateFingerprint = '';
  String _lastProfileSex = '';
  int _logPlusSpinSteps = 0;

  @override
  void initState() {
    super.initState();
    _lastProfileSex = widget.appState.profileSex;
    _selectedSex = _lastProfileSex == 'female'
        ? BodySex.female
        : BodySex.male;
    _quickUnit = _inferPreferredLinearUnit();
    _lastStateFingerprint = _computeFingerprint();
    widget.appState.addListener(_handleAppStateChanged);
  }

  @override
  void didUpdateWidget(covariant MeasurementsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appState != widget.appState) {
      oldWidget.appState.removeListener(_handleAppStateChanged);
      _lastStateFingerprint = _computeFingerprint();
      widget.appState.addListener(_handleAppStateChanged);
    }
  }

  @override
  void dispose() {
    widget.appState.removeListener(_handleAppStateChanged);
    super.dispose();
  }

  String _inferPreferredLinearUnit() {
    final cats = widget.appState.measurementCategories;
    final int inchCount =
        cats.where((c) => c.unit.toLowerCase() == 'in').length;
    final int mmCount =
        cats.where((c) => c.unit.toLowerCase() == 'mm').length;
    final int cmCount =
        cats.where((c) => c.unit.toLowerCase() == 'cm').length;
    if (inchCount > cmCount && inchCount >= mmCount) return 'in';
    if (mmCount > cmCount && mmCount > inchCount) return 'mm';
    return 'cm';
  }

  String _computeFingerprint() {
    final s = widget.appState;
    return '${s.measurementRevision}|${s.isDarkMode}|${s.useMaterialYou}|'
        '${s.themePresetId}|${s.customThemeColor.toARGB32()}|${s.profileSex}|'
        '${s.frostedBlurEnabled}|${s.blurIntensity}';
  }

  void _handleAppStateChanged() {
    final String nextFp = _computeFingerprint();
    if (nextFp != _lastStateFingerprint) {
      final String nextSex = widget.appState.profileSex;
      final bool sexChanged = nextSex != _lastProfileSex;
      _lastProfileSex = nextSex;
      _lastStateFingerprint = nextFp;
      if (mounted) {
        setState(() {
          if (sexChanged && (nextSex == 'male' || nextSex == 'female')) {
            _selectedSex =
                nextSex == 'female' ? BodySex.female : BodySex.male;
          }
        });
      }
    }
  }

  String _flippedMuscleId(String id, BodyViewSide targetSide) {
    const Map<String, String> frontToBack = {
      'chest': 'lats',
      'abs': 'lower_back',
      'obliques': 'glutes',
      'biceps': 'triceps',
      'quads': 'hamstrings',
      'neck': 'traps',
    };
    if (targetSide == BodyViewSide.back) {
      return frontToBack[id] ?? id;
    }
    for (final entry in frontToBack.entries) {
      if (entry.value == id) return entry.key;
    }
    return id;
  }

  MeasurementCategory? _findMatchingCategory(
    BodyMuscleZone zone,
    List<MeasurementCategory> categories,
  ) {
    final List<String> targets = [
      zone.defaultCategory.toLowerCase(),
      ...zone.aliases.map((a) => a.toLowerCase()),
    ];
    for (final alias in targets) {
      for (final cat in categories) {
        if (cat.name.trim().toLowerCase() == alias) return cat;
      }
    }
    for (final alias in targets) {
      for (final cat in categories) {
        if (cat.name.toLowerCase().contains(alias)) return cat;
      }
    }
    return null;
  }

  Set<String> _resolveMeasuredMuscleIds(List<MeasurementCategory> categories) {
    final zones = BodyAnatomyLookup.zonesFor(_selectedSex, _selectedSide);
    final Set<String> measured = {};
    for (final z in zones) {
      final cat = _findMatchingCategory(z, categories);
      if (cat != null &&
          (widget.appState.measurementHistory[cat.name]?.isNotEmpty ?? false)) {
        measured.add(z.id);
      }
    }
    return measured;
  }

  List<String> _unitOptionsForCategory(String currentUnit) {
    final String lower = currentUnit.toLowerCase();
    if (lower == 'kg' || lower == 'lbs') {
      return const ['kg', 'lbs'];
    }
    if (lower == 'cm' || lower == 'in' || lower == 'mm') {
      return const ['cm', 'in', 'mm'];
    }
    return WorkoutState.allMeasurementUnits;
  }

  void _recordForSelectedMuscle(
    BuildContext anchorCtx,
    BodyMuscleZone zone,
    MeasurementCategory? existing,
    bool isDark,
    bool useMaterialYou,
    ColorScheme scheme,
    Color dialogBg,
    Color textColor,
    Color primaryColor,
    Color invertedColor,
  ) {
    MeasurementCategory target;
    if (existing != null) {
      target = existing;
    } else {
      widget.appState.addMeasurementCategory(zone.defaultCategory, unit: _quickUnit);
      target = widget.appState.measurementCategories.firstWhere(
        (c) => c.name.toLowerCase() == zone.defaultCategory.toLowerCase(),
        orElse: () => MeasurementCategory(name: zone.defaultCategory, unit: _quickUnit),
      );
    }
    _showRecordDialog(
      context,
      target,
      isDark,
      useMaterialYou,
      scheme,
      dialogBg,
      textColor,
      primaryColor,
      invertedColor,
      anchorContext: anchorCtx,
    );
  }

  void _showUnitPickerDialog({
    required BuildContext context,
    required BuildContext anchorContext,
    required MeasurementCategory category,
    required bool isDark,
    required bool useMaterialYou,
    required bool isPremiumBlack,
    required ColorScheme scheme,
    required Color dialogBg,
    required Color textColor,
    required Color subTextColor,
    required Color primaryColor,
    required Color invertedColor,
  }) {
    final Color chipBg = !isPremiumBlack
        ? scheme.surfaceContainerHighest
        : (isDark ? const Color(0xFF252529) : const Color(0xFFEBEBF0));

    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Text(
              '${category.name} Unit',
              style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
            ),
          ),
          content: PopupStaggerItem(
            index: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Existing records convert automatically between compatible units.',
                  style: TextStyle(color: subTextColor, fontSize: 12.5),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: WorkoutState.allMeasurementUnits.map((unit) {
                    final bool isSel =
                        category.unit.toLowerCase() == unit.toLowerCase();
                    return BouncingWidget(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        widget.appState.updateMeasurementCategoryUnit(
                          category.name,
                          unit,
                        );
                        if (unit == 'cm' || unit == 'in' || unit == 'mm') {
                          setState(() => _quickUnit = unit);
                        }
                        Navigator.pop(dialogCtx);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isSel ? primaryColor : chipBg,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          unit,
                          style: TextStyle(
                            color: isSel ? invertedColor : textColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(dialogCtx),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  'Close',
                  style: TextStyle(
                    color: subTextColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _atlasSegmentedSwitch({
    required String firstLabel,
    required String secondLabel,
    required bool isFirstSelected,
    required ValueChanged<bool> onSelect,
    required Color trackColor,
    required Color activeFill,
    required Color activeText,
    required Color inactiveText,
  }) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BouncingWidget(
            pressedScale: 0.92,
            onTap: () {
              if (!isFirstSelected) {
                HapticFeedback.selectionClick();
                onSelect(true);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: const Cubic(0.16, 1.0, 0.3, 1.0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isFirstSelected ? activeFill : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: AnimatedScale(
                scale: isFirstSelected ? 1.03 : 0.96,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Text(
                  firstLabel,
                  style: TextStyle(
                    color: isFirstSelected ? activeText : inactiveText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          BouncingWidget(
            pressedScale: 0.92,
            onTap: () {
              if (isFirstSelected) {
                HapticFeedback.selectionClick();
                onSelect(false);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: const Cubic(0.16, 1.0, 0.3, 1.0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: !isFirstSelected ? activeFill : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: AnimatedScale(
                scale: !isFirstSelected ? 1.03 : 0.96,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Text(
                  secondLabel,
                  style: TextStyle(
                    color: !isFirstSelected ? activeText : inactiveText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyAtlasCard({
    required BuildContext context,
    required BodyMuscleZone activeZone,
    required Set<String> measuredIds,
    required List<MeasurementCategory> categories,
    required bool isDark,
    required bool useMaterialYou,
    required bool isPremiumBlack,
    required ColorScheme scheme,
    required Color cardColor,
    required Color primaryColor,
    required Color invertedColor,
    required Color dialogBg,
    required Color textColor,
    required Color subTextColor,
  }) {
    final Color trayBg = !isPremiumBlack
        ? scheme.surfaceContainerHighest
        : (isDark ? const Color(0xFF1E1E20) : const Color(0xFFF2F2F7));
    final Color chipBg = !isPremiumBlack
        ? scheme.surfaceContainerHigh
        : (isDark ? const Color(0xFF28282C) : const Color(0xFFE5E5EA));
    final Color muscleHighlight =
        !isPremiumBlack ? scheme.primary : const Color(0xFFEB5344);

    final MeasurementCategory? matchedCat =
        _findMatchingCategory(activeZone, categories);
    final List<MeasurementRecord> records = matchedCat != null
        ? (widget.appState.measurementHistory[matchedCat.name] ?? const [])
        : const [];

    final String unit = matchedCat?.unit ?? _quickUnit;
    final String latestText = records.isNotEmpty
        ? '${WorkoutState.formatMeasurementValue(records.last.value)} $unit'
        : '-- $unit';

    String deltaText = '';
    bool isGain = true;
    if (records.length >= 2) {
      final double diff = records.last.value - records[records.length - 2].value;
      isGain = diff >= 0;
      deltaText =
          '${isGain ? '+' : ''}${WorkoutState.formatMeasurementValue(diff)} $unit';
    }

    final List<String> selectableUnits = _unitOptionsForCategory(unit);

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: !isDark && !useMaterialYou
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                  ),
                ]
              : [],
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: _atlasSegmentedSwitch(
                      firstLabel: 'Front',
                      secondLabel: 'Back',
                      isFirstSelected: _selectedSide == BodyViewSide.front,
                      trackColor: trayBg,
                      activeFill: primaryColor,
                      activeText: invertedColor,
                      inactiveText: subTextColor,
                      onSelect: (isFront) {
                        setState(() {
                          _selectedSide =
                              isFront ? BodyViewSide.front : BodyViewSide.back;
                          _selectedMuscleId =
                              _flippedMuscleId(_selectedMuscleId, _selectedSide);
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: _atlasSegmentedSwitch(
                      firstLabel: 'Male',
                      secondLabel: 'Female',
                      isFirstSelected: _selectedSex == BodySex.male,
                      trackColor: trayBg,
                      activeFill: primaryColor,
                      activeText: invertedColor,
                      inactiveText: subTextColor,
                      onSelect: (isMale) {
                        setState(() {
                          _selectedSex =
                              isMale ? BodySex.male : BodySex.female;
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Locked 3:4 anatomical viewport
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 330),
                child: AspectRatio(
                  aspectRatio: 768.0 / 1024.0,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: anim.drive(Tween<double>(begin: 0.96, end: 1.0)),
                        child: child,
                      ),
                    ),
                    child: BodyAnatomyMap(
                      key: ValueKey('body_${_selectedSex.name}_${_selectedSide.name}'),
                      sex: _selectedSex,
                      side: _selectedSide,
                      selectedMuscleId: activeZone.id,
                      measuredMuscleIds: measuredIds,
                      highlightColor: muscleHighlight,
                      isDarkSurface: cardColor.computeLuminance() < 0.35,
                      onMuscleSelected: (zone) {
                        setState(() => _selectedMuscleId = zone.id);
                      },
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 6),

            // Selected Muscle Inspector + Live Progress Graph + Unit Switcher
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: trayBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutBack,
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: muscleHighlight,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: muscleHighlight.withValues(alpha: 0.45),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MicroValueSwitcher(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                activeZone.displayName,
                                key: ValueKey('zone_title_${activeZone.id}'),
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            MicroValueSwitcher(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                matchedCat != null &&
                                        matchedCat.name.trim().toLowerCase() !=
                                            activeZone.displayName.trim().toLowerCase()
                                    ? '${activeZone.subtitle} • ${matchedCat.name}'
                                    : activeZone.subtitle,
                                key: ValueKey('zone_sub_${activeZone.id}_${matchedCat?.name}'),
                                style: TextStyle(
                                  color: subTextColor,
                                  fontSize: 11.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: ScaleTransition(
                                scale: anim.drive(Tween<double>(begin: 0.92, end: 1.0)),
                                child: child,
                              ),
                            ),
                            child: Text(
                              latestText,
                              key: ValueKey('atlas_val_${activeZone.id}_$latestText'),
                              style: TextStyle(
                                color: textColor,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (deltaText.isNotEmpty)
                            (() {
                              final Color deltaCol =
                                  isGain ? primaryColor : Colors.redAccent;
                              return AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOutBack,
                                transitionBuilder: (child, anim) => ScaleTransition(
                                  scale: Tween<double>(begin: 0.88, end: 1.0).animate(anim),
                                  child: FadeTransition(opacity: anim, child: child),
                                ),
                                child: Container(
                                  key: ValueKey('atlas_delta_${activeZone.id}_$deltaText'),
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: deltaCol.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    deltaText,
                                    style: TextStyle(
                                      color: deltaCol,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              );
                            })(),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Interactive muscle progress graph
                  MeasurementProgressChart(
                    records: records,
                    unit: unit,
                    accentColor: muscleHighlight,
                    textColor: textColor,
                    subTextColor: subTextColor,
                    surfaceColor: cardColor,
                    height: 92,
                    emptyHint:
                        'Log ${matchedCat?.name ?? activeZone.defaultCategory} measurements to view progress',
                  ),
                  const SizedBox(height: 10),

                  // Always-accessible unit switcher + Log/Update button
                  Row(
                    children: [
                      ...selectableUnits.map((u) {
                        final bool sel = unit.toLowerCase() == u.toLowerCase();
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: BouncingWidget(
                            pressedScale: 0.84,
                            releaseOvershoot: 1.12,
                            onTap: () {
                              if (sel) return;
                              HapticFeedback.selectionClick();
                              if (matchedCat != null) {
                                widget.appState.updateMeasurementCategoryUnit(
                                  matchedCat.name,
                                  u,
                                );
                              }
                              if (u == 'cm' || u == 'in' || u == 'mm') {
                                setState(() => _quickUnit = u);
                              }
                            },
                            child: AnimatedScale(
                              scale: sel ? 1.06 : 0.96,
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutBack,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: sel ? primaryColor : chipBg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  u,
                                  style: TextStyle(
                                    color: sel ? invertedColor : subTextColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Builder(
                            builder: (recCtx) {
                              return BouncingWidget(
                                pressedScale: 0.84,
                                releaseOvershoot: 1.13,
                                onTap: () {
                                  setState(() => _logPlusSpinSteps++);
                                  _recordForSelectedMuscle(
                                    recCtx,
                                    activeZone,
                                    matchedCat,
                                    isDark,
                                    useMaterialYou,
                                    scheme,
                                    dialogBg,
                                    textColor,
                                    primaryColor,
                                    invertedColor,
                                  );
                                },
                                child: AnimatedSize(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: primaryColor,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedRotation(
                                          turns: _logPlusSpinSteps * 0.25,
                                          duration: const Duration(milliseconds: 280),
                                          curve: Curves.easeOutBack,
                                          child: Icon(
                                            Icons.add_rounded,
                                            color: invertedColor,
                                            size: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            records.isEmpty
                                                ? 'Log ${matchedCat?.name ?? activeZone.defaultCategory}'
                                                : 'Update',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: invertedColor,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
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
    );
  }

  void _showAddCategoryDialog(
    BuildContext context,
    bool isDark,
    bool useMaterialYou,
    ColorScheme scheme,
    Color dialogBg,
    Color textColor, {
    BuildContext? anchorContext,
  }) {
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return _AddCategoryDialog(
          initialUnit: _quickUnit,
          isDark: isDark,
          useMaterialYou: useMaterialYou,
          isPremiumBlack: isPremiumBlack,
          scheme: scheme,
          dialogBg: dialogBg,
          textColor: textColor,
          onAdd: (name, unit) {
            widget.appState.addMeasurementCategory(name, unit: unit);
          },
        );
      },
    );
  }

  void _showRecordDialog(
    BuildContext context,
    MeasurementCategory category,
    bool isDark,
    bool useMaterialYou,
    ColorScheme scheme,
    Color dialogBg,
    Color textColor,
    Color primaryColor,
    Color invertedColor, {
    BuildContext? anchorContext,
  }) {
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return _RecordMeasurementDialog(
          category: category,
          isDark: isDark,
          useMaterialYou: useMaterialYou,
          isPremiumBlack: isPremiumBlack,
          scheme: scheme,
          dialogBg: dialogBg,
          textColor: textColor,
          primaryColor: primaryColor,
          invertedColor: invertedColor,
          onSave: (value, chosenUnit) {
            if (chosenUnit.toLowerCase() != category.unit.toLowerCase()) {
              widget.appState.updateMeasurementCategoryUnit(
                category.name,
                chosenUnit,
              );
            }
            widget.appState.addMeasurementRecord(category.name, value);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';

    final Color bgColor = isPremiumBlack
        ? (isDark ? Colors.black : const Color(0xFFF2F2F7))
        : scheme.surface;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color primaryColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color invertedColor = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;
    final Color cardColor = isPremiumBlack
        ? (isDark ? const Color(0xFF141414) : Colors.white)
        : scheme.surfaceContainer;
    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF121212) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? Colors.grey : Colors.grey.shade600)
        : scheme.onSurfaceVariant;
    final Color chipBg = !isPremiumBlack
        ? scheme.surfaceContainerHighest
        : (isDark ? const Color(0xFF222226) : const Color(0xFFEEEEF2));

    final double topPadding = MediaQuery.of(context).padding.top + 108.0;
    final categories = widget.appState.measurementCategories;

    final BodyMuscleZone activeZone = BodyAnatomyLookup.findZone(
      _selectedSex,
      _selectedSide,
      _selectedMuscleId,
    );
    final Set<String> measuredIds = _resolveMeasuredMuscleIds(categories);

    return Scaffold(
      backgroundColor: bgColor,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: widget.showBackButton ? 0 : 74),
        child: Builder(
          builder: (fabCtx) {
            return BouncyPlusFab(
              key: const Key('measurements_add_fab'),
              backgroundColor: primaryColor,
              iconColor: invertedColor,
              onTap: () => _showAddCategoryDialog(
                context,
                isDark,
                useMaterialYou,
                scheme,
                dialogBg,
                textColor,
                anchorContext: fabCtx,
              ),
            );
          },
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              cacheExtent: 600,
              addAutomaticKeepAlives: false,
              padding: EdgeInsets.only(
                top: topPadding,
                bottom: widget.showBackButton ? 100 : 180,
                left: 20,
                right: 20,
              ),
              itemCount: categories.isEmpty ? 2 : categories.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildBodyAtlasCard(
                    context: context,
                    activeZone: activeZone,
                    measuredIds: measuredIds,
                    categories: categories,
                    isDark: isDark,
                    useMaterialYou: useMaterialYou,
                    isPremiumBlack: isPremiumBlack,
                    scheme: scheme,
                    cardColor: cardColor,
                    primaryColor: primaryColor,
                    invertedColor: invertedColor,
                    dialogBg: dialogBg,
                    textColor: textColor,
                    subTextColor: subTextColor,
                  );
                }

                if (categories.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Builder(
                      builder: (emptyCtx) => BouncingWidget(
                        pressedScale: 0.94,
                        releaseOvershoot: 1.06,
                        onTap: () => _showAddCategoryDialog(
                          context,
                          isDark,
                          useMaterialYou,
                          scheme,
                          dialogBg,
                          textColor,
                          anchorContext: emptyCtx,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 28,
                            horizontal: 20,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: !isDark && !useMaterialYou
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 10,
                                    ),
                                  ]
                                : [],
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.straighten, color: subTextColor, size: 34),
                              const SizedBox(height: 10),
                              Text(
                                'Tap any muscle above to log its measurement',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Or tap '+' to add custom metrics like Weight or Body Fat",
                                textAlign: TextAlign.center,
                                style: TextStyle(color: subTextColor, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final category = categories[index - 1];
                final records =
                    widget.appState.measurementHistory[category.name] ?? const [];

                String latestValue = '-- ${category.unit}';
                String changeText = '';
                if (records.isNotEmpty) {
                  latestValue =
                      '${WorkoutState.formatMeasurementValue(records.last.value)} ${category.unit}';
                  if (records.length >= 2) {
                    final double diff =
                        records.last.value - records[records.length - 2].value;
                    final String sign = diff >= 0 ? '+' : '';
                    changeText =
                        '$sign${WorkoutState.formatMeasurementValue(diff)} ${category.unit}';
                  }
                }

                return RepaintBoundary(
                  key: ValueKey('meas_card_${category.name}'),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: !isDark && !useMaterialYou
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 10,
                              ),
                            ]
                          : [],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            category.name,
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Builder(
                                          builder: (unitBtnCtx) {
                                            return BouncingWidget(
                                              onTap: () => _showUnitPickerDialog(
                                                context: context,
                                                anchorContext: unitBtnCtx,
                                                category: category,
                                                isDark: isDark,
                                                useMaterialYou: useMaterialYou,
                                                isPremiumBlack: isPremiumBlack,
                                                scheme: scheme,
                                                dialogBg: dialogBg,
                                                textColor: textColor,
                                                subTextColor: subTextColor,
                                                primaryColor: primaryColor,
                                                invertedColor: invertedColor,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: chipBg,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    MicroValueSwitcher(
                                                      alignment: Alignment.center,
                                                      child: Text(
                                                        category.unit,
                                                        key: ValueKey('unit_${category.name}_${category.unit}'),
                                                        style: TextStyle(
                                                          color: textColor,
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 2),
                                                    Icon(
                                                      Icons.expand_more_rounded,
                                                      size: 13,
                                                      color: subTextColor,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        MicroValueSwitcher(
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            latestValue,
                                            key: ValueKey('val_${category.name}_$latestValue'),
                                            style: TextStyle(
                                              color: subTextColor,
                                              fontSize: 14,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (changeText.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          (() {
                                            final bool isGain =
                                                !changeText.startsWith('-');
                                            final Color deltaColor = isGain
                                                ? primaryColor
                                                : Colors.redAccent;
                                            return AnimatedSwitcher(
                                              duration: const Duration(milliseconds: 220),
                                              switchInCurve: Curves.easeOutBack,
                                              transitionBuilder: (child, anim) => ScaleTransition(
                                                scale: Tween<double>(begin: 0.90, end: 1.0).animate(anim),
                                                child: FadeTransition(opacity: anim, child: child),
                                              ),
                                              child: Container(
                                                key: ValueKey('delta_$changeText'),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: deltaColor.withValues(
                                                    alpha: 0.14,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  changeText,
                                                  style: TextStyle(
                                                    color: deltaColor,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            );
                                          })(),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  Builder(
                                    builder: (addRecCtx) {
                                      return BouncyActionButton(
                                        pressedScale: 0.78,
                                        releaseOvershoot: 1.16,
                                        twistTurns: 0.25,
                                        cumulativeTwist: true,
                                        onTap: () => _showRecordDialog(
                                          context,
                                          category,
                                          isDark,
                                          useMaterialYou,
                                          scheme,
                                          dialogBg,
                                          textColor,
                                          primaryColor,
                                          invertedColor,
                                          anchorContext: addRecCtx,
                                        ),
                                        child: CircleAvatar(
                                          radius: 20,
                                          backgroundColor: primaryColor
                                              .withValues(alpha: 0.14),
                                          child: Icon(
                                            Icons.add,
                                            color: primaryColor,
                                            size: 20,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  Builder(
                                    builder: (delBtnCtx) {
                                      return BouncyActionButton(
                                        pressedScale: 0.80,
                                        releaseOvershoot: 1.11,
                                        twistTurns: -0.06,
                                        cumulativeTwist: false,
                                        onTap: () {
                                          HapticFeedback.mediumImpact();
                                          showAnchoredGeneralDialog(
                                            context: context,
                                            anchorContext: delBtnCtx,
                                            builder: (dialogCtx) {
                                              return AlertDialog(
                                                backgroundColor: dialogBg,
                                                surfaceTintColor:
                                                    Colors.transparent,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(24),
                                                ),
                                                title: PopupStaggerItem(
                                                  index: 0,
                                                  child: Text(
                                                    'Delete "${category.name}"?',
                                                    style: TextStyle(
                                                      color: textColor,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                content: PopupStaggerItem(
                                                  index: 1,
                                                  child: Text(
                                                    'This will remove the category and all its recorded history.',
                                                    style: TextStyle(
                                                      color: subTextColor,
                                                    ),
                                                  ),
                                                ),
                                                actions: [
                                                  BouncingWidget(
                                                    onTap: () =>
                                                        Navigator.pop(dialogCtx),
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 14,
                                                        vertical: 8,
                                                      ),
                                                      child: Text(
                                                        'Cancel',
                                                        style: TextStyle(
                                                          color: subTextColor,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  BouncingWidget(
                                                    onTap: () {
                                                      widget.appState
                                                          .deleteMeasurementCategory(
                                                        category.name,
                                                      );
                                                      Navigator.pop(dialogCtx);
                                                    },
                                                    child: const Padding(
                                                      padding: EdgeInsets
                                                          .symmetric(
                                                        horizontal: 14,
                                                        vertical: 8,
                                                      ),
                                                      child: Text(
                                                        'Delete',
                                                        style: TextStyle(
                                                          color:
                                                              Colors.redAccent,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        },
                                        child: CircleAvatar(
                                          radius: 20,
                                          backgroundColor: Colors.redAccent
                                              .withValues(alpha: 0.12),
                                          child: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.redAccent,
                                            size: 19,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),

                          // Progress graph
                          const SizedBox(height: 16),
                          MeasurementProgressChart(
                            records: records,
                            unit: category.unit,
                            accentColor: primaryColor,
                            textColor: textColor,
                            subTextColor: subTextColor,
                            surfaceColor: cardColor,
                            height: 112,
                            emptyHint: 'Tap + to log your first ${category.name} entry',
                          ),

                          // Recent entries
                          if (records.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ...records.reversed.take(3).map((rec) {
                              final String dateStr =
                                  '${_monthNames[rec.date.month - 1]} ${rec.date.day}, ${rec.date.year}';
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${WorkoutState.formatMeasurementValue(rec.value)} ${category.unit}',
                                        style: TextStyle(
                                          color:
                                              textColor.withValues(alpha: 0.85),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Text(
                                      dateStr,
                                      style: TextStyle(
                                        color: subTextColor,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    BouncingWidget(
                                      pressedScale: 0.78,
                                      releaseOvershoot: 1.14,
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        widget.appState.deleteMeasurementRecord(
                                          category.name,
                                          rec,
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 15,
                                          color:
                                              subTextColor.withValues(alpha: 0.6),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            if (records.length > 3)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '${records.length - 3} more entries',
                                  style: TextStyle(
                                    color: subTextColor.withValues(alpha: 0.6),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Header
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
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (widget.showBackButton) ...[
                          BouncingWidget(
                            onTap: () => Navigator.pop(context),
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: useMaterialYou
                                  ? scheme.surfaceContainerHigh
                                  : (isDark
                                      ? const Color(0xFF1C1C1E)
                                      : Colors.white),
                              child: Icon(
                                Icons.arrow_back_ios_new,
                                color: textColor,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 15),
                        ],
                        Expanded(
                          child: Text(
                            'My Body',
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
            ),
          ),
        ],
      ),
    );
  }
}

class _AddCategoryDialog extends StatefulWidget {
  final String initialUnit;
  final bool isDark;
  final bool useMaterialYou;
  final bool isPremiumBlack;
  final ColorScheme scheme;
  final Color dialogBg;
  final Color textColor;
  final void Function(String name, String unit) onAdd;

  const _AddCategoryDialog({
    required this.initialUnit,
    required this.isDark,
    required this.useMaterialYou,
    required this.isPremiumBlack,
    required this.scheme,
    required this.dialogBg,
    required this.textColor,
    required this.onAdd,
  });

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  late final TextEditingController _nameController;
  late final CraftErrorShakeController _shakeController;
  late String _selectedUnit;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _shakeController = CraftErrorShakeController();
    _selectedUnit = widget.initialUnit;
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color hintColor =
        widget.useMaterialYou ? widget.scheme.onSurfaceVariant : Colors.grey;
    final Color underlineColor =
        widget.useMaterialYou ? widget.scheme.outline : Colors.grey.shade600;
    final Color unselectedChip = !widget.isPremiumBlack
        ? widget.scheme.surfaceContainerHighest
        : (widget.isDark ? const Color(0xFF252529) : const Color(0xFFEBEBF0));

    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: PopupStaggerItem(
        index: 0,
        child: Text(
          'New Measurement',
          style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold),
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupStaggerItem(
            index: 1,
            child: CraftErrorShake(
              controller: _shakeController,
              child: TextField(
                controller: _nameController,
                style: TextStyle(color: widget.textColor),
                cursorColor: widget.textColor,
                autofocus: true,
                onChanged: (_) => _shakeController.clearError(),
                decoration: InputDecoration(
                  hintText: 'e.g., Arm, Chest, Weight',
                  hintStyle: TextStyle(color: hintColor),
                  suffixIcon: CraftClearButton(
                    controller: _nameController,
                    iconColor: hintColor,
                    onCleared: _shakeController.clearError,
                  ),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: underlineColor),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: widget.textColor),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          PopupStaggerItem(
            index: 2,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text('Unit: ', style: TextStyle(color: hintColor, fontSize: 14)),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: WorkoutState.allMeasurementUnits.map((unit) {
                      final bool isSel = _selectedUnit == unit;
                      return BouncingWidget(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedUnit = unit);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: isSel
                                ? (widget.isPremiumBlack
                                    ? widget.textColor
                                    : widget.scheme.primary)
                                : unselectedChip,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            unit,
                            style: TextStyle(
                              color: isSel
                                  ? (widget.isPremiumBlack
                                      ? (widget.isDark
                                          ? Colors.black
                                          : Colors.white)
                                      : widget.scheme.onPrimary)
                                  : widget.textColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        BouncingWidget(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              'Cancel',
              style: TextStyle(color: hintColor, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        BouncingWidget(
          onTap: () {
            final String name = _nameController.text.trim();
            if (name.isEmpty) {
              _shakeController.shake('Enter a measurement name');
              return;
            }
            widget.onAdd(name, _selectedUnit);
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              'Add',
              style: TextStyle(
                color: widget.textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecordMeasurementDialog extends StatefulWidget {
  final MeasurementCategory category;
  final bool isDark;
  final bool useMaterialYou;
  final bool isPremiumBlack;
  final ColorScheme scheme;
  final Color dialogBg;
  final Color textColor;
  final Color primaryColor;
  final Color invertedColor;
  final void Function(double value, String chosenUnit) onSave;

  const _RecordMeasurementDialog({
    required this.category,
    required this.isDark,
    required this.useMaterialYou,
    required this.isPremiumBlack,
    required this.scheme,
    required this.dialogBg,
    required this.textColor,
    required this.primaryColor,
    required this.invertedColor,
    required this.onSave,
  });

  @override
  State<_RecordMeasurementDialog> createState() =>
      _RecordMeasurementDialogState();
}

class _RecordMeasurementDialogState extends State<_RecordMeasurementDialog> {
  static final RegExp _decimalRe = RegExp(r'^\d*\.?\d*');
  static const double _maxMeasurementValue = 10000.0;
  late final TextEditingController _valueController;
  late String _selectedUnit;

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController();
    _selectedUnit = widget.category.unit;
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  void _switchDialogUnit(String nextUnit) {
    if (nextUnit.toLowerCase() == _selectedUnit.toLowerCase()) return;
    HapticFeedback.selectionClick();
    final double? typed = double.tryParse(_valueController.text.trim());
    if (typed != null && typed.isFinite && typed > 0 && typed <= _maxMeasurementValue) {
      final double? factor =
          WorkoutState.measurementConversionFactor(_selectedUnit, nextUnit);
      if (factor != null) {
        final double converted = typed * factor;
        if (converted.isFinite) {
          _valueController.text = WorkoutState.formatMeasurementValue(converted);
          _valueController.selection = TextSelection.collapsed(
            offset: _valueController.text.length,
          );
        }
      }
    }
    setState(() => _selectedUnit = nextUnit);
  }

  @override
  Widget build(BuildContext context) {
    final Color hintColor =
        widget.useMaterialYou ? widget.scheme.onSurfaceVariant : Colors.grey;
    final Color underlineColor =
        widget.useMaterialYou ? widget.scheme.outline : Colors.grey.shade600;
    final Color chipBg = !widget.isPremiumBlack
        ? widget.scheme.surfaceContainerHighest
        : (widget.isDark ? const Color(0xFF252529) : const Color(0xFFEBEBF0));

    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: PopupStaggerItem(
        index: 0,
        child: Text(
          'Record ${widget.category.name}',
          style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold),
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PopupStaggerItem(
            index: 1,
            child: TextField(
              controller: _valueController,
              style: TextStyle(
                color: widget.textColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              cursorColor: widget.textColor,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              maxLength: 7,
              inputFormatters: [
                FilteringTextInputFormatter.allow(_decimalRe),
              ],
              autofocus: true,
              decoration: InputDecoration(
                counterText: '',
                labelText: 'Value',
                labelStyle: TextStyle(color: hintColor),
                suffixText: _selectedUnit,
                suffixStyle: TextStyle(color: hintColor),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: underlineColor),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: widget.textColor, width: 2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          PopupStaggerItem(
            index: 2,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: WorkoutState.allMeasurementUnits.map((unit) {
                final bool sel =
                    _selectedUnit.toLowerCase() == unit.toLowerCase();
                return BouncingWidget(
                  onTap: () => _switchDialogUnit(unit),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: sel ? widget.primaryColor : chipBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      unit,
                      style: TextStyle(
                        color: sel ? widget.invertedColor : widget.textColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
      actions: [
        BouncingWidget(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              'Cancel',
              style: TextStyle(color: hintColor, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        BouncingWidget(
          onTap: () {
            final double? value =
                double.tryParse(_valueController.text.trim());
            if (value == null || !value.isFinite || value <= 0 || value > _maxMeasurementValue) {
              HapticFeedback.heavyImpact();
              return;
            }
            widget.onSave(value, _selectedUnit);
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              'Save',
              style: TextStyle(
                color: widget.textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
