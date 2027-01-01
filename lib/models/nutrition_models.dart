import 'dart:math' as math;

enum NutritionGoalType {
  cut('cut', 'Fat Loss'),
  maintain('maintain', 'Maintain'),
  bulk('bulk', 'Lean Bulk');

  final String id;
  final String label;
  const NutritionGoalType(this.id, this.label);

  static NutritionGoalType fromId(String? raw) {
    for (final g in NutritionGoalType.values) {
      if (g.id == raw) return g;
    }
    return NutritionGoalType.maintain;
  }
}

enum ActivityLevel {
  sedentary('sedentary', 'Sedentary', 'Desk job, little exercise', 1.2),
  light('light', 'Light', '1–3 workouts / week', 1.375),
  moderate('moderate', 'Moderate', '3–5 workouts / week', 1.55),
  active('active', 'Active', '6–7 workouts / week', 1.725),
  veryActive('very_active', 'Very Active', 'Physical job + training', 1.9);

  final String id;
  final String label;
  final String subtitle;
  final double multiplier;
  const ActivityLevel(this.id, this.label, this.subtitle, this.multiplier);

  static ActivityLevel fromId(String? raw) {
    for (final a in ActivityLevel.values) {
      if (a.id == raw) return a;
    }
    return ActivityLevel.moderate;
  }
}

enum MealCategory {
  breakfast('breakfast', 'Breakfast'),
  lunch('lunch', 'Lunch'),
  dinner('dinner', 'Dinner'),
  snack('snack', 'Snacks');

  final String id;
  final String label;
  const MealCategory(this.id, this.label);

  static MealCategory fromId(String? raw) {
    for (final m in MealCategory.values) {
      if (m.id == raw) return m;
    }
    return MealCategory.lunch;
  }
}

class FoodItem {
  final String id;
  final String name;
  final String category;
  final String servingLabel;
  final double servingGrams;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final bool isCustom;

  const FoodItem({
    required this.id,
    required this.name,
    this.category = 'General',
    required this.servingLabel,
    this.servingGrams = 100.0,
    required this.calories,
    this.protein = 0.0,
    this.carbs = 0.0,
    this.fat = 0.0,
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'servingLabel': servingLabel,
        'servingGrams': servingGrams,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'isCustom': isCustom,
      };

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    double safeDouble(dynamic v, {double fallback = 0.0, double max = 5000.0}) =>
        (v is num && v.isFinite) ? v.toDouble().clamp(0.0, max).toDouble() : fallback;
    int safeInt(dynamic v, {int fallback = 0, int max = 10000}) =>
        (v is num && v.isFinite) ? v.toInt().clamp(0, max) : fallback;

    final String rawId = json['id']?.toString().trim() ?? '';
    final String rawName = json['name']?.toString().trim() ?? '';
    final String rawServing = json['servingLabel']?.toString().trim() ?? '';

    return FoodItem(
      id: rawId.isNotEmpty
          ? rawId
          : 'cf_${DateTime.now().microsecondsSinceEpoch}',
      name: rawName.isNotEmpty ? rawName : 'Custom Food',
      category: json['category']?.toString().trim().isNotEmpty == true
          ? json['category'].toString().trim()
          : 'Custom',
      servingLabel: rawServing.isNotEmpty ? rawServing : '1 serving',
      servingGrams: safeDouble(json['servingGrams'], fallback: 100.0, max: 5000.0),
      calories: safeInt(json['calories'], max: 10000),
      protein: safeDouble(json['protein'], max: 500.0),
      carbs: safeDouble(json['carbs'], max: 1000.0),
      fat: safeDouble(json['fat'], max: 500.0),
      isCustom: json['isCustom'] is bool ? json['isCustom'] as bool : true,
    );
  }
}

class FoodLogEntry {
  final String id;
  final String dateKey; // YYYY-MM-DD
  final MealCategory meal;
  final String name;
  final String servingLabel;
  final double servings;
  final int calories; // Total calories for logged servings
  final double protein; // Total grams
  final double carbs; // Total grams
  final double fat; // Total grams
  final DateTime loggedAt;

  const FoodLogEntry({
    required this.id,
    required this.dateKey,
    required this.meal,
    required this.name,
    required this.servingLabel,
    this.servings = 1.0,
    required this.calories,
    this.protein = 0.0,
    this.carbs = 0.0,
    this.fat = 0.0,
    required this.loggedAt,
  });

  FoodLogEntry copyWith({
    MealCategory? meal,
    double? servings,
    int? calories,
    double? protein,
    double? carbs,
    double? fat,
  }) =>
      FoodLogEntry(
        id: id,
        dateKey: dateKey,
        meal: meal ?? this.meal,
        name: name,
        servingLabel: servingLabel,
        servings: servings ?? this.servings,
        calories: calories ?? this.calories,
        protein: protein ?? this.protein,
        carbs: carbs ?? this.carbs,
        fat: fat ?? this.fat,
        loggedAt: loggedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'meal': meal.id,
        'name': name,
        'servingLabel': servingLabel,
        'servings': servings,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'loggedAt': loggedAt.toIso8601String(),
      };

  static final RegExp _dateKeyRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  factory FoodLogEntry.fromJson(Map<String, dynamic> json) {
    double safeDouble(dynamic v, {double min = 0.0, double fallback = 0.0, double max = 5000.0}) =>
        (v is num && v.isFinite) ? v.toDouble().clamp(min, max).toDouble() : fallback;
    int safeInt(dynamic v, {int fallback = 0, int max = 20000}) =>
        (v is num && v.isFinite) ? v.toInt().clamp(0, max) : fallback;

    final DateTime parsedAt =
        DateTime.tryParse(json['loggedAt']?.toString() ?? '') ?? DateTime.now();
    final String rawKey = json['dateKey']?.toString().trim() ?? '';
    final String validKey =
        _dateKeyRe.hasMatch(rawKey) ? rawKey : CalorieCalculator.dateKey(parsedAt);
    final String rawId = json['id']?.toString().trim() ?? '';
    final String rawName = json['name']?.toString().trim() ?? '';
    final String rawServing = json['servingLabel']?.toString().trim() ?? '';

    return FoodLogEntry(
      id: rawId.isNotEmpty
          ? rawId
          : 'fl_${parsedAt.microsecondsSinceEpoch}',
      dateKey: validKey,
      meal: MealCategory.fromId(json['meal']?.toString()),
      name: rawName.isNotEmpty ? rawName : 'Food',
      servingLabel: rawServing.isNotEmpty ? rawServing : '1 serving',
      servings: safeDouble(json['servings'], min: 0.05, fallback: 1.0, max: 50.0),
      calories: safeInt(json['calories']),
      protein: safeDouble(json['protein'], max: 1000.0),
      carbs: safeDouble(json['carbs'], max: 2000.0),
      fat: safeDouble(json['fat'], max: 1000.0),
      loggedAt: parsedAt,
    );
  }
}

class NutritionSettings {
  final NutritionGoalType goalType;
  final ActivityLevel activityLevel;
  final double weeklyRateKg; // Magnitude (0.0 for maintain; e.g. 0.5 for cut, 0.25 for bulk)
  final int? customTargetCalories;
  final int? customProteinGrams;
  final int waterTargetMl;

  const NutritionSettings({
    this.goalType = NutritionGoalType.maintain,
    this.activityLevel = ActivityLevel.moderate,
    this.weeklyRateKg = 0.0,
    this.customTargetCalories,
    this.customProteinGrams,
    this.waterTargetMl = 2500,
  });

  NutritionSettings copyWith({
    NutritionGoalType? goalType,
    ActivityLevel? activityLevel,
    double? weeklyRateKg,
    int? customTargetCalories,
    bool clearCustomTarget = false,
    int? customProteinGrams,
    bool clearCustomProtein = false,
    int? waterTargetMl,
  }) =>
      NutritionSettings(
        goalType: goalType ?? this.goalType,
        activityLevel: activityLevel ?? this.activityLevel,
        weeklyRateKg: weeklyRateKg ?? this.weeklyRateKg,
        customTargetCalories: clearCustomTarget
            ? null
            : (customTargetCalories ?? this.customTargetCalories),
        customProteinGrams: clearCustomProtein
            ? null
            : (customProteinGrams ?? this.customProteinGrams),
        waterTargetMl: waterTargetMl ?? this.waterTargetMl,
      );

  Map<String, dynamic> toJson() => {
        'goalType': goalType.id,
        'activityLevel': activityLevel.id,
        'weeklyRateKg': weeklyRateKg,
        if (customTargetCalories != null)
          'customTargetCalories': customTargetCalories,
        if (customProteinGrams != null)
          'customProteinGrams': customProteinGrams,
        'waterTargetMl': waterTargetMl,
      };

  factory NutritionSettings.fromJson(Map<String, dynamic> json) {
    final NutritionGoalType goal =
        NutritionGoalType.fromId(json['goalType']?.toString());
    final ActivityLevel activity =
        ActivityLevel.fromId(json['activityLevel']?.toString());
    final rawRate = json['weeklyRateKg'];
    final double rate = (rawRate is num && rawRate.isFinite)
        ? rawRate.toDouble().clamp(0.0, 1.5).toDouble()
        : (goal == NutritionGoalType.cut
            ? 0.5
            : (goal == NutritionGoalType.bulk ? 0.25 : 0.0));
    final rawCustom = json['customTargetCalories'];
    final int? custom = (rawCustom is num && rawCustom.isFinite)
        ? rawCustom.toInt().clamp(1000, 8000)
        : null;
    final rawProtein = json['customProteinGrams'];
    final int? customProtein = (rawProtein is num && rawProtein.isFinite)
        ? rawProtein.toInt().clamp(20, 500)
        : null;
    final rawWater = json['waterTargetMl'];
    final int waterTarget = (rawWater is num && rawWater.isFinite)
        ? rawWater.toInt().clamp(500, 10000)
        : 2500;
    return NutritionSettings(
      goalType: goal,
      activityLevel: activity,
      weeklyRateKg: goal == NutritionGoalType.maintain ? 0.0 : rate,
      customTargetCalories: custom,
      customProteinGrams: customProtein,
      waterTargetMl: waterTarget,
    );
  }
}

class CaloriePlan {
  final int bmr;
  final int tdee;
  final int dailyOffset;
  final int targetCalories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final bool isCustomTarget;
  final bool isCustomProtein;
  final bool belowSafetyFloor;
  final bool usingEstimatedProfile;

  const CaloriePlan({
    required this.bmr,
    required this.tdee,
    required this.dailyOffset,
    required this.targetCalories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.isCustomTarget,
    this.isCustomProtein = false,
    required this.belowSafetyFloor,
    required this.usingEstimatedProfile,
  });
}

class NutritionDayTotals {
  final int calories;
  final double protein;
  final double carbs;
  final double fat;

  const NutritionDayTotals({
    this.calories = 0,
    this.protein = 0.0,
    this.carbs = 0.0,
    this.fat = 0.0,
  });
}

/// Offline Mifflin-St Jeor BMR / TDEE / goal & macro calculator.
class CalorieCalculator {
  static const double kcalPerKgFat = 7700.0;

  static String dateKey(DateTime date) {
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static int computeBmr({
    required double weightKg,
    required double heightCm,
    required int age,
    required String sex,
  }) {
    final double base = 10.0 * weightKg + 6.25 * heightCm - 5.0 * age;
    final double adjustment = switch (sex.toLowerCase()) {
      'male' => 5.0,
      'female' => -161.0,
      _ => -78.0,
    };
    return (base + adjustment).round().clamp(800, 5000);
  }

  static CaloriePlan computePlan({
    required double weightKg,
    required double heightCm,
    required int age,
    required String sex,
    required NutritionSettings settings,
    required bool usingEstimatedProfile,
  }) {
    final int bmr = computeBmr(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      sex: sex,
    );
    final int tdee = (bmr * settings.activityLevel.multiplier).round();
    final int rawOffset = (settings.weeklyRateKg * kcalPerKgFat / 7.0).round();
    final int signedOffset = switch (settings.goalType) {
      NutritionGoalType.cut => -rawOffset,
      NutritionGoalType.bulk => rawOffset,
      NutritionGoalType.maintain => 0,
    };

    final int safetyFloor = sex.toLowerCase() == 'male' ? 1500 : 1200;
    final bool isCustom = settings.customTargetCalories != null;
    final int rawTarget = isCustom
        ? settings.customTargetCalories!.clamp(1000, 8000)
        : (tdee + signedOffset);
    final int targetCalories = isCustom
        ? rawTarget
        : rawTarget.clamp(safetyFloor, 8000);
    final bool belowFloor = !isCustom && rawTarget < safetyFloor;

    // Macro split tailored to goal (honors explicit custom protein target when set)
    final double proteinPerKg = switch (settings.goalType) {
      NutritionGoalType.cut => 2.0,
      NutritionGoalType.bulk => 1.8,
      NutritionGoalType.maintain => 1.6,
    };
    final bool isCustomProtein = settings.customProteinGrams != null;
    final int maxProteinGrams = ((targetCalories * 0.45) / 4.0).round();
    final int proteinGrams = isCustomProtein
        ? settings.customProteinGrams!.clamp(20, 500)
        : (weightKg * proteinPerKg).round().clamp(40, math.max(40, maxProteinGrams));

    final int fatFromPct = ((targetCalories * 0.25) / 9.0).round();
    final int minFat = (weightKg * 0.6).round().clamp(25, 160);
    final int fatGrams = math.max(fatFromPct, minFat);

    final int remainingForCarbs =
        targetCalories - (proteinGrams * 4) - (fatGrams * 9);
    final int carbsGrams = math.max(0, (remainingForCarbs / 4.0).round());

    return CaloriePlan(
      bmr: bmr,
      tdee: tdee,
      dailyOffset: targetCalories - tdee,
      targetCalories: targetCalories,
      proteinGrams: proteinGrams,
      carbsGrams: carbsGrams,
      fatGrams: fatGrams,
      isCustomTarget: isCustom,
      isCustomProtein: isCustomProtein,
      belowSafetyFloor: belowFloor,
      usingEstimatedProfile: usingEstimatedProfile,
    );
  }
}
