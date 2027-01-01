import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../models/workout_models.dart';
import '../models/nutrition_models.dart';
import '../state/workout_state.dart';

enum AiAgentMode {
  workout(
    title: 'Flex Workout',
    emptyPrompt: 'What should we change?',
    hintText: 'Ask to add, edit, or delete workouts...',
  ),
  running(
    title: 'Flex Running',
    emptyPrompt: 'Plan your runs or goals',
    hintText: 'Ask about pace, goals, or log a run...',
  ),
  nutrition(
    title: 'Flex Nutritions',
    emptyPrompt: 'Build meals or hit targets',
    hintText: 'Ask for meals by ingredients or calories...',
  );

  final String title;
  final String emptyPrompt;
  final String hintText;

  const AiAgentMode({
    required this.title,
    required this.emptyPrompt,
    required this.hintText,
  });
}

class FoodScanItem {
  final String name;
  final int calories;
  final double x; // Normalized 0.14..0.86 on photo
  final double y; // Normalized 0.18..0.78 on photo

  const FoodScanItem({
    required this.name,
    required this.calories,
    required this.x,
    required this.y,
  });
}

class FoodScanResult {
  final String name;
  final MealCategory suggestedMeal;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final int healthScore; // 1..10
  final String healthNote;
  final int servings;
  final String servingUnit;
  final List<FoodScanItem> items;

  const FoodScanResult({
    required this.name,
    required this.suggestedMeal,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.healthScore,
    required this.healthNote,
    this.servings = 1,
    this.servingUnit = '',
    this.items = const [],
  });
}

class FoodScanResponse {
  final bool success;
  final String message;
  final FoodScanResult? result;

  const FoodScanResponse({
    required this.success,
    required this.message,
    this.result,
  });
}

enum AiProvider {
  gemini(
    id: 'gemini',
    label: 'Gemini',
    dialogTitle: 'Gemini API Key',
    keyHint: 'AIza...',
    portalUrl: 'https://aistudio.google.com/apikey',
    portalLabel: 'aistudio.google.com/apikey',
  ),
  openai(
    id: 'openai',
    label: 'ChatGPT',
    dialogTitle: 'OpenAI (ChatGPT) API Key',
    keyHint: 'sk-...',
    portalUrl: 'https://platform.openai.com/api-keys',
    portalLabel: 'platform.openai.com/api-keys',
  ),
  claude(
    id: 'claude',
    label: 'Claude',
    dialogTitle: 'Anthropic (Claude) API Key',
    keyHint: 'sk-ant-...',
    portalUrl: 'https://console.anthropic.com/settings/keys',
    portalLabel: 'console.anthropic.com/settings/keys',
  ),
  deepseek(
    id: 'deepseek',
    label: 'DeepSeek',
    dialogTitle: 'DeepSeek API Key',
    keyHint: 'sk-...',
    portalUrl: 'https://platform.deepseek.com/api_keys',
    portalLabel: 'platform.deepseek.com/api_keys',
  );

  final String id;
  final String label;
  final String dialogTitle;
  final String keyHint;
  final String portalUrl;
  final String portalLabel;

  const AiProvider({
    required this.id,
    required this.label,
    required this.dialogTitle,
    required this.keyHint,
    required this.portalUrl,
    required this.portalLabel,
  });
}

class GeminiModelOption {
  final String id;
  final String label;
  final String subtitle;
  final AiProvider provider;
  final bool supportsVision;

  const GeminiModelOption({
    required this.id,
    required this.label,
    required this.subtitle,
    this.provider = AiProvider.gemini,
    this.supportsVision = true,
  });
}

enum AiWorkoutActionType {
  // Workout actions
  addDay,
  renameDay,
  deleteDay,
  setSchedule,
  addWorkout,
  updateWorkout,
  deleteWorkout,
  addDivider,
  // Running actions
  setRunGoal,
  setRunUnits,
  addRun,
  deleteRun,
  // Nutrition actions
  logFood,
  deleteFoodLog,
  saveCustomFood,
  setNutritionGoal,
}

class AiWorkoutAction {
  final AiWorkoutActionType type;
  final String? dayId;
  final String? dayName;
  final String? newName;
  final String? workoutId;
  final String? workoutName;
  final int? sets;
  final int? reps;
  final String? rpe;
  final List<int> scheduledDays;
  final List<WorkoutItem> initialWorkouts;
  // Running fields
  final String? runId;
  final double? distanceKm;
  final int? durationMinutes;
  final int? calories;
  final bool? useMiles;
  // Nutrition fields
  final String? foodLogId;
  final MealCategory? meal;
  final String? servingLabel;
  final double? servings;
  final double? protein;
  final double? carbs;
  final double? fat;
  final NutritionGoalType? goalType;
  final ActivityLevel? activityLevel;
  final double? weeklyRateKg;
  final int? customTargetCalories;
  final int? customProteinGrams;

  const AiWorkoutAction({
    required this.type,
    this.dayId,
    this.dayName,
    this.newName,
    this.workoutId,
    this.workoutName,
    this.sets,
    this.reps,
    this.rpe,
    this.scheduledDays = const [],
    this.initialWorkouts = const [],
    this.runId,
    this.distanceKm,
    this.durationMinutes,
    this.calories,
    this.useMiles,
    this.foodLogId,
    this.meal,
    this.servingLabel,
    this.servings,
    this.protein,
    this.carbs,
    this.fat,
    this.goalType,
    this.activityLevel,
    this.weeklyRateKg,
    this.customTargetCalories,
    this.customProteinGrams,
  });

  bool get isDestructive =>
      type == AiWorkoutActionType.deleteDay ||
      type == AiWorkoutActionType.deleteWorkout ||
      type == AiWorkoutActionType.deleteRun ||
      type == AiWorkoutActionType.deleteFoodLog;

  static const List<String> _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String _formatDays(List<int> days) => days
      .where((d) => d >= 1 && d <= 7)
      .map((d) => _weekdays[d - 1])
      .join(', ');

  String get title {
    switch (type) {
      case AiWorkoutActionType.addDay:
        final label = (newName ?? dayName ?? 'New Workout').trim();
        final sched = _formatDays(scheduledDays);
        return sched.isNotEmpty ? 'Add day "$label" ($sched)' : 'Add day "$label"';
      case AiWorkoutActionType.renameDay:
        return 'Rename "${dayName ?? dayId ?? 'day'}" → "${newName ?? ''}"';
      case AiWorkoutActionType.deleteDay:
        return 'Delete day "${dayName ?? dayId ?? 'day'}"';
      case AiWorkoutActionType.setSchedule:
        final sched = _formatDays(scheduledDays);
        return sched.isNotEmpty
            ? 'Schedule "${dayName ?? dayId ?? 'day'}" on $sched'
            : 'Clear schedule for "${dayName ?? dayId ?? 'day'}"';
      case AiWorkoutActionType.addWorkout:
        final target = dayName ?? dayId ?? 'day';
        final rpeSuffix = (rpe != null && rpe!.isNotEmpty) ? ' • RPE $rpe' : '';
        return 'Add "${workoutName ?? 'Exercise'}" (${sets ?? 3} × ${reps ?? 10}$rpeSuffix) to $target';
      case AiWorkoutActionType.updateWorkout:
        final target = dayName ?? dayId ?? 'day';
        final orig = workoutName ?? workoutId ?? 'exercise';
        final parts = <String>[];
        if (newName != null && newName!.isNotEmpty && newName != orig) {
          parts.add('→ "$newName"');
        }
        if (sets != null || reps != null) {
          parts.add('${sets ?? '?'} × ${reps ?? '?'}');
        }
        if (rpe != null) {
          parts.add(rpe!.isEmpty ? 'clear RPE' : 'RPE $rpe');
        }
        final detail = parts.isNotEmpty ? ' (${parts.join(', ')})' : '';
        return 'Edit "$orig" in $target$detail';
      case AiWorkoutActionType.deleteWorkout:
        return 'Remove "${workoutName ?? workoutId ?? 'exercise'}" from ${dayName ?? dayId ?? 'day'}';
      case AiWorkoutActionType.addDivider:
        final label = (newName ?? workoutName ?? '').trim();
        return label.isNotEmpty
            ? 'Add divider "$label" in ${dayName ?? dayId ?? 'day'}'
            : 'Add divider in ${dayName ?? dayId ?? 'day'}';
      case AiWorkoutActionType.setRunGoal:
        final km = distanceKm ?? 0;
        return km > 0
            ? 'Set run goal to ${km.toStringAsFixed(km == km.roundToDouble() ? 0 : 1)} km'
            : 'Clear run distance goal';
      case AiWorkoutActionType.setRunUnits:
        return useMiles == true
            ? 'Switch running units to miles'
            : 'Switch running units to km';
      case AiWorkoutActionType.addRun:
        final label = newName ?? workoutName ?? 'Run';
        final km = distanceKm != null ? '${distanceKm!.toStringAsFixed(1)} km' : '';
        final mins = durationMinutes != null ? '${durationMinutes}m' : '';
        final details = [km, mins].where((s) => s.isNotEmpty).join(' • ');
        return details.isNotEmpty ? 'Log "$label" ($details)' : 'Log "$label"';
      case AiWorkoutActionType.deleteRun:
        return 'Delete run "${newName ?? workoutName ?? runId ?? 'run'}"';
      case AiWorkoutActionType.logFood:
        final label = workoutName ?? newName ?? 'Food';
        final mealLabel = meal?.label ?? 'Snacks';
        return 'Log "$label" (${calories ?? 0} kcal) to $mealLabel';
      case AiWorkoutActionType.deleteFoodLog:
        return 'Remove "${workoutName ?? newName ?? foodLogId ?? 'food'}" from log';
      case AiWorkoutActionType.saveCustomFood:
        final label = workoutName ?? newName ?? 'Custom Food';
        return 'Save "$label" (${calories ?? 0} kcal) to My Foods';
      case AiWorkoutActionType.setNutritionGoal:
        final parts = <String>[];
        if (goalType != null) parts.add(goalType!.label);
        if (customTargetCalories != null) parts.add('$customTargetCalories kcal');
        if (customProteinGrams != null) parts.add('${customProteinGrams}g protein');
        return parts.isNotEmpty
            ? 'Update nutrition goal (${parts.join(', ')})'
            : 'Update nutrition goal';
    }
  }

  String? get subtitle {
    if (type == AiWorkoutActionType.addDay && initialWorkouts.isNotEmpty) {
      final names = initialWorkouts
          .take(5)
          .map((w) => w.isDivider ? '— ${w.name}' : '${w.name} (${w.sets}×${w.reps})')
          .join(', ');
      final more = initialWorkouts.length > 5
          ? ' +${initialWorkouts.length - 5} more'
          : '';
      return '$names$more';
    }
    if (type == AiWorkoutActionType.logFood ||
        type == AiWorkoutActionType.saveCustomFood) {
      final p = (protein ?? 0).round();
      final c = (carbs ?? 0).round();
      final f = (fat ?? 0).round();
      final srv = servingLabel ?? '1 serving';
      return '$srv • P ${p}g · C ${c}g · F ${f}g';
    }
    if (type == AiWorkoutActionType.addRun && calories != null && calories! > 0) {
      return '~$calories kcal';
    }
    return null;
  }
}

class AiAgentPlanResult {
  final bool success;
  final String message;
  final List<AiWorkoutAction> actions;

  const AiAgentPlanResult({
    required this.success,
    required this.message,
    this.actions = const [],
  });
}

/// Privacy-first multi-provider REST client (Gemini, OpenAI ChatGPT, Anthropic Claude, DeepSeek).
/// - Disabled by default (offline-first).
/// - Sends each provider's API key only via its official HTTPS auth header.
/// - Never writes API keys to backups or logs.
/// - Returns proposed [AiWorkoutAction]s for explicit user confirmation before applying.
class GeminiWorkoutAgent {
  static const String defaultModel = 'gemini-3.8-flash';
  static const String apiKeyPortalUrl = 'https://aistudio.google.com/apikey';
  static const String _anthropicVersion = '2026-10-21';

  static const List<GeminiModelOption> supportedModels = [
    // Google Gemini
    GeminiModelOption(
      id: 'gemini-3.8-flash',
      label: 'Gemini 3.8 Flash',
      subtitle: 'Recommended • Fast & accurate',
      provider: AiProvider.gemini,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'gemini-3.5-flash-lite',
      label: 'Gemini 3.5 Flash-Lite',
      subtitle: 'Fastest • Lowest latency',
      provider: AiProvider.gemini,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'gemini-4-hydrogen',
      label: 'Gemini 4 Hydrogen',
      subtitle: 'Newest • Deeper reasoning',
      provider: AiProvider.gemini,
      supportsVision: true,
    ),
    // OpenAI ChatGPT (GPT-6 family)
    GeminiModelOption(
      id: 'gpt-6-luna',
      label: 'GPT-6 Luna',
      subtitle: 'Fast • Budget-friendly • Vision',
      provider: AiProvider.openai,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'gpt-6.1-terra',
      label: 'GPT-6.1 Terra',
      subtitle: 'Fast visual reasoning • Vision',
      provider: AiProvider.openai,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'gpt-6.2-sol',
      label: 'GPT-6.2 Sol',
      subtitle: 'Balanced workhorse • Vision',
      provider: AiProvider.openai,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'gpt-6.3-astra',
      label: 'GPT-6.3 Astra',
      subtitle: 'Flagship • Deep reasoning • Vision',
      provider: AiProvider.openai,
      supportsVision: true,
    ),
    // Anthropic Claude (5.x family)
    GeminiModelOption(
      id: 'claude-haiku-5-5',
      label: 'Claude Haiku 5.5',
      subtitle: 'Fast • Low latency • Vision',
      provider: AiProvider.claude,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'claude-sonnet-5-6',
      label: 'Claude Sonnet 5.6',
      subtitle: 'Balanced speed & intelligence • Vision',
      provider: AiProvider.claude,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'claude-opus-5-6',
      label: 'Claude Opus 5.6',
      subtitle: 'Deep reasoning • Vision',
      provider: AiProvider.claude,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'claude-fable-5-2',
      label: 'Claude Fable 5.2',
      subtitle: 'Complex reasoning • Vision',
      provider: AiProvider.claude,
      supportsVision: true,
    ),
    // DeepSeek (V4 family)
    GeminiModelOption(
      id: 'deepseek-flash',
      label: 'DeepSeek V4.1 Flash',
      subtitle: 'Fast • Multimodal Vision',
      provider: AiProvider.deepseek,
      supportsVision: true,
    ),
    GeminiModelOption(
      id: 'deepseek-v4-pro',
      label: 'DeepSeek V4 Pro',
      subtitle: 'Text-only • Heavy reasoning',
      provider: AiProvider.deepseek,
      supportsVision: false,
    ),
  ];

  static GeminiModelOption optionFor(String? raw) {
    final String id = normalizeModel(raw);
    return supportedModels.firstWhere(
      (m) => m.id == id,
      orElse: () => supportedModels.first,
    );
  }

  /// Returns models for every provider whose API key is configured on device.
  /// If no API key has been entered yet, returns Gemini models as the default list.
  static List<GeminiModelOption> availableModelsFor(WorkoutState state) {
    final List<GeminiModelOption> unlocked = supportedModels
        .where((m) => state.apiKeyForProviderId(m.provider.id).trim().isNotEmpty)
        .toList();
    if (unlocked.isNotEmpty) return unlocked;
    return supportedModels
        .where((m) => m.provider == AiProvider.gemini)
        .toList();
  }

  /// Resolves the active model ensuring it belongs to a configured provider
  /// whenever at least one API key exists.
  static GeminiModelOption effectiveModelFor(WorkoutState state) {
    final available = availableModelsFor(state);
    final chosen = optionFor(state.geminiModel);
    if (available.any((m) => m.id == chosen.id)) return chosen;
    return available.first;
  }

  static String apiKeyFor(WorkoutState state, AiProvider provider) =>
      state.apiKeyForProviderId(provider.id).trim();

  static void setApiKeyFor(WorkoutState state, AiProvider provider, String key) {
    switch (provider) {
      case AiProvider.gemini:
        state.setGeminiApiKey(key);
      case AiProvider.openai:
        state.setOpenaiApiKey(key);
      case AiProvider.claude:
        state.setClaudeApiKey(key);
      case AiProvider.deepseek:
        state.setDeepseekApiKey(key);
    }
  }

  static void clearApiKeyFor(WorkoutState state, AiProvider provider) {
    switch (provider) {
      case AiProvider.gemini:
        state.clearGeminiApiKey();
      case AiProvider.openai:
        state.clearOpenaiApiKey();
      case AiProvider.claude:
        state.clearClaudeApiKey();
      case AiProvider.deepseek:
        state.clearDeepseekApiKey();
    }
  }

  static const int _maxResponseBytes = 2 * 1024 * 1024; // 2 MB
  static const int _maxActions = 40;
  static const int _maxInitialWorkouts = 30;
  static const Duration _connectTimeout = Duration(seconds: 15);
  static const Duration _requestTimeout = Duration(seconds: 60);

  static String normalizeModel(String? raw) {
    final clean = raw?.trim() ?? '';
    if (supportedModels.any((m) => m.id == clean)) return clean;
    return defaultModel;
  }

  static String _redactKey(String text, String apiKey) {
    if (apiKey.isEmpty) return text;
    return text.replaceAll(apiKey, '[REDACTED]');
  }

  static String _buildWorkoutContext(WorkoutState state) {
    final compactDays = state.days.map((d) => {
          'id': d.id,
          'name': d.name,
          'scheduledDays': d.scheduledDays,
          'workouts': d.workouts.map((w) => {
                'id': w.id,
                'name': w.name,
                'isDivider': w.isDivider,
                if (!w.isDivider) 'sets': w.sets,
                if (!w.isDivider) 'reps': w.reps,
                if (!w.isDivider && w.rpe != null && w.rpe!.isNotEmpty) 'rpe': w.rpe,
              }).toList(),
        }).toList();
    return jsonEncode({
      'weightUnit': state.isKg ? 'kg' : 'lbs',
      'days': compactDays,
    });
  }

  static String _buildRunningContext(WorkoutState state) {
    final recentRuns = state.runHistory.reversed.take(15).map((r) => {
          'id': r.id,
          'title': r.title,
          'date': CalorieCalculator.dateKey(r.startTime),
          'distanceKm': double.parse((r.distanceMeters / 1000.0).toStringAsFixed(2)),
          'durationMinutes': (r.durationSeconds / 60.0).round(),
          'calories': r.calories,
        }).toList();
    return jsonEncode({
      'unit': state.runUseMiles ? 'mi' : 'km',
      'targetDistanceKm': state.runTargetDistanceKm,
      'weightKg': state.effectiveWeightKg,
      'recentRuns': recentRuns,
    });
  }

  static String _buildNutritionContext(WorkoutState state) {
    final DateTime today = DateTime.now();
    final CaloriePlan plan = state.computeCaloriePlan();
    final NutritionDayTotals totals = state.nutritionTotalsForDate(today);
    final List<Map<String, dynamic>> todayLogs =
        state.foodLogsForDate(today).map((e) => {
              'id': e.id,
              'meal': e.meal.id,
              'name': e.name,
              'servings': e.servings,
              'servingLabel': e.servingLabel,
              'calories': e.calories,
              'protein': e.protein.round(),
              'carbs': e.carbs.round(),
              'fat': e.fat.round(),
            }).toList();
    return jsonEncode({
      'today': CalorieCalculator.dateKey(today),
      'goal': state.nutritionSettings.toJson(),
      'plan': {
        'bmr': plan.bmr,
        'tdee': plan.tdee,
        'targetCalories': plan.targetCalories,
        'proteinGrams': plan.proteinGrams,
        'carbsGrams': plan.carbsGrams,
        'fatGrams': plan.fatGrams,
      },
      'eatenToday': {
        'calories': totals.calories,
        'protein': totals.protein.round(),
        'carbs': totals.carbs.round(),
        'fat': totals.fat.round(),
      },
      'remaining': {
        'calories': plan.targetCalories - totals.calories,
        'protein': (plan.proteinGrams - totals.protein).round(),
      },
      'burnedToday': state.burnedCaloriesForDate(today),
      'todayLogs': todayLogs,
      'savedCustomFoods': state.customFoods
          .take(20)
          .map((f) => {
                'name': f.name,
                'servingLabel': f.servingLabel,
                'calories': f.calories,
                'protein': f.protein,
              })
          .toList(),
    });
  }

  static const String _workoutInstruction =
      'You are Flex, the friendly AI workout planner coach for Flex Workout inside the My Workouts app. '
      'If the user asks your name, who you are, or greets you, introduce yourself as Flex. '
      'Modify existing workout days/exercises or create/delete them strictly as a single JSON object matching this exact schema (no markdown fences, no extra keys):\n'
      '{"reply":"brief friendly summary","actions":[{'
      '"type":"add_day|rename_day|delete_day|set_schedule|add_workout|update_workout|delete_workout|add_divider",'
      '"dayId":"exact existing id if modifying/deleting",'
      '"dayName":"exact existing name or new day name",'
      '"newName":"new title for add_day, rename_day, update_workout, or add_divider",'
      '"workoutId":"exact existing id if modifying/deleting workout",'
      '"workoutName":"exercise name",'
      '"sets":3,"reps":10,"rpe":"optional string; empty string only to clear on update_workout",'
      '"scheduledDays":[1,3,5],'
      '"initialWorkouts":[{"name":"Exercise","sets":3,"reps":10,"rpe":"optional","isDivider":false}]'
      '}]}\n'
      'Rules:\n'
      '- Include only fields relevant to each action (omit unused optional fields).\n'
      '- Use exact dayId/workoutId values from the provided schedule whenever referencing existing items.\n'
      '- Weekdays use integers 1=Mon, 2=Tue, 3=Wed, 4=Thu, 5=Fri, 6=Sat, 7=Sun.\n'
      '- Keep sets between 1 and 12 and reps between 1 and 100 unless explicitly requested otherwise.\n'
      '- For add_day, put the day title in newName (or dayName) and optionally include initialWorkouts and scheduledDays.\n'
      '- For rename_day, put the target in dayId/dayName and the new title in newName.\n'
      '- For delete_day, specify dayId and dayName.\n'
      '- Only perform what the user asks.';

  static const String _runningInstruction =
      'You are Flex, the friendly AI running coach for Flex Running inside the My Running section of My Workouts. '
      'If the user asks your name, who you are, or greets you, introduce yourself as Flex. '
      'Answer running questions, analyze pace/distance, suggest run plans, and customize goals/runs strictly as a single JSON object (no markdown fences, no extra keys):\n'
      '{"reply":"helpful concise answer or plan summary","actions":[{'
      '"type":"set_run_goal|set_run_units|add_run|delete_run",'
      '"distanceKm":5.0,"useMiles":false,"newName":"Morning 5K",'
      '"durationMinutes":30,"calories":350,"runId":"exact existing id to delete"'
      '}]}\n'
      'Rules:\n'
      '- If the user is only asking a question or advice, return "actions":[] and give a crisp helpful reply.\n'
      '- Always convert miles to km for distanceKm when setting run goal or logging a run.\n'
      '- Include only fields relevant to each action.\n'
      '- Use exact runId from recentRuns when deleting.\n'
      '- Only perform actions the user asks for.';

  static const String _nutritionInstruction =
      'You are Flex, the friendly AI nutrition & meal coach for Flex Nutritions inside the My Nutrition section of My Workouts. '
      'If the user asks your name, who you are, or greets you, introduce yourself as Flex. '
      'Help users build meals from their ingredients, design meals hitting exact calorie/protein targets, answer food questions, adjust calorie/protein goals, save custom foods, and log meals strictly as a single JSON object (no markdown fences, no extra keys):\n'
      '{"reply":"concise helpful answer, recipe, or meal summary","actions":[{'
      '"type":"log_food|delete_food_log|save_custom_food|set_nutrition_goal",'
      '"meal":"breakfast|lunch|dinner|snack",'
      '"foodName":"Grilled Chicken Rice Bowl",'
      '"servingLabel":"1 bowl (420g)",'
      '"servings":1.0,"calories":580,"protein":48,"carbs":56,"fat":16,'
      '"foodLogId":"exact id from todayLogs when deleting",'
      '"goalType":"cut|maintain|bulk",'
      '"activityLevel":"sedentary|light|moderate|active|very_active",'
      '"weeklyRateKg":0.5,'
      '"customTargetCalories":2200,'
      '"customProteinGrams":160'
      '}]}\n'
      'Rules:\n'
      '- When the user asks for a meal idea from ingredients or targeting calories/protein, explain the simple recipe/portions clearly in "reply" AND include ready-to-log "log_food" action(s) so they can tap Apply if they eat it.\n'
      '- If the user is only asking an informational question with no meal to log or change, return "actions":[].\n'
      '- Use realistic USDA nutrition estimates for calories, protein, carbs, and fat.\n'
      '- Include only fields relevant to each action.';

  static String _systemInstructionFor(AiAgentMode mode) => switch (mode) {
        AiAgentMode.workout => _workoutInstruction,
        AiAgentMode.running => _runningInstruction,
        AiAgentMode.nutrition => _nutritionInstruction,
      };

  static String _userMessageFor(
    WorkoutState appState,
    String prompt,
    AiAgentMode mode,
  ) {
    final String contextHeader = switch (mode) {
      AiAgentMode.workout =>
        'Current workout schedule JSON:\n${_buildWorkoutContext(appState)}',
      AiAgentMode.running =>
        'Current running profile & history JSON:\n${_buildRunningContext(appState)}',
      AiAgentMode.nutrition =>
        'Current nutrition targets & today log JSON:\n${_buildNutritionContext(appState)}',
    };
    return '$contextHeader\n\nUser request:\n$prompt';
  }

  /// Builds the Gemini `generateContent` JSON request payload.
  /// Intentionally uses JSON mode (`responseMimeType: application/json`) without
  /// `responseSchema` and sets low/minimal thinking to avoid latency spikes.
  @visibleForTesting
  static Map<String, dynamic> buildRequestPayload({
    required WorkoutState appState,
    required String prompt,
    AiAgentMode mode = AiAgentMode.workout,
  }) {
    return {
      'system_instruction': {
        'parts': [
          {'text': _systemInstructionFor(mode)},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'text': _userMessageFor(appState, prompt, mode),
            },
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'thinkingConfig': {
          'thinkingLevel':
              normalizeModel(appState.geminiModel) == 'gemini-3.5-flash-lite'
                  ? 'minimal'
                  : 'low',
          'includeThoughts': false,
        },
      },
    };
  }

  /// Builds provider-specific JSON payload for text planning across all 4 providers.
  @visibleForTesting
  static Map<String, dynamic> buildProviderPayload({
    required GeminiModelOption modelOption,
    required WorkoutState appState,
    required String prompt,
    AiAgentMode mode = AiAgentMode.workout,
  }) {
    final String instruction = _systemInstructionFor(mode);
    final String userMessage = _userMessageFor(appState, prompt, mode);
    switch (modelOption.provider) {
      case AiProvider.gemini:
        return {
          'system_instruction': {
            'parts': [
              {'text': instruction},
            ],
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': userMessage},
              ],
            },
          ],
          'generationConfig': {
            'responseMimeType': 'application/json',
            'thinkingConfig': {
              'thinkingLevel': modelOption.id == 'gemini-3.5-flash-lite'
                  ? 'minimal'
                  : 'low',
              'includeThoughts': false,
            },
          },
        };
      case AiProvider.openai:
        return {
          'model': modelOption.id,
          'reasoning_effort': 'low',
          'max_completion_tokens': 4096,
          'response_format': {'type': 'json_object'},
          'messages': [
            {'role': 'system', 'content': instruction},
            {'role': 'user', 'content': userMessage},
          ],
        };
      case AiProvider.deepseek:
        return {
          'model': modelOption.id,
          'max_tokens': 4096,
          'response_format': {'type': 'json_object'},
          'messages': [
            {'role': 'system', 'content': instruction},
            {'role': 'user', 'content': userMessage},
          ],
        };
      case AiProvider.claude:
        // Note: Anthropic API version 2026-10-21 rejects temperature/top_p/top_k.
        return {
          'model': modelOption.id,
          'max_tokens': 4096,
          'system': instruction,
          'messages': [
            {'role': 'user', 'content': userMessage},
          ],
        };
    }
  }

  static Uri _endpointFor(GeminiModelOption modelOption) =>
      switch (modelOption.provider) {
        AiProvider.gemini => Uri.https(
            'generativelanguage.googleapis.com',
            '/v1beta/models/${modelOption.id}:generateContent',
          ),
        AiProvider.openai => Uri.https('api.openai.com', '/v1/chat/completions'),
        AiProvider.claude => Uri.https('api.anthropic.com', '/v1/messages'),
        AiProvider.deepseek =>
          Uri.https('api.deepseek.com', '/chat/completions'),
      };

  static void _applyAuthHeaders(
    HttpClientRequest req,
    AiProvider provider,
    String apiKey,
  ) {
    req.headers.set(
      HttpHeaders.contentTypeHeader,
      'application/json; charset=UTF-8',
    );
    switch (provider) {
      case AiProvider.gemini:
        req.headers.set('x-goog-api-key', apiKey);
      case AiProvider.openai:
      case AiProvider.deepseek:
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      case AiProvider.claude:
        req.headers.set('x-api-key', apiKey);
        req.headers.set('anthropic-version', _anthropicVersion);
    }
  }

  static String? _stripCodeFences(String? raw) {
    if (raw == null) return null;
    String text = raw.trim();
    if (text.isEmpty) return null;
    if (text.startsWith('```')) {
      final firstNewline = text.indexOf('\n');
      final lastFence = text.lastIndexOf('```');
      if (firstNewline != -1 && lastFence > firstNewline) {
        text = text.substring(firstNewline + 1, lastFence).trim();
      }
    }
    if (!text.startsWith('{')) {
      final int start = text.indexOf('{');
      final int end = text.lastIndexOf('}');
      if (start != -1 && end > start) {
        text = text.substring(start, end + 1).trim();
      }
    }
    return text.isEmpty ? null : text;
  }

  /// Extracts JSON text from Gemini, OpenAI/DeepSeek, or Claude response envelopes.
  @visibleForTesting
  static String? extractProviderResponseText(
    AiProvider provider,
    Map<dynamic, dynamic> envelope,
  ) {
    switch (provider) {
      case AiProvider.gemini:
        return extractResponseText(envelope);
      case AiProvider.openai:
      case AiProvider.deepseek:
        final choices = envelope['choices'];
        if (choices is! List || choices.isEmpty || choices.first is! Map) {
          return null;
        }
        final message = (choices.first as Map)['message'];
        if (message is! Map) return null;
        final content = message['content'];
        if (content is String) return _stripCodeFences(content);
        if (content is List) {
          for (final block in content) {
            if (block is Map && block['text'] != null) {
              final cleaned = _stripCodeFences(block['text'].toString());
              if (cleaned != null) return cleaned;
            }
          }
        }
        return null;
      case AiProvider.claude:
        final content = envelope['content'];
        if (content is! List || content.isEmpty) return null;
        for (final block in content) {
          if (block is! Map) continue;
          if (block['type'] == 'text' && block['text'] != null) {
            final cleaned = _stripCodeFences(block['text'].toString());
            if (cleaned != null) return cleaned;
          }
        }
        return null;
    }
  }

  /// Extracts the first non-thought text payload from a Gemini response envelope,
  /// stripping optional markdown code fences if present.
  @visibleForTesting
  static String? extractResponseText(Map<dynamic, dynamic> envelope) {
    final candidates = envelope['candidates'];
    if (candidates is! List || candidates.isEmpty || candidates.first is! Map) {
      return null;
    }
    final content = (candidates.first as Map)['content'];
    final parts = content is Map ? content['parts'] : null;
    if (parts is! List || parts.isEmpty) return null;

    String? text;
    for (final part in parts) {
      if (part is! Map) continue;
      if (part['thought'] == true) continue;
      final candidate = part['text']?.toString();
      if (candidate != null && candidate.trim().isNotEmpty) {
        text = candidate.trim();
        break;
      }
    }
    if (text == null) return null;
    if (text.startsWith('```')) {
      final firstNewline = text.indexOf('\n');
      final lastFence = text.lastIndexOf('```');
      if (firstNewline != -1 && lastFence > firstNewline) {
        text = text.substring(firstNewline + 1, lastFence).trim();
      }
    }
    return text.isEmpty ? null : text;
  }

  @visibleForTesting
  static String formatNetworkError(
    Object error, {
    required int elapsedMs,
  }) {
    if (error is TimeoutException) {
      final int secs = (elapsedMs / 1000).round().clamp(1, 999);
      return 'Gemini took too long to respond (${secs}s). Please try again or switch model in Settings.';
    }
    if (error is HandshakeException || error is TlsException) {
      return 'Secure connection to Gemini failed. Check your device date/time and network.';
    }
    if (error is SocketException) {
      return 'Could not connect to Gemini. Check your Wi-Fi or mobile data and try again.';
    }
    if (error is FormatException) {
      return 'Gemini returned malformed JSON. Please try again.';
    }
    return 'Could not reach Gemini. Please try again.';
  }

  static bool _isInvalidApiKeyError(Uint8List rawBytes) {
    try {
      final dynamic decoded = jsonDecode(utf8.decode(rawBytes));
      if (decoded is! Map) return false;
      final dynamic err = decoded['error'];
      if (err is! Map) return false;
      final dynamic details = err['details'];
      if (details is List) {
        for (final item in details) {
          if (item is Map && item['reason'] == 'API_KEY_INVALID') return true;
        }
      }
      final String msg = err['message']?.toString().toLowerCase() ?? '';
      return msg.contains('api key not valid');
    } catch (_) {
      return false;
    }
  }

  static Future<Uint8List?> _readCapped(HttpClientResponse response) async {
    if (response.contentLength > _maxResponseBytes) return null;
    final BytesBuilder builder = BytesBuilder(copy: false);
    int total = 0;
    await for (final chunk in response.timeout(_requestTimeout)) {
      total += chunk.length;
      if (total > _maxResponseBytes) return null;
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static Future<AiAgentPlanResult> planChanges({
    required WorkoutState appState,
    required String prompt,
    AiAgentMode mode = AiAgentMode.workout,
  }) async {
    if (!appState.aiAgentEnabled) {
      return const AiAgentPlanResult(
        success: false,
        message: 'AI Features are disabled. Enable them in Settings first.',
      );
    }
    final GeminiModelOption modelOption = effectiveModelFor(appState);
    final AiProvider provider = modelOption.provider;
    final String apiKey = apiKeyFor(appState, provider);
    if (apiKey.isEmpty) {
      return const AiAgentPlanResult(
        success: false,
        message:
            'Add an API key (Gemini, ChatGPT, Claude, or DeepSeek) in Settings first.',
      );
    }
    final String trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) {
      return AiAgentPlanResult(
        success: false,
        message: mode.hintText,
      );
    }
    if (trimmedPrompt.length > 2000) {
      return const AiAgentPlanResult(
        success: false,
        message: 'Prompt is too long (max 2000 characters).',
      );
    }

    final String model = modelOption.id;
    final Uri uri = _endpointFor(modelOption);
    final String requestBody = jsonEncode(
      buildProviderPayload(
        modelOption: modelOption,
        appState: appState,
        prompt: trimmedPrompt,
        mode: mode,
      ),
    );

    final Stopwatch stopwatch = Stopwatch()..start();
    String phase = 'connect';
    final HttpClient client = HttpClient()..connectionTimeout = _connectTimeout;
    try {
      final HttpClientRequest req =
          await client.postUrl(uri).timeout(_connectTimeout);
      phase = 'send';
      _applyAuthHeaders(req, provider, apiKey);
      final List<int> bodyBytes = utf8.encode(requestBody);
      req.headers.contentLength = bodyBytes.length;
      req.add(bodyBytes);

      final HttpClientResponse resp = await req.close().timeout(_requestTimeout);
      phase = 'read';
      final Uint8List? rawBytes = await _readCapped(resp);
      if (rawBytes == null) {
        return const AiAgentPlanResult(
          success: false,
          message: 'Response exceeded the safe size limit.',
        );
      }

      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        if (resp.statusCode == 400) {
          if (provider == AiProvider.gemini && _isInvalidApiKeyError(rawBytes)) {
            return AiAgentPlanResult(
              success: false,
              message:
                  'Invalid ${provider.label} API key (HTTP 400). Verify your key in Settings.',
            );
          }
          return AiAgentPlanResult(
            success: false,
            message:
                '${provider.label} rejected the request (HTTP 400). Verify your API key and model.',
          );
        }
        if (resp.statusCode == 401 || resp.statusCode == 403) {
          return AiAgentPlanResult(
            success: false,
            message:
                'Invalid or unauthorized ${provider.label} API key (HTTP ${resp.statusCode}).',
          );
        }
        if (resp.statusCode == 404) {
          return AiAgentPlanResult(
            success: false,
            message:
                'Model "$model" was not found (HTTP 404). Try switching model in Settings.',
          );
        }
        if (resp.statusCode == 429) {
          return AiAgentPlanResult(
            success: false,
            message:
                '${provider.label} rate limit or quota reached (HTTP 429). Please wait and try again.',
          );
        }
        return AiAgentPlanResult(
          success: false,
          message:
              '${provider.label} API error (HTTP ${resp.statusCode}). Please try again.',
        );
      }

      final dynamic envelope = jsonDecode(utf8.decode(rawBytes));
      if (envelope is! Map) {
        return AiAgentPlanResult(
          success: false,
          message: 'Unexpected response format from ${provider.label}.',
        );
      }
      final String? textJson = extractProviderResponseText(provider, envelope);
      if (textJson == null) {
        return AiAgentPlanResult(
          success: false,
          message: '${provider.label} returned empty JSON instructions.',
        );
      }

      final dynamic parsed = jsonDecode(textJson);
      if (parsed is! Map) {
        return AiAgentPlanResult(
          success: false,
          message: '${provider.label} returned an invalid action plan.',
        );
      }
      final String reply = (parsed['reply']?.toString() ?? 'Plan ready.').trim();
      final List<AiWorkoutAction> actions = _parseActions(parsed['actions']);
      return AiAgentPlanResult(
        success: true,
        message: reply.isNotEmpty ? reply : 'Plan ready.',
        actions: actions,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'AiAgent error '
          '(provider=${provider.id}, phase=$phase, model=$model, elapsedMs=${stopwatch.elapsedMilliseconds}): '
          '${_redactKey(e.runtimeType.toString(), apiKey)}',
        );
      }
      return AiAgentPlanResult(
        success: false,
        message: formatNetworkError(e, elapsedMs: stopwatch.elapsedMilliseconds),
      );
    } finally {
      stopwatch.stop();
      client.close(force: true);
    }
  }

  static String? _cleanText(dynamic raw, {int maxLen = 120}) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty) return null;
    return s.length > maxLen ? s.substring(0, maxLen) : s;
  }

  static int? _cleanInt(dynamic raw, {int min = 1, int max = 1000}) {
    if (raw is! num || !raw.isFinite) return null;
    return raw.toInt().clamp(min, max);
  }

  static double? _cleanDouble(dynamic raw, {double min = 0.0, double max = 5000.0}) {
    if (raw is! num || !raw.isFinite) return null;
    return raw.toDouble().clamp(min, max).toDouble();
  }

  static List<int> _cleanWeekdays(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<num>()
        .where((n) => n.isFinite)
        .map((n) => n.toInt())
        .where((d) => d >= 1 && d <= 7)
        .toSet()
        .toList()
      ..sort();
  }

  static List<AiWorkoutAction> _parseActions(dynamic rawActions) {
    if (rawActions is! List) return const [];
    final results = <AiWorkoutAction>[];
    for (final raw in rawActions.take(_maxActions)) {
      if (raw is! Map) continue;
      final String typeStr = raw['type']?.toString().trim() ?? '';
      final AiWorkoutActionType? type = switch (typeStr) {
        'add_day' => AiWorkoutActionType.addDay,
        'rename_day' => AiWorkoutActionType.renameDay,
        'delete_day' => AiWorkoutActionType.deleteDay,
        'set_schedule' => AiWorkoutActionType.setSchedule,
        'add_workout' => AiWorkoutActionType.addWorkout,
        'update_workout' => AiWorkoutActionType.updateWorkout,
        'delete_workout' => AiWorkoutActionType.deleteWorkout,
        'add_divider' => AiWorkoutActionType.addDivider,
        'set_run_goal' => AiWorkoutActionType.setRunGoal,
        'set_run_units' => AiWorkoutActionType.setRunUnits,
        'add_run' => AiWorkoutActionType.addRun,
        'delete_run' => AiWorkoutActionType.deleteRun,
        'log_food' => AiWorkoutActionType.logFood,
        'delete_food_log' => AiWorkoutActionType.deleteFoodLog,
        'save_custom_food' => AiWorkoutActionType.saveCustomFood,
        'set_nutrition_goal' => AiWorkoutActionType.setNutritionGoal,
        _ => null,
      };
      if (type == null) continue;

      final List<WorkoutItem> initialWorkouts = <WorkoutItem>[];
      if (type == AiWorkoutActionType.addDay && raw['initialWorkouts'] is List) {
        for (final item in (raw['initialWorkouts'] as List).take(_maxInitialWorkouts)) {
          if (item is! Map) continue;
          final bool isDivider = item['isDivider'] is bool ? item['isDivider'] as bool : false;
          final String name = _cleanText(item['name'], maxLen: 80) ?? (isDivider ? '' : 'Exercise');
          initialWorkouts.add(
            WorkoutItem(
              id: '',
              name: name,
              sets: isDivider ? 0 : (_cleanInt(item['sets'], min: 1, max: 100) ?? 3),
              reps: isDivider ? 0 : (_cleanInt(item['reps'], min: 1, max: 1000) ?? 10),
              rpe: isDivider ? null : _cleanText(item['rpe'], maxLen: 16),
              isDivider: isDivider,
            ),
          );
        }
      }

      results.add(
        AiWorkoutAction(
          type: type,
          dayId: _cleanText(raw['dayId'], maxLen: 120),
          dayName: _cleanText(raw['dayName'], maxLen: 80),
          newName: _cleanText(raw['newName'], maxLen: 80),
          workoutId: _cleanText(raw['workoutId'], maxLen: 120),
          workoutName: _cleanText(raw['workoutName'] ?? raw['foodName'], maxLen: 80),
          sets: _cleanInt(raw['sets'], min: 1, max: 100),
          reps: _cleanInt(raw['reps'], min: 1, max: 1000),
          rpe: raw.containsKey('rpe') ? (raw['rpe']?.toString().trim() ?? '') : null,
          scheduledDays: _cleanWeekdays(raw['scheduledDays']),
          initialWorkouts: initialWorkouts,
          runId: _cleanText(raw['runId'], maxLen: 120),
          distanceKm: _cleanDouble(raw['distanceKm'], min: 0.0, max: 200.0),
          durationMinutes: _cleanInt(raw['durationMinutes'], min: 1, max: 1440),
          calories: _cleanInt(raw['calories'], min: 0, max: 10000),
          useMiles: raw['useMiles'] is bool ? raw['useMiles'] as bool : null,
          foodLogId: _cleanText(raw['foodLogId'], maxLen: 120),
          meal: raw['meal'] != null ? MealCategory.fromId(raw['meal'].toString()) : null,
          servingLabel: _cleanText(raw['servingLabel'], maxLen: 60),
          servings: _cleanDouble(raw['servings'], min: 0.05, max: 50.0),
          protein: _cleanDouble(raw['protein'], min: 0.0, max: 500.0),
          carbs: _cleanDouble(raw['carbs'], min: 0.0, max: 1000.0),
          fat: _cleanDouble(raw['fat'], min: 0.0, max: 500.0),
          goalType: raw['goalType'] != null
              ? NutritionGoalType.fromId(raw['goalType'].toString())
              : null,
          activityLevel: raw['activityLevel'] != null
              ? ActivityLevel.fromId(raw['activityLevel'].toString())
              : null,
          weeklyRateKg: _cleanDouble(raw['weeklyRateKg'], min: 0.0, max: 1.5),
          customTargetCalories:
              _cleanInt(raw['customTargetCalories'], min: 1000, max: 8000),
          customProteinGrams:
              _cleanInt(raw['customProteinGrams'], min: 20, max: 500),
        ),
      );
    }
    return results;
  }

  /// Analyzes a meal photo using the selected provider's multimodal vision API.
  /// Rejects text-only models (e.g. `deepseek-v4-pro`) cleanly before making a request.
  static Future<FoodScanResponse> analyzeFoodPhoto({
    required WorkoutState appState,
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
    String? correctionPrompt,
    FoodScanResult? previousResult,
  }) async {
    if (!appState.aiAgentEnabled) {
      return const FoodScanResponse(
        success: false,
        message: 'AI Features are disabled. Enable them in Settings first.',
      );
    }
    final GeminiModelOption modelOption = effectiveModelFor(appState);
    if (!modelOption.supportsVision) {
      return FoodScanResponse(
        success: false,
        message:
            '${modelOption.label} does not support AI food image scanning. Switch to a vision-capable model.',
      );
    }
    final AiProvider provider = modelOption.provider;
    final String apiKey = apiKeyFor(appState, provider);
    if (apiKey.isEmpty) {
      return const FoodScanResponse(
        success: false,
        message:
            'Add an API key (Gemini, ChatGPT, Claude, or DeepSeek) in Settings first.',
      );
    }
    if (imageBytes.isEmpty || imageBytes.length > 5 * 1024 * 1024) {
      return const FoodScanResponse(
        success: false,
        message: 'Image size must be under 5 MB.',
      );
    }

    final String model = modelOption.id;
    final Uri uri = _endpointFor(modelOption);

    final String baseInstruction =
        'Analyze this food photo carefully, count discrete visible items, and estimate realistic calories and macronutrients. '
        'Return ONLY a single JSON object (no markdown fences) matching:\n'
        '{"name":"Concise meal name","suggestedMeal":"breakfast|lunch|dinner|snack",'
        '"servings":3,"servingUnit":"pancake",'
        '"calories":550,"protein":32,"carbs":48,"fat":22,'
        '"healthScore":7,"healthNote":"Short 1-line note",'
        '"items":[{"name":"Ingredient","calories":320,"x":0.5,"y":0.45}]}\n'
        'Rules:\n'
        '- IMPORTANT: Carefully count discrete main items in stacks or groups! '
        'For example, a stack of 3 pancakes MUST return "servings":3 and "servingUnit":"pancake"; '
        '2 fried eggs -> "servings":2, "servingUnit":"egg"; 4 slices of pizza -> "servings":4, "servingUnit":"slice". '
        'Use "servings":1 and "servingUnit":"plate" (or "bowl") only when the dish cannot be counted as individual pieces.\n'
        '- "calories", "protein", "carbs", "fat", and "items" calories are the TOTAL for all counted servings combined.\n'
        '- "items" lists up to 4 visible components with normalized photo coordinates x (0.15..0.85) and y (0.18..0.78), spread apart so labels do not overlap.\n'
        '- "healthScore" is an integer from 1 to 10.';

    final String userPrompt = (correctionPrompt != null && correctionPrompt.trim().isNotEmpty)
        ? 'Previous estimate: ${previousResult?.name ?? "meal"} '
            '(${previousResult?.calories ?? 0} kcal, P ${previousResult?.protein ?? 0}g, '
            'C ${previousResult?.carbs ?? 0}g, F ${previousResult?.fat ?? 0}g). '
            'User correction: ${correctionPrompt.trim()}. '
            'Re-estimate accurately using the photo and correction.'
        : 'Identify the meal and estimate calories, carbs, protein, fats, health score, and visible components.';

    final String b64 = base64Encode(imageBytes);
    final Map<String, dynamic> payload = switch (provider) {
      AiProvider.gemini => {
          'system_instruction': {
            'parts': [
              {'text': baseInstruction},
            ],
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {
                  'inline_data': {'mime_type': mimeType, 'data': b64},
                },
                {'text': userPrompt},
              ],
            },
          ],
          'generationConfig': {
            'responseMimeType': 'application/json',
            'thinkingConfig': {
              'thinkingLevel': model == 'gemini-3.5-flash-lite' ? 'minimal' : 'low',
              'includeThoughts': false,
            },
          },
        },
      AiProvider.openai => {
          'model': model,
          'reasoning_effort': 'low',
          'max_completion_tokens': 4096,
          'response_format': {'type': 'json_object'},
          'messages': [
            {'role': 'system', 'content': baseInstruction},
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': userPrompt},
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:$mimeType;base64,$b64'},
                },
              ],
            },
          ],
        },
      AiProvider.deepseek => {
          'model': model,
          'max_tokens': 4096,
          'response_format': {'type': 'json_object'},
          'messages': [
            {'role': 'system', 'content': baseInstruction},
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': userPrompt},
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:$mimeType;base64,$b64'},
                },
              ],
            },
          ],
        },
      AiProvider.claude => {
          'model': model,
          'max_tokens': 4096,
          'system': baseInstruction,
          'messages': [
            {
              'role': 'user',
              'content': [
                {
                  'type': 'image',
                  'source': {
                    'type': 'base64',
                    'media_type': mimeType,
                    'data': b64,
                  },
                },
                {'type': 'text', 'text': userPrompt},
              ],
            },
          ],
        },
    };
    final String requestBody = jsonEncode(payload);

    final Stopwatch sw = Stopwatch()..start();
    String phase = 'connect';
    final HttpClient client = HttpClient()..connectionTimeout = _connectTimeout;
    try {
      final HttpClientRequest req =
          await client.postUrl(uri).timeout(_connectTimeout);
      phase = 'send';
      _applyAuthHeaders(req, provider, apiKey);
      final List<int> bodyBytes = utf8.encode(requestBody);
      req.headers.contentLength = bodyBytes.length;
      req.add(bodyBytes);

      final HttpClientResponse resp = await req.close().timeout(_requestTimeout);
      phase = 'read';
      final Uint8List? rawBytes = await _readCapped(resp);
      if (rawBytes == null) {
        return const FoodScanResponse(
          success: false,
          message: 'Response exceeded safe size limit.',
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        if (resp.statusCode == 400 &&
            provider == AiProvider.gemini &&
            _isInvalidApiKeyError(rawBytes)) {
          return FoodScanResponse(
            success: false,
            message: 'Invalid ${provider.label} API key (HTTP 400). Check Settings.',
          );
        }
        if (resp.statusCode == 401 || resp.statusCode == 403) {
          return FoodScanResponse(
            success: false,
            message:
                'Invalid or unauthorized ${provider.label} API key (HTTP ${resp.statusCode}).',
          );
        }
        return FoodScanResponse(
          success: false,
          message:
              '${provider.label} error (HTTP ${resp.statusCode}). Please try again.',
        );
      }

      final dynamic envelope = jsonDecode(utf8.decode(rawBytes));
      if (envelope is! Map) {
        return FoodScanResponse(
          success: false,
          message: 'Unexpected response from ${provider.label}.',
        );
      }
      final String? textJson = extractProviderResponseText(provider, envelope);
      if (textJson == null) {
        return FoodScanResponse(
          success: false,
          message: '${provider.label} did not return meal details.',
        );
      }
      final FoodScanResult? parsed = parseFoodScanJson(textJson);
      if (parsed == null) {
        return const FoodScanResponse(
          success: false,
          message: 'Could not read meal nutrition data. Try another photo.',
        );
      }
      return FoodScanResponse(
        success: true,
        message: 'Meal analyzed.',
        result: parsed,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'FoodScan error '
          '(provider=${provider.id}, phase=$phase, model=$model, elapsedMs=${sw.elapsedMilliseconds}): '
          '${_redactKey(e.runtimeType.toString(), apiKey)}',
        );
      }
      return FoodScanResponse(
        success: false,
        message: formatNetworkError(e, elapsedMs: sw.elapsedMilliseconds),
      );
    } finally {
      sw.stop();
      client.close(force: true);
    }
  }

  @visibleForTesting
  static FoodScanResult? parseFoodScanJson(String rawJson) {
    try {
      final dynamic decoded = jsonDecode(rawJson);
      if (decoded is! Map) return null;
      final String name = _cleanText(decoded['name'], maxLen: 80) ?? 'Scanned Meal';
      final MealCategory meal =
          MealCategory.fromId(decoded['suggestedMeal']?.toString());
      final int calories = _cleanInt(decoded['calories'], min: 0, max: 10000) ?? 0;
      final double protein = _cleanDouble(decoded['protein'], max: 500) ?? 0;
      final double carbs = _cleanDouble(decoded['carbs'], max: 1000) ?? 0;
      final double fat = _cleanDouble(decoded['fat'], max: 500) ?? 0;
      final int healthScore =
          _cleanInt(decoded['healthScore'], min: 1, max: 10) ?? 6;
      final int servings =
          _cleanInt(decoded['servings'], min: 1, max: 50) ?? 1;
      final String servingUnit =
          _cleanText(decoded['servingUnit'], maxLen: 24) ?? '';
      final String healthNote =
          _cleanText(decoded['healthNote'], maxLen: 140) ?? '';
      final List<FoodScanItem> items = <FoodScanItem>[];
      if (decoded['items'] is List) {
        for (final raw in (decoded['items'] as List).take(5)) {
          if (raw is! Map) continue;
          final String iName = _cleanText(raw['name'], maxLen: 36) ?? '';
          if (iName.isEmpty) continue;
          items.add(
            FoodScanItem(
              name: iName,
              calories: _cleanInt(raw['calories'], min: 0, max: 5000) ?? 0,
              x: _cleanDouble(raw['x'], min: 0.14, max: 0.86) ?? 0.5,
              y: _cleanDouble(raw['y'], min: 0.18, max: 0.78) ?? 0.45,
            ),
          );
        }
      }
      return FoodScanResult(
        name: name,
        suggestedMeal: meal,
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
        healthScore: healthScore,
        healthNote: healthNote,
        servings: servings,
        servingUnit: servingUnit,
        items: items,
      );
    } catch (_) {
      return null;
    }
  }

  static WorkoutDay? _findDay(WorkoutState state, AiWorkoutAction action) {
    if (action.dayId != null) {
      for (final d in state.days) {
        if (d.id == action.dayId) return d;
      }
    }
    if (action.dayName != null) {
      final target = action.dayName!.toLowerCase();
      for (final d in state.days) {
        if (d.name.trim().toLowerCase() == target) return d;
      }
    }
    return null;
  }

  static WorkoutItem? _findWorkout(WorkoutDay day, AiWorkoutAction action) {
    if (action.workoutId != null) {
      for (final w in day.workouts) {
        if (w.id == action.workoutId) return w;
      }
    }
    if (action.workoutName != null) {
      final target = action.workoutName!.toLowerCase();
      for (final w in day.workouts) {
        if (w.name.trim().toLowerCase() == target) return w;
      }
    }
    return null;
  }

  /// Applies approved [actions] to [state] and persists once. Returns number of applied actions.
  static int applyActions(WorkoutState state, List<AiWorkoutAction> actions) {
    int seq = 0;
    final int baseTs = DateTime.now().microsecondsSinceEpoch;
    String nextId(String prefix) => '${prefix}_${baseTs}_${seq++}';

    int workoutApplied = 0;
    int runApplied = 0;
    int nutritionApplied = 0;
    for (final action in actions) {
      switch (action.type) {
        case AiWorkoutActionType.addDay:
          final String name = action.newName ?? action.dayName ?? 'Workout Day';
          final newItems = action.initialWorkouts
              .map((w) => WorkoutItem(
                    id: nextId('aiw'),
                    name: w.name,
                    sets: w.sets,
                    reps: w.reps,
                    rpe: w.rpe,
                    isDivider: w.isDivider,
                  ))
              .toList();
          state.days.add(
            WorkoutDay(
              id: nextId('aid'),
              name: name,
              workouts: newItems,
              scheduledDays: List<int>.from(action.scheduledDays),
            ),
          );
          workoutApplied++;
          break;
        case AiWorkoutActionType.renameDay:
          final day = _findDay(state, action);
          if (day != null && action.newName != null && action.newName!.isNotEmpty) {
            day.name = action.newName!;
            workoutApplied++;
          }
          break;
        case AiWorkoutActionType.deleteDay:
          final day = _findDay(state, action);
          if (day != null) {
            state.days.removeWhere((d) => d.id == day.id);
            workoutApplied++;
          }
          break;
        case AiWorkoutActionType.setSchedule:
          final day = _findDay(state, action);
          if (day != null) {
            day.scheduledDays = List<int>.from(action.scheduledDays);
            workoutApplied++;
          }
          break;
        case AiWorkoutActionType.addWorkout:
          final day = _findDay(state, action);
          if (day != null && action.workoutName != null && action.workoutName!.isNotEmpty) {
            day.workouts.add(
              WorkoutItem(
                id: nextId('aiw'),
                name: action.workoutName!,
                sets: action.sets ?? 3,
                reps: action.reps ?? 10,
                rpe: (action.rpe != null && action.rpe!.isNotEmpty) ? action.rpe : null,
              ),
            );
            workoutApplied++;
          }
          break;
        case AiWorkoutActionType.updateWorkout:
          final day = _findDay(state, action);
          if (day == null) break;
          final w = _findWorkout(day, action);
          if (w == null) break;
          if (action.newName != null && action.newName!.isNotEmpty) {
            w.name = action.newName!;
          }
          if (!w.isDivider) {
            if (action.sets != null) w.sets = action.sets!;
            if (action.reps != null) w.reps = action.reps!;
            if (action.rpe != null) {
              w.rpe = action.rpe!.isEmpty ? null : action.rpe;
            }
          }
          workoutApplied++;
          break;
        case AiWorkoutActionType.deleteWorkout:
          final day = _findDay(state, action);
          if (day == null) break;
          final w = _findWorkout(day, action);
          if (w != null) {
            day.workouts.removeWhere((item) => item.id == w.id);
            workoutApplied++;
          }
          break;
        case AiWorkoutActionType.addDivider:
          final day = _findDay(state, action);
          if (day != null) {
            day.workouts.add(
              WorkoutItem(
                id: nextId('aiw'),
                name: action.newName ?? action.workoutName ?? '',
                sets: 0,
                reps: 0,
                isDivider: true,
              ),
            );
            workoutApplied++;
          }
          break;
        case AiWorkoutActionType.setRunGoal:
          if (action.distanceKm != null) {
            state.setRunTargetDistanceKm(action.distanceKm!);
            runApplied++;
          }
          break;
        case AiWorkoutActionType.setRunUnits:
          if (action.useMiles != null && state.runUseMiles != action.useMiles!) {
            state.setRunUseMiles(action.useMiles!);
            runApplied++;
          }
          break;
        case AiWorkoutActionType.addRun:
          final double km = action.distanceKm ?? 3.0;
          final int mins = action.durationMinutes ?? (km * 6).round().clamp(1, 300);
          final DateTime end = DateTime.now();
          final DateTime start = end.subtract(Duration(minutes: mins));
          final int kcal = action.calories ??
              (state.effectiveWeightKg * km * 1.036).round().clamp(10, 5000);
          state.runHistory.add(
            RunSession(
              id: nextId('air'),
              title: action.newName ?? action.workoutName ?? 'Logged Run',
              startTime: start,
              endTime: end,
              durationSeconds: mins * 60,
              distanceMeters: km * 1000.0,
              calories: kcal,
              usedGps: false,
              routePoints: const [],
            ),
          );
          runApplied++;
          break;
        case AiWorkoutActionType.deleteRun:
          final int before = state.runHistory.length;
          if (action.runId != null) {
            state.runHistory.removeWhere((r) => r.id == action.runId);
          } else if (action.newName != null || action.workoutName != null) {
            final target = (action.newName ?? action.workoutName!).toLowerCase();
            final idx = state.runHistory
                .indexWhere((r) => r.title.trim().toLowerCase() == target);
            if (idx >= 0) state.runHistory.removeAt(idx);
          }
          if (state.runHistory.length != before) runApplied++;
          break;
        case AiWorkoutActionType.logFood:
          final DateTime now = DateTime.now();
          final double s = (action.servings ?? 1.0).clamp(0.05, 50.0);
          state.foodLogs.add(
            FoodLogEntry(
              id: nextId('aif'),
              dateKey: CalorieCalculator.dateKey(now),
              meal: action.meal ?? MealCategory.snack,
              name: action.workoutName ?? action.newName ?? 'Meal',
              servingLabel: action.servingLabel ?? '1 serving',
              servings: s,
              calories: ((action.calories ?? 0) * s).round(),
              protein: (action.protein ?? 0) * s,
              carbs: (action.carbs ?? 0) * s,
              fat: (action.fat ?? 0) * s,
              loggedAt: now,
            ),
          );
          nutritionApplied++;
          break;
        case AiWorkoutActionType.deleteFoodLog:
          final int before = state.foodLogs.length;
          if (action.foodLogId != null) {
            state.foodLogs.removeWhere((e) => e.id == action.foodLogId);
          } else if (action.workoutName != null || action.newName != null) {
            final target = (action.workoutName ?? action.newName!).toLowerCase();
            final idx = state.foodLogs
                .indexWhere((e) => e.name.trim().toLowerCase() == target);
            if (idx >= 0) state.foodLogs.removeAt(idx);
          }
          if (state.foodLogs.length != before) nutritionApplied++;
          break;
        case AiWorkoutActionType.saveCustomFood:
          state.customFoods.add(
            FoodItem(
              id: nextId('aicf'),
              name: action.workoutName ?? action.newName ?? 'Custom Food',
              category: 'Custom',
              servingLabel: action.servingLabel ?? '1 serving',
              calories: action.calories ?? 0,
              protein: action.protein ?? 0,
              carbs: action.carbs ?? 0,
              fat: action.fat ?? 0,
              isCustom: true,
            ),
          );
          nutritionApplied++;
          break;
        case AiWorkoutActionType.setNutritionGoal:
          state.nutritionSettings = state.nutritionSettings.copyWith(
            goalType: action.goalType,
            activityLevel: action.activityLevel,
            weeklyRateKg: action.weeklyRateKg,
            customTargetCalories: action.customTargetCalories,
            clearCustomTarget:
                action.customTargetCalories == null && action.goalType != null,
            customProteinGrams: action.customProteinGrams,
          );
          nutritionApplied++;
          break;
      }
    }

    if (workoutApplied > 0) state.commitBulkWorkoutChanges();
    if (runApplied > 0) state.commitBulkRunChanges();
    if (nutritionApplied > 0) state.commitBulkNutritionChanges();
    return workoutApplied + runApplied + nutritionApplied;
  }
}
