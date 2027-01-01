import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/models/nutrition_models.dart';
import 'package:flutter_application_8/screens/nutrition_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CalorieCalculator math & safety bounds', () {
    test('computes Mifflin-St Jeor BMR, TDEE, fat loss, maintain, and lean bulk targets', () {
      // Male, 80kg, 180cm, 25y: BMR = 800 + 1125 - 125 + 5 = 1805
      final int maleBmr = CalorieCalculator.computeBmr(
        weightKg: 80,
        heightCm: 180,
        age: 25,
        sex: 'male',
      );
      expect(maleBmr, 1805);

      // Female, 60kg, 165cm, 30y: BMR = 600 + 1031.25 - 150 - 161 = 1320.25 -> 1320
      final int femaleBmr = CalorieCalculator.computeBmr(
        weightKg: 60,
        heightCm: 165,
        age: 30,
        sex: 'female',
      );
      expect(femaleBmr, 1320);

      final maintain = CalorieCalculator.computePlan(
        weightKg: 80,
        heightCm: 180,
        age: 25,
        sex: 'male',
        settings: const NutritionSettings(
          goalType: NutritionGoalType.maintain,
          activityLevel: ActivityLevel.moderate,
        ),
        usingEstimatedProfile: false,
      );
      expect(maintain.tdee, (1805 * 1.55).round());
      expect(maintain.targetCalories, maintain.tdee);
      expect(maintain.dailyOffset, 0);

      final cut = CalorieCalculator.computePlan(
        weightKg: 80,
        heightCm: 180,
        age: 25,
        sex: 'male',
        settings: const NutritionSettings(
          goalType: NutritionGoalType.cut,
          activityLevel: ActivityLevel.moderate,
          weeklyRateKg: 0.5,
        ),
        usingEstimatedProfile: false,
      );
      expect(cut.dailyOffset, -550);
      expect(cut.targetCalories, maintain.tdee - 550);
      expect(cut.proteinGrams, 160); // 2.0 g/kg

      final bulk = CalorieCalculator.computePlan(
        weightKg: 80,
        heightCm: 180,
        age: 25,
        sex: 'male',
        settings: const NutritionSettings(
          goalType: NutritionGoalType.bulk,
          activityLevel: ActivityLevel.moderate,
          weeklyRateKg: 0.25,
        ),
        usingEstimatedProfile: false,
      );
      expect(bulk.dailyOffset, 275);
      expect(bulk.targetCalories, maintain.tdee + 275);
    });

    test('clamps aggressive deficits to safety floor and honors custom target', () {
      final clamped = CalorieCalculator.computePlan(
        weightKg: 55,
        heightCm: 155,
        age: 40,
        sex: 'male',
        settings: const NutritionSettings(
          goalType: NutritionGoalType.cut,
          activityLevel: ActivityLevel.sedentary,
          weeklyRateKg: 1.0,
        ),
        usingEstimatedProfile: false,
      );
      expect(clamped.targetCalories, 1500);
      expect(clamped.belowSafetyFloor, true);

      final custom = CalorieCalculator.computePlan(
        weightKg: 80,
        heightCm: 180,
        age: 25,
        sex: 'male',
        settings: const NutritionSettings(
          goalType: NutritionGoalType.bulk,
          customTargetCalories: 3100,
        ),
        usingEstimatedProfile: false,
      );
      expect(custom.isCustomTarget, true);
      expect(custom.targetCalories, 3100);

      final customProtein = CalorieCalculator.computePlan(
        weightKg: 80,
        heightCm: 180,
        age: 25,
        sex: 'male',
        settings: const NutritionSettings(
          goalType: NutritionGoalType.bulk,
          customTargetCalories: 3000,
          customProteinGrams: 190,
        ),
        usingEstimatedProfile: false,
      );
      expect(customProtein.isCustomProtein, true);
      expect(customProtein.proteinGrams, 190);
      expect(customProtein.carbsGrams, ((3000 - (190 * 4) - (customProtein.fatGrams * 9)) / 4.0).round());
    });
  });

  group('Nutrition serialization, state & backup', () {
    test('hardens malformed JSON and round-trips food logs, custom protein & settings cleanly', () async {
      final badEntry = FoodLogEntry.fromJson({
        'servings': -5,
        'calories': double.nan,
        'protein': 99999,
        'dateKey': 'invalid-date',
      });
      expect(badEntry.servings, 0.05);
      expect(badEntry.calories, 0);
      expect(badEntry.protein, 1000.0);
      expect(badEntry.dateKey, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));

      final badSettings = NutritionSettings.fromJson({
        'customProteinGrams': 9999,
        'customTargetCalories': 10,
      });
      expect(badSettings.customProteinGrams, 500);
      expect(badSettings.customTargetCalories, 1000);

      final state = WorkoutState();
      await state.loadData();
      state.setBodyProfile(weightKg: 75, heightCm: 178, age: 27, sex: 'male');
      state.updateNutritionSettings(
        const NutritionSettings(
          goalType: NutritionGoalType.cut,
          activityLevel: ActivityLevel.active,
          weeklyRateKg: 0.5,
          customProteinGrams: 175,
        ),
      );
      final today = DateTime.now();
      state.addFoodLog(
        FoodLogEntry(
          id: 'fl_test_1',
          dateKey: CalorieCalculator.dateKey(today),
          meal: MealCategory.lunch,
          name: 'Chicken Breast (cooked)',
          servingLabel: '100g',
          servings: 2.0,
          calories: 330,
          protein: 62,
          carbs: 0,
          fat: 7.2,
          loggedAt: today,
        ),
      );
      state.addFoodLog(
        FoodLogEntry(
          id: 'fl_p_1',
          dateKey: CalorieCalculator.dateKey(today),
          meal: MealCategory.snack,
          name: 'Protein (+25g)',
          servingLabel: '1 boost',
          servings: 1.0,
          calories: 100,
          protein: 25,
          carbs: 0,
          fat: 0,
          loggedAt: today,
        ),
      );
      state.addCustomFood(
        const FoodItem(
          id: 'cf_test_1',
          name: 'Homemade Shake',
          servingLabel: '1 glass',
          calories: 420,
          protein: 35,
          carbs: 48,
          fat: 9,
          isCustom: true,
        ),
      );
      state.toggleNutritionTab();

      final totals = state.nutritionTotalsForDate(today);
      expect(totals.calories, 430);
      expect(totals.protein, 87);
      expect(state.showNutritionTab, false);

      final payload = await state.buildFullBackupPayload();
      final tempDir = Directory.systemTemp.createTempSync('nutrition_backup_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final restored = WorkoutState();
      await restored.loadData();
      await restored.restoreFullBackupPayload(
        payload,
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.showNutritionTab, false);
      expect(restored.nutritionSettings.goalType, NutritionGoalType.cut);
      expect(restored.nutritionSettings.activityLevel, ActivityLevel.active);
      expect(restored.nutritionSettings.customProteinGrams, 175);
      expect(restored.foodLogs.length, 2);
      expect(restored.nutritionTotalsForDate(today).protein, 87);
      expect(restored.nutritionTotalsForDate(today).calories, 430);
      expect(restored.customFoods.length, 1);
      expect(restored.customFoods.first.name, 'Homemade Shake');
      state.dispose();
      restored.dispose();
    });
  });

  group('NutritionPage widget workflow', () {
    testWidgets('logs a food item, quick-adds protein, updates totals, and switches goal', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.setBodyProfile(weightKg: 80, heightCm: 180, age: 25, sex: 'male');
      state.updateNutritionSettings(
        const NutritionSettings(
          goalType: NutritionGoalType.maintain,
          activityLevel: ActivityLevel.moderate,
        ),
      );
      final initialTarget = state.computeCaloriePlan().targetCalories;

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: NutritionPage(appState: state)),
      );
      await tester.pumpAndSettle();

      // Quick-add +25g protein directly from Protein tracker card
      await tester.tap(find.byKey(const Key('quick_protein_25g')));
      await tester.pumpAndSettle();
      expect(state.nutritionTotalsForDate(DateTime.now()).protein, 25);
      expect(state.nutritionTotalsForDate(DateTime.now()).calories, 100);

      // Add food to Breakfast
      await tester.ensureVisible(find.byKey(const Key('add_food_breakfast')));
      await tester.tap(find.byKey(const Key('add_food_breakfast')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chicken Breast (cooked)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_add_food_btn')));
      await tester.pumpAndSettle();

      expect(state.foodLogs.length, 2);
      expect(find.text('Chicken Breast (cooked)'), findsOneWidget);
      final expectedLeft = initialTarget - 265;
      expect(expectedLeft, greaterThan(0));
      expect(state.nutritionTotalsForDate(DateTime.now()).protein, 56);

      // Switch goal to Lean Bulk and set custom protein target (scroll header back into view)
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nutrition_goal_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lean Bulk'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('custom_protein_target_field')),
        '180',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Goal'));
      await tester.pumpAndSettle();

      expect(state.nutritionSettings.goalType, NutritionGoalType.bulk);
      expect(state.nutritionSettings.customProteinGrams, 180);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      state.dispose();
    });
  });
}
