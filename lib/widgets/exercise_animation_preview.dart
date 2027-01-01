import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/exercise_database.dart';
import '../models/workout_models.dart';
import '../state/workout_state.dart';
import 'bouncing_widget.dart';
import 'high_craft_transitions.dart';

enum ExerciseBodyType { male, female }

enum ExerciseMotionType {
  benchPress,
  inclinePress,
  chestFly,
  pushUp,
  dip,
  deadlift,
  bentRow,
  pullUp,
  latPulldown,
  seatedRow,
  hyperextension,
  overheadPress,
  lateralRaise,
  frontRaise,
  uprightRow,
  bicepCurl,
  tricepPushdown,
  overheadTricepExt,
  skullCrusher,
  squat,
  lunge,
  legExtension,
  legCurl,
  hipThrust,
  calfRaise,
  plank,
  crunch,
  legRaise,
  abWheel,
  woodchop,
  mountainClimber,
  kbSwing,
  farmersWalk,
  battleRopes,
  shrug,
  gluteKickback,
  hipAbduction,
  jumpingJacks,
  jumpRope,
  birdDog,
  hollowHold,
}

class ExercisePreviewSpec {
  final ExerciseMotionType motion;
  final Set<String> muscles;
  final bool isFrontView;

  const ExercisePreviewSpec({
    required this.motion,
    required this.muscles,
    this.isFrontView = false,
  });

  static const Map<String, String> _safeAliases = {
    'barbell back squat': 'Barbell Squat',
    'back squat': 'Barbell Squat',
    'squat': 'Barbell Squat',
    'squats': 'Barbell Squat',
    'standing calf raise': 'Calf Raise',
    'standing calf raises': 'Calf Raise',
    'calf raises': 'Calf Raise',
    'hamstring leg curl': 'Leg Curl',
    'lying leg curl': 'Leg Curl',
    'seated leg curl': 'Leg Curl',
    'leg curls': 'Leg Curl',
    'barbell bench press': 'Bench Press',
    'flat bench press': 'Bench Press',
    'flat barbell bench press': 'Bench Press',
    'machine leg press': 'Leg Press',
    'db bench press': 'Dumbbell Chest Press',
    'db chest press': 'Dumbbell Chest Press',
    'incline db press': 'Incline Dumbbell Press',
    'decline db press': 'Decline Dumbbell Press',
    'db shoulder press': 'Dumbbell Shoulder Press',
    'seated dumbbell shoulder press': 'Dumbbell Shoulder Press',
    'db row': 'Dumbbell Row',
    'one arm dumbbell row': 'Dumbbell Row',
    'single arm dumbbell row': 'Dumbbell Row',
    'db curl': 'Bicep Curl',
    'dumbbell curl': 'Bicep Curl',
    'barbell curl': 'Bicep Curl',
    'bicep curls': 'Bicep Curl',
    'hammer curls': 'Hammer Curl',
    'db lateral raise': 'Lateral Raise',
    'dumbbell lateral raise': 'Lateral Raise',
    'lateral raises': 'Lateral Raise',
    'rdl': 'Romanian Deadlift',
    'romanian deadlifts': 'Romanian Deadlift',
    'ohp': 'Overhead Press',
    'military press': 'Overhead Press',
    'shoulder press': 'Overhead Press',
    'pull up': 'Pull-Up',
    'pullup': 'Pull-Up',
    'pullups': 'Pull-Up',
    'chin up': 'Chin-Up',
    'chinup': 'Chin-Up',
    'push up': 'Push-Up',
    'pushup': 'Push-Up',
    'pushups': 'Push-Up',
    'lat pull down': 'Lat Pulldown',
    'tricep pushdowns': 'Tricep Pushdown',
    'triceps pushdown': 'Tricep Pushdown',
    'skull crushers': 'Skull Crusher',
    'face pulls': 'Face Pull',
    'dips': 'Chest Dip',
    'dip': 'Chest Dip',
    'leg extensions': 'Leg Extension',
    'shrugs': 'Barbell Shrug',
  };

  static String _normalizeName(String raw) => raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String _singularize(String w) {
    if (w.length > 4 && w.endsWith('ies')) {
      return '${w.substring(0, w.length - 3)}y';
    }
    if (w.length > 4 && w.endsWith('es') &&
        (w.endsWith('shes') || w.endsWith('ches') || w.endsWith('sses'))) {
      return w.substring(0, w.length - 2);
    }
    if (w.length > 3 && w.endsWith('s') && !w.endsWith('ss')) {
      return w.substring(0, w.length - 1);
    }
    return w;
  }

  /// Strictly matches [rawName] against [exerciseDatabase] or verified exact
  /// aliases so custom/unlisted workouts return `null` instead of a wrong animation.
  static ExerciseInfo? findByName(String rawName) {
    final String q = _normalizeName(rawName);
    if (q.isEmpty) return null;

    // 1. Exact normalized match
    for (final e in exerciseDatabase) {
      if (_normalizeName(e.name) == q) return e;
    }

    // 2. Verified safe alias match
    final String? aliasTarget = _safeAliases[q];
    if (aliasTarget != null) {
      for (final e in exerciseDatabase) {
        if (e.name == aliasTarget) return e;
      }
    }

    // 3. Exact singularized token-set equality (handles plurals & word order,
    //    never fuzzy-matches unrelated exercises like "Bench" -> "Decline Bench Press").
    final Set<String> qSet =
        q.split(' ').where((w) => w.isNotEmpty).map(_singularize).toSet();
    if (qSet.isEmpty) return null;
    for (final e in exerciseDatabase) {
      final Set<String> eSet = _normalizeName(e.name)
          .split(' ')
          .where((w) => w.isNotEmpty)
          .map(_singularize)
          .toSet();
      if (eSet.length == qSet.length && eSet.containsAll(qSet)) {
        return e;
      }
    }

    return null;
  }

  static ExercisePreviewSpec resolve(ExerciseInfo info) {
    final String n = info.name.toLowerCase();
    final String m = info.muscleGroups.toLowerCase();
    final Set<String> targetMuscles = {};

    if (m.contains('chest') || m.contains('pec')) targetMuscles.add('chest');
    if (m.contains('lat')) targetMuscles.add('lats');
    if (m.contains('upper back') || m.contains('mid back') || m.contains('lower back') || m.contains('trap') || m.contains('rotator')) {
      targetMuscles.add('back');
    }
    if (m.contains('delt') || m.contains('shoulder')) targetMuscles.add('shoulders');
    if (m.contains('bicep') || m.contains('brachialis')) targetMuscles.add('biceps');
    if (m.contains('tricep')) targetMuscles.add('triceps');
    if (m.contains('forearm') || m.contains('grip')) targetMuscles.add('forearms');
    if (m.contains('ab') || m.contains('core') || m.contains('oblique')) targetMuscles.add('core');
    if (m.contains('quad')) targetMuscles.add('quads');
    if (m.contains('hamstring')) targetMuscles.add('hamstrings');
    if (m.contains('glute')) targetMuscles.add('glutes');
    if (m.contains('calv')) targetMuscles.add('calves');
    if (m.contains('full body')) {
      targetMuscles.addAll(const ['chest', 'core', 'quads', 'shoulders']);
    }

    ExerciseMotionType motion;
    bool front = false;

    if (n.contains('incline bench') ||
        n.contains('decline bench') ||
        n.contains('incline dumbbell press') ||
        n.contains('decline dumbbell press') ||
        n.contains('incline dumbbell fly')) {
      motion = ExerciseMotionType.inclinePress;
    } else if (n.contains('bench press') ||
        n.contains('chest press') ||
        n.contains('svend press') ||
        n.contains('landmine press')) {
      motion = ExerciseMotionType.benchPress;
    } else if (n.contains('fly') || n.contains('pec deck') || n.contains('crossover')) {
      motion = ExerciseMotionType.chestFly;
      front = true;
    } else if (n.contains('shrug')) {
      motion = ExerciseMotionType.shrug;
      front = true;
    } else if (n.contains('kickback') && n.contains('glute')) {
      motion = ExerciseMotionType.gluteKickback;
    } else if (n.contains('kickback')) {
      motion = ExerciseMotionType.bentRow;
    } else if (n.contains('hip abduction') || n.contains('abduction')) {
      motion = ExerciseMotionType.hipAbduction;
      front = true;
    } else if (n.contains('jumping jack')) {
      motion = ExerciseMotionType.jumpingJacks;
      front = true;
    } else if (n.contains('jump rope')) {
      motion = ExerciseMotionType.jumpRope;
      front = true;
    } else if (n.contains('bird dog') || n.contains('superman')) {
      motion = ExerciseMotionType.birdDog;
    } else if (n.contains('hollow') || n.contains('flutter')) {
      motion = ExerciseMotionType.hollowHold;
    } else if (n.contains('high knee')) {
      motion = ExerciseMotionType.mountainClimber;
    } else if (n.contains('push-up') || n.contains('burpee') || n.contains('man maker')) {
      motion = ExerciseMotionType.pushUp;
    } else if (n.contains('dip')) {
      motion = ExerciseMotionType.dip;
    } else if (n.contains('deadlift') ||
        n.contains('clean') ||
        n.contains('rack pull') ||
        n.contains('good morning')) {
      motion = ExerciseMotionType.deadlift;
    } else if (n.contains('pull-up') || n.contains('chin-up')) {
      motion = ExerciseMotionType.pullUp;
      front = true;
    } else if (n.contains('pulldown')) {
      motion = ExerciseMotionType.latPulldown;
      front = true;
    } else if (n.contains('seated cable row') ||
        n.contains('single-arm cable row') ||
        n.contains('face pull') ||
        n.contains('rowing machine')) {
      motion = ExerciseMotionType.seatedRow;
    } else if (n.contains('row')) {
      if (n.contains('upright')) {
        motion = ExerciseMotionType.uprightRow;
        front = true;
      } else {
        motion = ExerciseMotionType.bentRow;
      }
    } else if (n.contains('hyperextension')) {
      motion = ExerciseMotionType.hyperextension;
    } else if (n.contains('overhead press') ||
        n.contains('shoulder press') ||
        n.contains('barbell press') ||
        n.contains('arnold press') ||
        n.contains('turkish get-up') ||
        n.contains('thruster')) {
      motion = ExerciseMotionType.overheadPress;
      front = true;
    } else if (n.contains('lateral raise') || n.contains('y-raise')) {
      motion = ExerciseMotionType.lateralRaise;
      front = true;
    } else if (n.contains('front raise')) {
      motion = ExerciseMotionType.frontRaise;
    } else if (n.contains('pushdown')) {
      motion = ExerciseMotionType.tricepPushdown;
    } else if (n.contains('overhead tricep')) {
      motion = ExerciseMotionType.overheadTricepExt;
    } else if (n.contains('skull crusher')) {
      motion = ExerciseMotionType.skullCrusher;
    } else if (n.contains('leg curl') || n.contains('nordic')) {
      motion = ExerciseMotionType.legCurl;
    } else if (n.contains('curl') && !n.contains('cable crunch')) {
      motion = ExerciseMotionType.bicepCurl;
    } else if (n.contains('leg extension')) {
      motion = ExerciseMotionType.legExtension;
    } else if (n.contains('hip thrust') || n.contains('glute bridge')) {
      motion = ExerciseMotionType.hipThrust;
    } else if (n.contains('calf raise')) {
      motion = ExerciseMotionType.calfRaise;
    } else if (n.contains('lunge') || n.contains('split squat') || n.contains('step-up')) {
      motion = ExerciseMotionType.lunge;
    } else if (n.contains('squat') || n.contains('leg press') || n.contains('box jump')) {
      motion = ExerciseMotionType.squat;
    } else if (n.contains('side plank') || n.contains('plank') || n.contains('pallof')) {
      motion = ExerciseMotionType.plank;
    } else if (n.contains('leg raise') || n.contains('knee raise') || n.contains('dead bug') || n.contains('v-up')) {
      motion = ExerciseMotionType.legRaise;
    } else if (n.contains('ab wheel')) {
      motion = ExerciseMotionType.abWheel;
    } else if (n.contains('woodchop')) {
      motion = ExerciseMotionType.woodchop;
      front = true;
    } else if (n.contains('mountain climber')) {
      motion = ExerciseMotionType.mountainClimber;
    } else if (n.contains('kettlebell swing')) {
      motion = ExerciseMotionType.kbSwing;
    } else if (n.contains('farmer')) {
      motion = ExerciseMotionType.farmersWalk;
      front = true;
    } else if (n.contains('battle rope')) {
      motion = ExerciseMotionType.battleRopes;
      front = true;
    } else if (n.contains('crunch') || n.contains('twist')) {
      motion = ExerciseMotionType.crunch;
    } else {
      motion = ExerciseMotionType.squat;
    }

    return ExercisePreviewSpec(
      motion: motion,
      muscles: targetMuscles,
      isFrontView: front,
    );
  }
}

/// Compact looping preview designed for the top of the workout long-press menu.
class InlineExercisePreview extends StatefulWidget {
  final WorkoutState appState;
  final ExerciseInfo exercise;
  final VoidCallback? onTapExpand;

  const InlineExercisePreview({
    super.key,
    required this.appState,
    required this.exercise,
    this.onTapExpand,
  });

  @override
  State<InlineExercisePreview> createState() => _InlineExercisePreviewState();
}

class _InlineExercisePreviewState extends State<InlineExercisePreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late ExerciseBodyType _bodyType;

  @override
  void initState() {
    super.initState();
    _bodyType = widget.appState.profileSex.toLowerCase() == 'female'
        ? ExerciseBodyType.female
        : ExerciseBodyType.male;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color canvasBg = isPremiumBlack
        ? (isDark ? const Color(0xFF0E0E10) : const Color(0xFFF3F4F6))
        : scheme.surfaceContainerLowest;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color highlight =
        isPremiumBlack ? const Color(0xFF38BDF8) : scheme.primary;
    final spec = ExercisePreviewSpec.resolve(widget.exercise);

    return GestureDetector(
      onTap: widget.onTapExpand,
      child: Container(
        height: 118,
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
        decoration: BoxDecoration(
          color: canvasBg,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, _) => CustomPaint(
                    painter: _ExerciseFigurePainter(
                      progress: _controller.value,
                      spec: spec,
                      bodyType: _bodyType,
                      bodyColor: isDark
                          ? const Color(0xFFE4E4E7)
                          : const Color(0xFF27272A),
                      equipColor: isDark
                          ? const Color(0xFF71717A)
                          : const Color(0xFF52525B),
                      floorColor: textColor.withValues(alpha: 0.12),
                      highlightColor: highlight,
                      isDark: isDark,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _bodyType = _bodyType == ExerciseBodyType.male
                        ? ExerciseBodyType.female
                        : ExerciseBodyType.male;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: textColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _bodyType == ExerciseBodyType.male ? 'M' : 'F',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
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

/// Opens a clean bottom sheet with animated Male / Female vector preview
/// of any exercise from [exerciseDatabase].
Future<void> showExercisePreviewSheet({
  required BuildContext context,
  required WorkoutState appState,
  required ExerciseInfo exercise,
  VoidCallback? onSelectExercise,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: craftSheetAnimationStyle,
    builder: (_) => _ExercisePreviewSheet(
      appState: appState,
      exercise: exercise,
      onSelectExercise: onSelectExercise,
    ),
  );
}

class _ExercisePreviewSheet extends StatefulWidget {
  final WorkoutState appState;
  final ExerciseInfo exercise;
  final VoidCallback? onSelectExercise;

  const _ExercisePreviewSheet({
    required this.appState,
    required this.exercise,
    this.onSelectExercise,
  });

  @override
  State<_ExercisePreviewSheet> createState() => _ExercisePreviewSheetState();
}

class _ExercisePreviewSheetState extends State<_ExercisePreviewSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late ExerciseBodyType _bodyType;
  bool _isPlaying = true;
  bool _slowMo = false;

  @override
  void initState() {
    super.initState();
    _bodyType = widget.appState.profileSex.toLowerCase() == 'female'
        ? ExerciseBodyType.female
        : ExerciseBodyType.male;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlay() {
    HapticFeedback.selectionClick();
    setState(() {
      _isPlaying = !_isPlaying;
      if (_isPlaying) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    });
  }

  void _toggleSpeed() {
    HapticFeedback.selectionClick();
    setState(() {
      _slowMo = !_slowMo;
      final double progress = _controller.value;
      _controller.duration = Duration(milliseconds: _slowMo ? 4400 : 2400);
      if (_isPlaying) {
        _controller.forward(from: progress);
        _controller.repeat();
      }
    });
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
    final Color canvasBg = isPremiumBlack
        ? (isDark ? const Color(0xFF0A0A0C) : const Color(0xFFF3F4F6))
        : scheme.surfaceContainerLowest;
    final Color chipBg = isPremiumBlack
        ? (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06))
        : scheme.surfaceContainerHighest;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color accent =
        isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
    final Color onAccent =
        isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;
    final Color muscleHighlight =
        isPremiumBlack ? const Color(0xFF38BDF8) : scheme.primary;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;
    final ExercisePreviewSpec spec =
        ExercisePreviewSpec.resolve(widget.exercise);

    final double maxH = MediaQuery.sizeOf(context).height * 0.90;

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(20, 10, 20, bottomPad + 20),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: subTextColor.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.exercise.name,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.exercise.category,
                      style: TextStyle(
                        color: subTextColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              // Male / Female body toggle
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: chipBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final entry in const [
                      (ExerciseBodyType.male, 'Male', Icons.male_rounded),
                      (ExerciseBodyType.female, 'Female', Icons.female_rounded),
                    ])
                      BouncingWidget(
                        key: Key('preview_body_${entry.$1.name}'),
                        pressedScale: 0.94,
                        releaseOvershoot: 1.0,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _bodyType = entry.$1);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _bodyType == entry.$1
                                ? accent
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                entry.$3,
                                size: 15,
                                color: _bodyType == entry.$1
                                    ? onAccent
                                    : subTextColor,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                entry.$2,
                                style: TextStyle(
                                  color: _bodyType == entry.$1
                                      ? onAccent
                                      : textColor,
                                  fontSize: 12,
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
            ],
          ),
          const SizedBox(height: 14),

          // Animated figure canvas
          Container(
            height: 256,
            decoration: BoxDecoration(
              color: canvasBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: textColor.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => CustomPaint(
                        key: ValueKey('exercise_anim_${_bodyType.name}'),
                        painter: _ExerciseFigurePainter(
                          progress: _controller.value,
                          spec: spec,
                          bodyType: _bodyType,
                          bodyColor: isDark
                              ? const Color(0xFFE4E4E7)
                              : const Color(0xFF27272A),
                          equipColor: isDark
                              ? const Color(0xFF71717A)
                              : const Color(0xFF52525B),
                          floorColor: textColor.withValues(alpha: 0.12),
                          highlightColor: muscleHighlight,
                          isDark: isDark,
                        ),
                      ),
                    ),
                  ),
                ),
                // Top-left view badge
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: textColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      spec.isFrontView ? 'Front view' : 'Side view',
                      style: TextStyle(
                        color: subTextColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                // Bottom-right playback controls
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BouncingWidget(
                        key: const Key('preview_speed_btn'),
                        onTap: _toggleSpeed,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: textColor.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _slowMo ? '0.5×' : '1×',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      BouncingWidget(
                        key: const Key('preview_play_btn'),
                        onTap: _togglePlay,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: textColor.withValues(alpha: 0.11),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: textColor,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.exercise.muscleGroups
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .map(
                  (muscle) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: muscleHighlight.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      muscle,
                      style: TextStyle(
                        color: muscleHighlight,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Text(
            widget.exercise.description,
            style: TextStyle(
              color: subTextColor,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (widget.onSelectExercise != null) ...[
            const SizedBox(height: 16),
            BouncingWidget(
              key: const Key('preview_use_exercise_btn'),
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.pop(context);
                widget.onSelectExercise!();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Center(
                  child: Text(
                    'Use Exercise',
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
        ],
      ),
      ),
    );
  }
}

class _ExerciseFigurePainter extends CustomPainter {
  final double progress;
  final ExercisePreviewSpec spec;
  final ExerciseBodyType bodyType;
  final Color bodyColor;
  final Color equipColor;
  final Color floorColor;
  final Color highlightColor;
  final bool isDark;

  _ExerciseFigurePainter({
    required this.progress,
    required this.spec,
    required this.bodyType,
    required this.bodyColor,
    required this.equipColor,
    required this.floorColor,
    required this.highlightColor,
    required this.isDark,
  });

  /// Smooth sinusoidal rep phase: 0 -> 1 -> 0 over one full cycle.
  double get _phase => 0.5 - 0.5 * math.cos(progress * 2.0 * math.pi);

  bool get _isFemale => bodyType == ExerciseBodyType.female;

  double get _glowAlpha => 0.25 + 0.50 * _phase;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width * 0.5;
    final double floorY = size.height * 0.84;

    // Subtle ground grid / floor line
    final Paint floorPaint = Paint()
      ..color = floorColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.14, floorY),
      Offset(size.width * 0.86, floorY),
      floorPaint,
    );

    final double s = math.min(size.width, size.height) * 0.0042;
    if (spec.isFrontView) {
      _paintFrontView(canvas, cx, floorY, s, _phase);
    } else {
      _paintSideView(canvas, cx, floorY, s, _phase);
    }
  }

  void _capsule(
    Canvas canvas,
    Offset a,
    Offset b,
    double width,
    Color color, {
    bool glow = false,
  }) {
    if (glow) {
      // Layered translucent strokes give a crisp soft halo with zero offscreen MaskFilter.blur cost.
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = highlightColor.withValues(alpha: _glowAlpha * 0.14)
          ..strokeWidth = width * 2.35
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = highlightColor.withValues(alpha: _glowAlpha * 0.28)
          ..strokeWidth = width * 1.55
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void _muscleDot(Canvas canvas, Offset pos, double radius) {
    canvas.drawCircle(
      pos,
      radius * 1.85,
      Paint()..color = highlightColor.withValues(alpha: _glowAlpha * 0.12),
    );
    canvas.drawCircle(
      pos,
      radius * 1.25,
      Paint()..color = highlightColor.withValues(alpha: _glowAlpha * 0.24),
    );
    canvas.drawCircle(
      pos,
      radius * 0.85,
      Paint()..color = highlightColor.withValues(alpha: _glowAlpha * 0.38),
    );
  }

  void _head(
    Canvas canvas,
    Offset center,
    double r, {
    required bool front,
    double facingSign = 1.0,
  }) {
    canvas.drawCircle(center, r, Paint()..color = bodyColor);
    if (_isFemale) {
      // Clean athletic ponytail / hair silhouette distinguishing the female figure
      if (front) {
        final Path hair = Path()
          ..addArc(
            Rect.fromCircle(center: center.translate(0, -r * 0.1), radius: r * 1.06),
            math.pi * 1.08,
            math.pi * 0.84,
          );
        canvas.drawPath(
          hair,
          Paint()
            ..color = bodyColor.withValues(alpha: 0.92)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.45
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: center.translate(r * 0.72, r * 0.35),
            width: r * 0.75,
            height: r * 1.15,
          ),
          Paint()..color = bodyColor.withValues(alpha: 0.9),
        );
      } else {
        final Offset ponyBase = center.translate(-facingSign * r * 0.85, -r * 0.15);
        final Offset ponyTip = center.translate(-facingSign * r * 1.75, r * 0.75);
        canvas.drawLine(
          ponyBase,
          ponyTip,
          Paint()
            ..color = bodyColor
            ..strokeWidth = r * 0.72
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _bench(Canvas canvas, Offset start, Offset end, double floorY, double s) {
    final Paint benchPaint = Paint()
      ..color = equipColor
      ..strokeWidth = 7 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(start, end, benchPaint);
    canvas.drawLine(
      Offset(start.dx + 10 * s, start.dy),
      Offset(start.dx + 10 * s, floorY),
      Paint()
        ..color = equipColor.withValues(alpha: 0.8)
        ..strokeWidth = 4 * s,
    );
    canvas.drawLine(
      Offset(end.dx - 10 * s, end.dy),
      Offset(end.dx - 10 * s, floorY),
      Paint()
        ..color = equipColor.withValues(alpha: 0.8)
        ..strokeWidth = 4 * s,
    );
  }

  void _dumbbell(Canvas canvas, Offset pos, double s, {double angle = 0.0}) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle);
    final Paint p = Paint()..color = equipColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 16 * s, height: 9 * s),
        Radius.circular(2.5 * s),
      ),
      p,
    );
    canvas.drawCircle(Offset.zero, 2.2 * s, Paint()..color = bodyColor);
    canvas.restore();
  }

  void _barbellFront(Canvas canvas, Offset leftHand, Offset rightHand, double s) {
    final double extend = 26 * s;
    final Offset l = Offset(leftHand.dx - extend, leftHand.dy);
    final Offset r = Offset(rightHand.dx + extend, rightHand.dy);
    canvas.drawLine(
      l,
      r,
      Paint()
        ..color = equipColor
        ..strokeWidth = 3.6 * s
        ..strokeCap = StrokeCap.round,
    );
    for (final end in [l, r]) {
      final double dir = end == l ? -1.0 : 1.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: end.translate(dir * -4 * s, 0),
            width: 7 * s,
            height: 28 * s,
          ),
          Radius.circular(2 * s),
        ),
        Paint()..color = equipColor,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: end.translate(dir * 3 * s, 0),
            width: 5 * s,
            height: 20 * s,
          ),
          Radius.circular(2 * s),
        ),
        Paint()..color = equipColor.withValues(alpha: 0.78),
      );
    }
  }

  void _plateSide(Canvas canvas, Offset center, double s, {double radius = 15}) {
    canvas.drawCircle(
      center,
      radius * s,
      Paint()..color = equipColor.withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      center,
      (radius * 0.32) * s,
      Paint()..color = isDark ? const Color(0xFF18181B) : const Color(0xFFE4E4E7),
    );
  }

  void _sculptedFrontTorso(
    Canvas canvas,
    double cx,
    double shoulderY,
    double waistY,
    double hipY,
    double s,
  ) {
    final double shoulderHalf = (_isFemale ? 21.0 : 27.5) * s;
    final double waistHalf = (_isFemale ? 11.8 : 18.0) * s;
    final double hipHalf = (_isFemale ? 20.5 : 17.5) * s;

    final Path torso = Path()
      ..moveTo(cx - shoulderHalf, shoulderY)
      ..quadraticBezierTo(cx, shoulderY - 6 * s, cx + shoulderHalf, shoulderY)
      ..cubicTo(
        cx + shoulderHalf * 0.95,
        (shoulderY + waistY) * 0.55,
        cx + waistHalf * 1.15,
        waistY - 4 * s,
        cx + waistHalf,
        waistY,
      )
      ..quadraticBezierTo(
        cx + hipHalf * 1.06,
        (waistY + hipY) * 0.55,
        cx + hipHalf,
        hipY,
      )
      ..quadraticBezierTo(cx, hipY + 9 * s, cx - hipHalf, hipY)
      ..quadraticBezierTo(
        cx - hipHalf * 1.06,
        (waistY + hipY) * 0.55,
        cx - waistHalf,
        waistY,
      )
      ..cubicTo(
        cx - waistHalf * 1.15,
        waistY - 4 * s,
        cx - shoulderHalf * 0.95,
        (shoulderY + waistY) * 0.55,
        cx - shoulderHalf,
        shoulderY,
      )
      ..close();

    canvas.drawPath(torso, Paint()..color = bodyColor);

    if (spec.muscles.contains('chest')) {
      _muscleDot(canvas, Offset(cx - shoulderHalf * 0.36, shoulderY + 13 * s), 9 * s);
      _muscleDot(canvas, Offset(cx + shoulderHalf * 0.36, shoulderY + 13 * s), 9 * s);
    }
    if (spec.muscles.contains('lats')) {
      _muscleDot(canvas, Offset(cx - shoulderHalf * 0.72, shoulderY + 26 * s), 9 * s);
      _muscleDot(canvas, Offset(cx + shoulderHalf * 0.72, shoulderY + 26 * s), 9 * s);
    }
    if (spec.muscles.contains('core')) {
      _muscleDot(canvas, Offset(cx, (shoulderY + hipY) * 0.58), 11 * s);
    }
    if (spec.muscles.contains('shoulders')) {
      _muscleDot(canvas, Offset(cx - shoulderHalf * 0.96, shoulderY + 3 * s), 7.5 * s);
      _muscleDot(canvas, Offset(cx + shoulderHalf * 0.96, shoulderY + 3 * s), 7.5 * s);
    }
  }

  void _paintFrontView(
    Canvas canvas,
    double cx,
    double floorY,
    double s,
    double p,
  ) {
    final double shHalf = (_isFemale ? 21.0 : 27.5) * s;
    final double hipHalf = (_isFemale ? 14.5 : 12.5) * s;
    final double armW = (_isFemale ? 8.2 : 10.5) * s;
    final double legW = (_isFemale ? 11.2 : 12.5) * s;

    // Pull-up bar / cable overhead for pull-up & lat pulldown
    double bodyDrop = 0.0;
    if (spec.motion == ExerciseMotionType.pullUp) {
      final double barY = floorY - 178 * s;
      canvas.drawLine(
        Offset(cx - 58 * s, barY),
        Offset(cx + 58 * s, barY),
        Paint()
          ..color = equipColor
          ..strokeWidth = 5 * s
          ..strokeCap = StrokeCap.round,
      );
      bodyDrop = (1.0 - p) * 34 * s;
    }

    final bool seated = spec.motion == ExerciseMotionType.latPulldown;
    final double hipY = floorY - (seated ? 52 : 76) * s + bodyDrop;
    final double waistY = hipY - 22 * s;
    final double shoulderY = hipY - 58 * s;
    final double headY = shoulderY - 23 * s;

    if (seated) {
      final double barY = shoulderY - 46 * s + p * 42 * s;
      canvas.drawLine(
        Offset(cx - 52 * s, barY),
        Offset(cx + 52 * s, barY),
        Paint()
          ..color = equipColor
          ..strokeWidth = 4 * s
          ..strokeCap = StrokeCap.round,
      );
      _bench(canvas, Offset(cx - 24 * s, hipY + 12 * s), Offset(cx + 24 * s, hipY + 12 * s), floorY, s);
    }

    // Legs (tucked cleanly into the pelvis so hips flow smoothly into thighs)
    final double spread = spec.motion == ExerciseMotionType.hipAbduction
        ? p * 24 * s
        : (spec.motion == ExerciseMotionType.jumpingJacks ? p * 22 * s : 0.0);
    final double hop = (spec.motion == ExerciseMotionType.jumpingJacks ||
            spec.motion == ExerciseMotionType.jumpRope)
        ? p * 12 * s
        : 0.0;
    for (final side in const [-1.0, 1.0]) {
      final Offset hip = Offset(cx + side * (hipHalf * 0.86), hipY - 2 * s - hop);
      final Offset knee = seated
          ? Offset(cx + side * (hipHalf + 10 * s), hipY + 14 * s)
          : Offset(cx + side * (hipHalf + 1 * s + spread * 0.55), floorY - 38 * s + bodyDrop * 0.5 - hop);
      final Offset foot = seated
          ? Offset(cx + side * (hipHalf + 10 * s), floorY - 4 * s)
          : Offset(
              cx + side * (hipHalf + 3 * s + spread),
              (spec.motion == ExerciseMotionType.pullUp
                      ? floorY - 12 * s + bodyDrop * 0.6
                      : floorY - 4 * s) -
                  hop,
            );
      _capsule(
        canvas,
        hip,
        knee,
        legW * 1.08,
        bodyColor,
        glow: spec.muscles.contains('quads') ||
            (spec.motion == ExerciseMotionType.hipAbduction && spec.muscles.contains('glutes')),
      );
      _capsule(canvas, knee, foot, legW * 0.82, bodyColor, glow: spec.muscles.contains('calves'));
    }

    // Neck bridge connecting shoulders to head seamlessly
    _capsule(
      canvas,
      Offset(cx, shoulderY - 2 * s - hop),
      Offset(cx, headY + 10 * s - hop),
      (_isFemale ? 8.2 : 10.2) * s,
      bodyColor,
    );
    _sculptedFrontTorso(canvas, cx, shoulderY - hop, waistY - hop, hipY - hop, s);
    _head(canvas, Offset(cx, headY - hop), (_isFemale ? 13.5 : 14.5) * s, front: true);

    // Arms per front-view motion
    for (final side in const [-1.0, 1.0]) {
      final double shrugLift = spec.motion == ExerciseMotionType.shrug ? p * 12 * s : 0.0;
      final Offset sh = Offset(cx + side * shHalf, shoulderY + 3 * s - shrugLift - hop);
      late Offset el;
      late Offset hand;
      final bool bicepGlow = spec.muscles.contains('biceps');
      final bool tricepGlow = spec.muscles.contains('triceps');

      switch (spec.motion) {
        case ExerciseMotionType.lateralRaise:
          final double angle = 0.18 + p * 1.32;
          el = sh + Offset(side * math.sin(angle) * 28 * s, math.cos(angle) * 28 * s);
          hand = el + Offset(side * math.sin(angle + 0.08) * 26 * s, math.cos(angle + 0.08) * 26 * s);
          _dumbbell(canvas, hand, s, angle: side * angle);
        case ExerciseMotionType.overheadPress:
          final double lift = p * 44 * s;
          el = sh + Offset(side * (20 - p * 6) * s, (6 - lift * 0.65) * s);
          hand = el + Offset(side * (-2 + p * 2) * s, (-24 - lift * 0.35) * s);
          _dumbbell(canvas, hand, s);
        case ExerciseMotionType.chestFly:
          final double open = (1.0 - p);
          el = sh + Offset(side * (10 + open * 26) * s, (12 + open * 6) * s);
          hand = el + Offset(side * (-10 + open * 20) * s, (16 - open * 10) * s);
          _dumbbell(canvas, hand, s);
        case ExerciseMotionType.uprightRow:
          final double lift = p * 34 * s;
          el = sh + Offset(side * (10 + p * 18) * s, (26 - lift * 0.9) * s);
          hand = Offset(cx + side * 9 * s, sh.dy + 46 * s - lift);
        case ExerciseMotionType.pullUp:
          final double barY = floorY - 178 * s;
          hand = Offset(cx + side * 36 * s, barY);
          el = Offset(cx + side * (shHalf + 18 * s - p * 6 * s), (sh.dy + barY) * 0.54);
        case ExerciseMotionType.latPulldown:
          final double barY = shoulderY - 46 * s + p * 42 * s;
          hand = Offset(cx + side * 38 * s, barY);
          el = Offset(cx + side * (shHalf + 16 * s), barY + (22 - p * 4) * s);
        case ExerciseMotionType.woodchop:
          final double swing = (p - 0.5) * 2.0;
          el = sh + Offset(side * 12 * s + swing * 18 * s, 16 * s - swing * 12 * s);
          hand = Offset(cx + swing * 32 * s, sh.dy + 22 * s - swing * 24 * s);
        case ExerciseMotionType.battleRopes:
          final double wave = side > 0 ? p : (1.0 - p);
          el = sh + Offset(side * 14 * s, 22 * s - wave * 12 * s);
          hand = el + Offset(side * 6 * s, 16 * s - wave * 18 * s);
          canvas.drawLine(
            hand,
            Offset(hand.dx + side * 26 * s, floorY),
            Paint()
              ..color = equipColor
              ..strokeWidth = 3.5 * s
              ..strokeCap = StrokeCap.round,
          );
        case ExerciseMotionType.farmersWalk:
          final double sway = (p - 0.5) * 6 * s * side;
          el = sh + Offset(side * 8 * s, 26 * s + sway * 0.3);
          hand = el + Offset(side * 2 * s, 26 * s);
          _dumbbell(canvas, hand, s);
        case ExerciseMotionType.shrug:
          el = sh + Offset(side * 8 * s, 26 * s);
          hand = el + Offset(side * 2 * s, 24 * s);
          _dumbbell(canvas, hand, s);
        case ExerciseMotionType.jumpingJacks:
          final double angle = 0.20 + p * 2.55;
          el = sh + Offset(side * math.sin(angle) * 28 * s, math.cos(angle) * 28 * s);
          hand = el + Offset(side * math.sin(angle) * 26 * s, math.cos(angle) * 26 * s);
        case ExerciseMotionType.jumpRope:
          final double swirl = math.sin(progress * 2 * math.pi) * 6 * s;
          el = sh + Offset(side * 12 * s, 22 * s);
          hand = el + Offset(side * 14 * s, 6 * s + swirl);
        case ExerciseMotionType.hipAbduction:
          el = sh + Offset(side * 12 * s, 22 * s);
          hand = el + Offset(-side * 4 * s, 18 * s);
        default:
          el = sh + Offset(side * 10 * s, 26 * s);
          hand = el + Offset(side * 4 * s, 24 * s);
      }

      _capsule(canvas, sh, el, armW, bodyColor, glow: tricepGlow);
      _capsule(canvas, el, hand, armW * 0.84, bodyColor, glow: bicepGlow);
    }

    if (spec.motion == ExerciseMotionType.uprightRow) {
      _barbellFront(
        canvas,
        Offset(cx - 10 * s, shoulderY + 49 * s - p * 34 * s),
        Offset(cx + 10 * s, shoulderY + 49 * s - p * 34 * s),
        s,
      );
    }
  }

  void _paintSideView(
    Canvas canvas,
    double cx,
    double floorY,
    double s,
    double p,
  ) {
    final double torsoW = (_isFemale ? 15.0 : 19.5) * s;
    final double armW = (_isFemale ? 8.2 : 10.5) * s;
    final double legW = (_isFemale ? 11.4 : 13.0) * s;
    final double headR = (_isFemale ? 13.2 : 14.2) * s;

    switch (spec.motion) {
      case ExerciseMotionType.benchPress:
      case ExerciseMotionType.inclinePress:
      case ExerciseMotionType.skullCrusher:
        final bool incline = spec.motion == ExerciseMotionType.inclinePress;
        final Offset benchL = Offset(cx - 58 * s, floorY - 38 * s - (incline ? 22 * s : 0));
        final Offset benchR = Offset(cx + 50 * s, floorY - 38 * s);
        _bench(canvas, benchL, benchR, floorY, s);

        final Offset hip = Offset(cx + 10 * s, floorY - 46 * s);
        final Offset sh = incline
            ? Offset(cx - 32 * s, floorY - 68 * s)
            : Offset(cx - 32 * s, floorY - 46 * s);
        final Offset knee = Offset(cx + 42 * s, floorY - 44 * s);
        final Offset foot = Offset(cx + 46 * s, floorY - 4 * s);
        final Offset headPos = sh + (incline ? Offset(-16 * s, -11 * s) : Offset(-18 * s, 0));

        _capsule(canvas, hip, knee, legW, bodyColor);
        _capsule(canvas, knee, foot, legW * 0.78, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: spec.muscles.contains('chest'));
        _head(canvas, headPos, headR, front: false, facingSign: 1);

        late Offset el;
        late Offset hand;
        if (spec.motion == ExerciseMotionType.skullCrusher) {
          el = sh + Offset(2 * s, -26 * s);
          hand = el + Offset((-18 + p * 18) * s, (4 - p * 28) * s);
        } else {
          final double pressH = p * 38 * s;
          hand = sh + Offset(4 * s, -18 * s - pressH);
          el = sh + Offset(-12 * s + p * 12 * s, -2 * s - pressH * 0.45);
        }
        _capsule(canvas, sh, el, armW, bodyColor, glow: spec.muscles.contains('triceps'));
        _capsule(canvas, el, hand, armW * 0.82, bodyColor);
        _plateSide(canvas, hand, s, radius: 13);

      case ExerciseMotionType.pushUp:
      case ExerciseMotionType.mountainClimber:
      case ExerciseMotionType.plank:
        final bool push = spec.motion == ExerciseMotionType.pushUp;
        final double drop = push ? (1.0 - p) * 26 * s : 0.0;
        final Offset foot = Offset(cx - 64 * s, floorY - 5 * s);
        final Offset hip = Offset(cx - 4 * s, floorY - 34 * s + drop * 0.55);
        final Offset sh = Offset(cx + 40 * s, floorY - 42 * s + drop);
        final Offset hand = Offset(cx + 44 * s, floorY - 4 * s);
        final Offset head = sh + Offset(18 * s, -4 * s);

        if (spec.motion == ExerciseMotionType.mountainClimber) {
          final Offset kneeDrive = Offset(cx - 12 * s + p * 34 * s, floorY - 22 * s);
          _capsule(canvas, hip, kneeDrive, legW, bodyColor, glow: true);
          _capsule(canvas, kneeDrive, Offset(kneeDrive.dx - 16 * s, floorY - 6 * s), legW * 0.78, bodyColor);
        }
        final Offset knee = Offset((hip.dx + foot.dx) * 0.5, (hip.dy + foot.dy) * 0.5);
        _capsule(canvas, hip, knee, legW, bodyColor);
        _capsule(canvas, knee, foot, legW * 0.78, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: spec.muscles.contains('core') || spec.muscles.contains('chest'));
        final Offset el = spec.motion == ExerciseMotionType.plank
            ? Offset(sh.dx + 4 * s, floorY - 5 * s)
            : Offset(sh.dx - (push ? (1.0 - p) * 16 * s : 0), (sh.dy + hand.dy) * 0.52);
        _capsule(canvas, sh, el, armW, bodyColor, glow: spec.muscles.contains('triceps'));
        _capsule(canvas, el, spec.motion == ExerciseMotionType.plank ? hand.translate(16 * s, 0) : hand, armW * 0.8, bodyColor);
        _head(canvas, head, headR, front: false, facingSign: 1);

      case ExerciseMotionType.deadlift:
      case ExerciseMotionType.bentRow:
      case ExerciseMotionType.kbSwing:
      case ExerciseMotionType.hyperextension:
        final bool isRow = spec.motion == ExerciseMotionType.bentRow;
        final bool isSwing = spec.motion == ExerciseMotionType.kbSwing;
        final double hinge = isRow ? 0.78 : (1.0 - p);
        final Offset foot = Offset(cx, floorY - 4 * s);
        final Offset knee = Offset(cx + hinge * 8 * s, floorY - 40 * s);
        final Offset hip = Offset(cx - hinge * 22 * s, floorY - 76 * s + hinge * 6 * s);
        final Offset sh = Offset(
          hip.dx + (18 + hinge * 38) * s,
          hip.dy - (54 - hinge * 32) * s,
        );
        final Offset head = sh + Offset(8 * s + hinge * 10 * s, -16 * s + hinge * 8 * s);
        _capsule(canvas, hip, knee, legW, bodyColor, glow: spec.muscles.contains('glutes'));
        _capsule(canvas, knee, foot, legW * 0.78, bodyColor, glow: spec.muscles.contains('hamstrings'));
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: spec.muscles.contains('back'));
        _head(canvas, head, headR, front: false, facingSign: 1);

        if (isRow) {
          final Offset hand = Offset(sh.dx + 4 * s, sh.dy + 42 * s - p * 32 * s);
          final Offset el = Offset(sh.dx - p * 18 * s, sh.dy + 22 * s - p * 18 * s);
          _capsule(canvas, sh, el, armW, bodyColor, glow: spec.muscles.contains('lats'));
          _capsule(canvas, el, hand, armW * 0.82, bodyColor);
          _plateSide(canvas, hand, s, radius: 11);
        } else if (isSwing) {
          final Offset hand = sh + Offset((12 + p * 36) * s, (40 - p * 44) * s);
          _capsule(canvas, sh, hand, armW * 0.9, bodyColor);
          canvas.drawCircle(hand.translate(4 * s, 4 * s), 7 * s, Paint()..color = equipColor);
        } else {
          final Offset hand = Offset(cx + 16 * s, floorY - 68 * s + hinge * 46 * s);
          _capsule(canvas, sh, hand, armW * 0.9, bodyColor);
          _plateSide(canvas, hand, s, radius: 15);
        }

      case ExerciseMotionType.hipThrust:
        final Offset benchL = Offset(cx - 56 * s, floorY - 38 * s);
        final Offset benchR = Offset(cx - 26 * s, floorY - 38 * s);
        _bench(canvas, benchL, benchR, floorY, s);
        final Offset sh = Offset(cx - 32 * s, floorY - 46 * s);
        final Offset hip = Offset(cx + 8 * s, floorY - 14 * s - p * 32 * s);
        final Offset knee = Offset(cx + 42 * s, floorY - 42 * s);
        final Offset foot = Offset(cx + 44 * s, floorY - 4 * s);
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: spec.muscles.contains('glutes'));
        _capsule(canvas, hip, knee, legW, bodyColor, glow: spec.muscles.contains('glutes'));
        _capsule(canvas, knee, foot, legW * 0.78, bodyColor);
        _head(canvas, sh + Offset(-16 * s, -8 * s), headR, front: false, facingSign: 1);
        _plateSide(canvas, hip.translate(0, -10 * s), s, radius: 13);

      case ExerciseMotionType.bicepCurl:
      case ExerciseMotionType.frontRaise:
      case ExerciseMotionType.tricepPushdown:
      case ExerciseMotionType.overheadTricepExt:
      case ExerciseMotionType.calfRaise:
        final double heelLift = spec.motion == ExerciseMotionType.calfRaise ? p * 14 * s : 0.0;
        final Offset foot = Offset(cx + 4 * s, floorY - 4 * s);
        final Offset ankle = Offset(cx - 2 * s, floorY - 6 * s - heelLift);
        final Offset knee = Offset(cx, floorY - 42 * s - heelLift);
        final Offset hip = Offset(cx - 2 * s, floorY - 78 * s - heelLift);
        final Offset sh = Offset(cx, floorY - 134 * s - heelLift);
        final Offset head = Offset(cx + 2 * s, sh.dy - 22 * s);

        _capsule(canvas, hip, knee, legW, bodyColor);
        _capsule(canvas, knee, ankle, legW * 0.78, bodyColor, glow: spec.muscles.contains('calves'));
        _capsule(canvas, ankle, foot.translate(10 * s, 0), legW * 0.52, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor);
        _head(canvas, head, headR, front: false, facingSign: 1);

        late Offset el;
        late Offset hand;
        if (spec.motion == ExerciseMotionType.bicepCurl) {
          el = sh + Offset(2 * s, 28 * s);
          final double a = 0.25 + p * 2.1;
          hand = el + Offset(math.sin(a) * 26 * s, math.cos(a) * 26 * s);
          _dumbbell(canvas, hand, s);
        } else if (spec.motion == ExerciseMotionType.frontRaise) {
          final double a = 0.15 + p * 1.38;
          el = sh + Offset(math.sin(a) * 26 * s, math.cos(a) * 26 * s);
          hand = el + Offset(math.sin(a) * 24 * s, math.cos(a) * 24 * s);
          _dumbbell(canvas, hand, s);
        } else if (spec.motion == ExerciseMotionType.tricepPushdown) {
          el = sh + Offset(12 * s, 24 * s);
          hand = el + Offset(22 * s - p * 10 * s, -12 * s + p * 38 * s);
          canvas.drawLine(
            Offset(hand.dx + 8 * s, sh.dy - 42 * s),
            hand,
            Paint()
              ..color = equipColor
              ..strokeWidth = 2.5 * s,
          );
        } else if (spec.motion == ExerciseMotionType.overheadTricepExt) {
          el = sh + Offset(4 * s, -28 * s);
          hand = el + Offset((-20 + p * 20) * s, (-2 + -p * 24) * s);
          _dumbbell(canvas, hand, s);
        } else {
          el = sh + Offset(4 * s, 26 * s);
          hand = el + Offset(2 * s, 24 * s);
        }
        _capsule(canvas, sh, el, armW, bodyColor, glow: spec.muscles.contains('triceps'));
        _capsule(canvas, el, hand, armW * 0.82, bodyColor, glow: spec.muscles.contains('biceps'));

      case ExerciseMotionType.legExtension:
      case ExerciseMotionType.legCurl:
        _bench(canvas, Offset(cx - 42 * s, floorY - 38 * s), Offset(cx + 12 * s, floorY - 38 * s), floorY, s);
        final Offset hip = Offset(cx - 10 * s, floorY - 46 * s);
        final Offset sh = Offset(cx - 20 * s, floorY - 98 * s);
        final Offset knee = Offset(cx + 18 * s, floorY - 46 * s);
        final double kick = spec.motion == ExerciseMotionType.legExtension
            ? (1.0 - p) * 1.35
            : p * 1.35;
        final Offset foot = knee + Offset(math.cos(kick) * 38 * s, math.sin(kick) * 38 * s);
        _capsule(canvas, hip, sh, torsoW, bodyColor);
        _head(canvas, sh + Offset(0, -22 * s), headR, front: false, facingSign: 1);
        _capsule(canvas, hip, knee, legW, bodyColor, glow: spec.muscles.contains('quads'));
        _capsule(canvas, knee, foot, legW * 0.78, bodyColor, glow: spec.muscles.contains('hamstrings'));
        _capsule(canvas, sh, Offset(cx - 2 * s, floorY - 48 * s), armW * 0.85, bodyColor);

      case ExerciseMotionType.seatedRow:
        final Offset foot = Offset(cx + 46 * s, floorY - 22 * s);
        final Offset hip = Offset(cx - 16 * s, floorY - 18 * s);
        final Offset knee = Offset(cx + 18 * s, floorY - 24 * s);
        final Offset sh = Offset(cx - 20 * s + (1.0 - p) * 12 * s, floorY - 72 * s);
        final Offset hand = Offset(cx + 34 * s - p * 38 * s, floorY - 52 * s);
        final Offset el = Offset(sh.dx - p * 16 * s, sh.dy + 22 * s);
        canvas.drawLine(
          Offset(cx + 76 * s, floorY - 52 * s),
          hand,
          Paint()
            ..color = equipColor
            ..strokeWidth = 2.8 * s,
        );
        _capsule(canvas, hip, knee, legW, bodyColor);
        _capsule(canvas, knee, foot, legW * 0.78, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: spec.muscles.contains('back'));
        _head(canvas, sh + Offset(2 * s, -22 * s), headR, front: false, facingSign: 1);
        _capsule(canvas, sh, el, armW, bodyColor, glow: spec.muscles.contains('lats'));
        _capsule(canvas, el, hand, armW * 0.82, bodyColor);

      case ExerciseMotionType.dip:
        final double drop = p * 26 * s;
        canvas.drawLine(
          Offset(cx - 32 * s, floorY - 78 * s),
          Offset(cx + 32 * s, floorY - 78 * s),
          Paint()
            ..color = equipColor
            ..strokeWidth = 5 * s
            ..strokeCap = StrokeCap.round,
        );
        final Offset hand = Offset(cx, floorY - 78 * s);
        final Offset sh = Offset(cx + 4 * s, floorY - 122 * s + drop);
        final Offset el = Offset(cx - 12 * s, floorY - 102 * s + drop * 0.8);
        final Offset hip = Offset(cx - 4 * s, floorY - 70 * s + drop);
        final Offset knee = Offset(cx - 2 * s, floorY - 36 * s + drop * 0.6);
        _capsule(canvas, hip, knee, legW, bodyColor);
        _capsule(canvas, knee, Offset(cx - 16 * s, floorY - 16 * s + drop * 0.4), legW * 0.78, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: spec.muscles.contains('chest'));
        _head(canvas, sh + Offset(4 * s, -20 * s), headR, front: false, facingSign: 1);
        _capsule(canvas, sh, el, armW, bodyColor, glow: spec.muscles.contains('triceps'));
        _capsule(canvas, el, hand, armW * 0.82, bodyColor);

      case ExerciseMotionType.crunch:
      case ExerciseMotionType.legRaise:
      case ExerciseMotionType.abWheel:
        if (spec.motion == ExerciseMotionType.abWheel) {
          final Offset knee = Offset(cx - 38 * s, floorY - 6 * s);
          final Offset hip = Offset(cx - 34 * s + p * 24 * s, floorY - 46 * s + p * 18 * s);
          final Offset sh = Offset(cx - 12 * s + p * 46 * s, floorY - 70 * s + p * 36 * s);
          final Offset hand = Offset(cx + 6 * s + p * 54 * s, floorY - 10 * s);
          _capsule(canvas, knee, hip, legW, bodyColor);
          _capsule(canvas, hip, sh, torsoW, bodyColor, glow: true);
          _capsule(canvas, sh, hand, armW * 0.85, bodyColor);
          canvas.drawCircle(hand, 9 * s, Paint()..color = equipColor);
          _head(canvas, sh + Offset(14 * s, -10 * s), headR, front: false, facingSign: 1);
        } else if (spec.motion == ExerciseMotionType.legRaise) {
          final Offset hip = Offset(cx - 12 * s, floorY - 10 * s);
          final Offset sh = Offset(cx - 56 * s, floorY - 12 * s);
          final double lift = p * 1.2;
          final Offset foot = hip + Offset(math.cos(lift) * 66 * s, -math.sin(lift) * 66 * s);
          _capsule(canvas, sh, hip, torsoW, bodyColor, glow: true);
          _capsule(canvas, hip, foot, legW * 0.92, bodyColor);
          _head(canvas, sh + Offset(-16 * s, -2 * s), headR, front: false, facingSign: 1);
        } else {
          final Offset hip = Offset(cx, floorY - 10 * s);
          final Offset knee = Offset(cx + 28 * s, floorY - 36 * s);
          final Offset foot = Offset(cx + 46 * s, floorY - 4 * s);
          final Offset sh = Offset(cx - 46 * s + p * 22 * s, floorY - 14 * s - p * 32 * s);
          _capsule(canvas, hip, knee, legW, bodyColor);
          _capsule(canvas, knee, foot, legW * 0.78, bodyColor);
          _capsule(canvas, hip, sh, torsoW, bodyColor, glow: true);
          _head(canvas, sh + Offset(-10 * s + p * 10 * s, -10 * s), headR, front: false, facingSign: 1);
        }

      case ExerciseMotionType.gluteKickback:
        final Offset kneeSupport = Offset(cx - 16 * s, floorY - 6 * s);
        final Offset hip = Offset(cx - 14 * s, floorY - 46 * s);
        final Offset sh = Offset(cx + 28 * s, floorY - 52 * s);
        final Offset hand = Offset(cx + 30 * s, floorY - 5 * s);
        final Offset kickFoot = hip + Offset((-46 - p * 20) * s, (12 - p * 24) * s);
        _capsule(canvas, hip, kneeSupport, legW * 0.9, bodyColor);
        _capsule(canvas, hip, kickFoot, legW, bodyColor, glow: true);
        _capsule(canvas, hip, sh, torsoW, bodyColor);
        _capsule(canvas, sh, hand, armW * 0.85, bodyColor);
        _head(canvas, sh + Offset(16 * s, -10 * s), headR, front: false, facingSign: 1);

      case ExerciseMotionType.birdDog:
        final Offset kneeSupport = Offset(cx - 18 * s, floorY - 6 * s);
        final Offset hip = Offset(cx - 16 * s, floorY - 44 * s);
        final Offset sh = Offset(cx + 26 * s, floorY - 46 * s);
        final Offset handSupport = Offset(cx + 28 * s, floorY - 5 * s);
        final Offset extLeg = hip + Offset((-16 - p * 46) * s, (30 - p * 32) * s);
        final Offset extArm = sh + Offset((6 + p * 44) * s, (34 - p * 36) * s);
        _capsule(canvas, hip, kneeSupport, legW * 0.85, bodyColor);
        _capsule(canvas, sh, handSupport, armW * 0.8, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: true);
        _capsule(canvas, hip, extLeg, legW, bodyColor, glow: spec.muscles.contains('glutes'));
        _capsule(canvas, sh, extArm, armW * 0.9, bodyColor);
        _head(canvas, sh + Offset(16 * s, -6 * s), headR, front: false, facingSign: 1);

      case ExerciseMotionType.hollowHold:
        final Offset hip = Offset(cx, floorY - 8 * s);
        final Offset sh = Offset(cx - 40 * s, floorY - 18 * s - p * 4 * s);
        final Offset foot = Offset(cx + 56 * s, floorY - 18 * s - p * 4 * s);
        final Offset hand = Offset(cx - 72 * s, floorY - 28 * s - p * 4 * s);
        _capsule(canvas, sh, hip, torsoW, bodyColor, glow: true);
        _capsule(canvas, hip, foot, legW * 0.92, bodyColor);
        _capsule(canvas, sh, hand, armW * 0.82, bodyColor);
        _head(canvas, sh + Offset(-12 * s, -6 * s), headR, front: false, facingSign: 1);

      case ExerciseMotionType.lunge:
        final double depth = p * 24 * s;
        final Offset hip = Offset(cx, floorY - 76 * s + depth);
        final Offset sh = Offset(cx + 2 * s, hip.dy - 54 * s);
        final Offset frontKnee = Offset(cx + 28 * s, floorY - 40 * s + depth * 0.3);
        final Offset frontFoot = Offset(cx + 32 * s, floorY - 4 * s);
        final Offset backKnee = Offset(cx - 24 * s, floorY - 36 * s + depth * 1.15);
        final Offset backFoot = Offset(cx - 48 * s, floorY - 4 * s);
        _capsule(canvas, hip, backKnee, legW * 0.92, bodyColor, glow: spec.muscles.contains('glutes'));
        _capsule(canvas, backKnee, backFoot, legW * 0.74, bodyColor);
        _capsule(canvas, hip, frontKnee, legW, bodyColor, glow: spec.muscles.contains('quads'));
        _capsule(canvas, frontKnee, frontFoot, legW * 0.78, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor);
        _head(canvas, sh + Offset(2 * s, -22 * s), headR, front: false, facingSign: 1);
        _capsule(canvas, sh, sh + Offset(4 * s, 44 * s), armW * 0.88, bodyColor);

      case ExerciseMotionType.squat:
      default:
        final double depth = p * 36 * s;
        final Offset hip = Offset(cx - depth * 0.42, floorY - 78 * s + depth);
        final Offset knee = Offset(cx + 6 * s + depth * 0.25, floorY - 42 * s + depth * 0.16);
        final Offset foot = Offset(cx, floorY - 4 * s);
        final Offset sh = Offset(hip.dx + depth * 0.48 + 4 * s, hip.dy - 54 * s + depth * 0.12);
        final Offset head = Offset(sh.dx + 4 * s, sh.dy - 22 * s);
        _capsule(canvas, hip, knee, legW, bodyColor, glow: spec.muscles.contains('quads') || spec.muscles.contains('glutes'));
        _capsule(canvas, knee, foot, legW * 0.78, bodyColor);
        _capsule(canvas, hip, sh, torsoW, bodyColor, glow: spec.muscles.contains('back'));
        _head(canvas, head, headR, front: false, facingSign: 1);
        _capsule(canvas, sh, sh + Offset(8 * s, 18 * s), armW * 0.85, bodyColor);
        _plateSide(canvas, sh + Offset(-4 * s, 0), s, radius: 13);
    }
  }

  @override
  bool shouldRepaint(covariant _ExerciseFigurePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.bodyType != bodyType ||
      oldDelegate.spec.motion != spec.motion ||
      oldDelegate.bodyColor != bodyColor ||
      oldDelegate.highlightColor != highlightColor;
}
