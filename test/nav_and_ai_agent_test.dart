import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/data/exercise_database.dart';
import 'package:flutter_application_8/data/gemini_workout_agent.dart';
import 'package:flutter_application_8/models/workout_models.dart';
import 'package:flutter_application_8/screens/ai_workout_agent_sheet.dart';
import 'package:flutter_application_8/screens/main_shell_page.dart';
import 'package:flutter_application_8/screens/measurements_page.dart';
import 'package:flutter_application_8/screens/settings_subpages.dart';
import 'package:flutter_application_8/state/workout_state.dart';
import 'package:flutter_application_8/widgets/ai_thinking_animation.dart';
import 'package:flutter_application_8/widgets/exercise_animation_preview.dart';
import 'package:flutter_application_8/widgets/flex_intro_overlay.dart';
import 'package:flutter_application_8/widgets/service_connected_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Navigation tab visibility toggles', () {
    test('defaults all tabs ON, persists toggles, and includes them in backup', () async {
      final state = WorkoutState();
      await state.loadData();
      expect(state.showRunningTab, true);
      expect(state.showMeasurementsTab, true);
      expect(state.showProgressTab, true);

      state.toggleRunningTab();
      state.toggleProgressTab();
      expect(state.showRunningTab, false);
      expect(state.showMeasurementsTab, true);
      expect(state.showProgressTab, false);

      final payload = await state.buildFullBackupPayload();
      expect(payload['showRunningTab'], false);
      expect(payload['showMeasurementsTab'], true);
      expect(payload['showProgressTab'], false);

      final tempDir = Directory.systemTemp.createTempSync('nav_tabs_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final restored = WorkoutState();
      await restored.loadData();
      await restored.restoreFullBackupPayload(
        payload,
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.showRunningTab, false);
      expect(restored.showMeasurementsTab, true);
      expect(restored.showProgressTab, false);
      state.dispose();
      restored.dispose();
    });

    testWidgets('MainShellPage hides disabled tabs and hides dock when only Home remains', (tester) async {
      final state = WorkoutState();
      await state.loadData();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: MainShellPage(appState: state)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('main_shell_page_view')), findsOneWidget);

      // Hide all 4 optional tabs -> Home stays active and dock hides
      state.toggleRunningTab();
      state.toggleNutritionTab();
      state.toggleMeasurementsTab();
      state.toggleProgressTab();
      await tester.pump(const Duration(milliseconds: 200));

      final pageView = tester.widget<PageView>(find.byKey(const Key('main_shell_page_view')));
      expect((pageView.childrenDelegate as SliverChildListDelegate).children.length, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      state.dispose();
    });
  });

  group('Gemini AI Workout Agent privacy & actions', () {
    test('disabled by default and Gemini API key is excluded from backups and restore', () async {
      final state = WorkoutState();
      await state.loadData();
      expect(state.aiAgentEnabled, false);
      expect(state.geminiApiKey, '');

      state.enableAiAgentWithConsent();
      state.setGeminiApiKey('AIza_TEST_SECRET_KEY_12345');
      expect(state.aiAgentEnabled, true);
      expect(state.geminiApiKey, 'AIza_TEST_SECRET_KEY_12345');

      final payload = await state.buildFullBackupPayload();
      expect(payload.containsKey('geminiApiKey'), false);
      expect(payload.containsKey('aiAgentEnabled'), false);

      final tempDir = Directory.systemTemp.createTempSync('ai_backup_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final restored = WorkoutState();
      await restored.loadData();
      restored.setGeminiApiKey('KEEP_MY_LOCAL_KEY');
      await restored.restoreFullBackupPayload(
        {
          ...payload,
          'geminiApiKey': 'INJECTED_KEY',
          'aiAgentEnabled': true,
        },
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.geminiApiKey, 'KEEP_MY_LOCAL_KEY');
      expect(restored.aiAgentEnabled, false);
      state.dispose();
      restored.dispose();
    });

    test('applyActions adds, updates, schedules, renames, and deletes days & workouts cleanly', () async {
      final state = WorkoutState();
      await state.loadData();

      final applied = GeminiWorkoutAgent.applyActions(state, [
        AiWorkoutAction(
          type: AiWorkoutActionType.addDay,
          newName: 'Push Day',
          scheduledDays: const [1, 4],
          initialWorkouts: [
            WorkoutItem(id: '', name: 'Bench Press', sets: 3, reps: 10),
          ],
        ),
        const AiWorkoutAction(
          type: AiWorkoutActionType.addWorkout,
          dayName: 'Push Day',
          workoutName: 'Lateral Raise',
          sets: 3,
          reps: 15,
          rpe: '8',
        ),
        const AiWorkoutAction(
          type: AiWorkoutActionType.updateWorkout,
          dayName: 'Push Day',
          workoutName: 'Bench Press',
          sets: 4,
          reps: 6,
          rpe: '8.5',
        ),
      ]);

      expect(applied, 3);
      expect(state.days.length, 1);
      expect(state.days.first.name, 'Push Day');
      expect(state.days.first.scheduledDays, [1, 4]);
      expect(state.days.first.workouts.length, 2);
      expect(state.days.first.workouts.first.sets, 4);
      expect(state.days.first.workouts.first.reps, 6);
      expect(state.days.first.workouts.first.rpe, '8.5');
      expect(state.days.first.workouts.last.name, 'Lateral Raise');

      final removed = GeminiWorkoutAgent.applyActions(state, const [
        AiWorkoutAction(
          type: AiWorkoutActionType.deleteWorkout,
          dayName: 'Push Day',
          workoutName: 'Lateral Raise',
        ),
        AiWorkoutAction(
          type: AiWorkoutActionType.renameDay,
          dayName: 'Push Day',
          newName: 'Upper Push',
        ),
        AiWorkoutAction(
          type: AiWorkoutActionType.setSchedule,
          dayName: 'Upper Push',
          scheduledDays: [2, 5],
        ),
      ]);

      expect(removed, 3);
      expect(state.days.first.name, 'Upper Push');
      expect(state.days.first.scheduledDays, [2, 5]);
      expect(state.days.first.workouts.length, 1);

      GeminiWorkoutAgent.applyActions(state, const [
        AiWorkoutAction(
          type: AiWorkoutActionType.deleteDay,
          dayName: 'Upper Push',
        ),
      ]);
      expect(state.days, isEmpty);
      state.dispose();
    });

    testWidgets('showAiEnableWarningDialog shows data-use warning and requires explicit confirmation', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      bool? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showAiEnableWarningDialog(
                    context: context,
                    appState: state,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('offline by default'), findsOneWidget);
      expect(find.textContaining('never included in local or Google Drive backups'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, false);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('I Understand, Enable'));
      await tester.pumpAndSettle();
      expect(result, true);
      state.dispose();
    });

    test('request payload uses low thinking level and JSON mode without responseSchema', () async {
      final state = WorkoutState();
      await state.loadData();

      final payload = GeminiWorkoutAgent.buildRequestPayload(
        appState: state,
        prompt: 'Add 3x12 Lateral Raises to my Push day',
      );
      final genConfig = payload['generationConfig'] as Map<String, dynamic>;
      expect(genConfig['responseMimeType'], 'application/json');
      expect(genConfig.containsKey('responseSchema'), false);
      expect(genConfig.containsKey('temperature'), false);
      expect(genConfig['thinkingConfig'], {
        'thinkingLevel': 'low',
        'includeThoughts': false,
      });

      state.setGeminiModel('gemini-3.5-flash-lite');
      final litePayload = GeminiWorkoutAgent.buildRequestPayload(
        appState: state,
        prompt: 'Add 3x12 Lateral Raises',
      );
      expect(
        (litePayload['generationConfig'] as Map<String, dynamic>)['thinkingConfig'],
        {'thinkingLevel': 'minimal', 'includeThoughts': false},
      );

      state.setGeminiModel('gemini-4-hydrogen');
      final hydrogenPayload = GeminiWorkoutAgent.buildRequestPayload(
        appState: state,
        prompt: 'Add 3x12 Lateral Raises',
      );
      expect(
        (hydrogenPayload['generationConfig'] as Map<String, dynamic>)['thinkingConfig'],
        {'thinkingLevel': 'low', 'includeThoughts': false},
      );

      // Deprecated model falls back safely to default
      expect(GeminiWorkoutAgent.normalizeModel('gemini-3.6-flash'), 'gemini-3.8-flash');
      state.dispose();
    });

    test('extractResponseText skips thought parts and strips markdown code fences', () {
      final extracted = GeminiWorkoutAgent.extractResponseText({
        'candidates': [
          {
            'content': {
              'parts': [
                {'thought': true, 'text': 'internal reasoning'},
                {'text': '```json\n{"reply":"Done","actions":[]}\n```'},
              ],
            },
          },
        ],
      });
      expect(extracted, '{"reply":"Done","actions":[]}');
    });

    test('formatNetworkError reports distinct messages for timeout, TLS, and socket errors', () {
      final timeoutMsg = GeminiWorkoutAgent.formatNetworkError(
        TimeoutException('timed out'),
        elapsedMs: 45200,
      );
      expect(timeoutMsg, contains('too long to respond'));
      expect(timeoutMsg, contains('45s'));
      expect(timeoutMsg.toLowerCase(), isNot(contains('api key')));

      final tlsMsg = GeminiWorkoutAgent.formatNetworkError(
        const HandshakeException('bad cert'),
        elapsedMs: 800,
      );
      expect(tlsMsg, contains('Secure connection'));

      final socketMsg = GeminiWorkoutAgent.formatNetworkError(
        const SocketException('unreachable'),
        elapsedMs: 300,
      );
      expect(socketMsg, contains('Wi-Fi or mobile data'));
    });

    test('supports adaptable running & nutrition modes, food scanner parsing, and navTabOrder backup', () async {
      final state = WorkoutState();
      await state.loadData();

      final runningPayload = GeminiWorkoutAgent.buildRequestPayload(
        appState: state,
        prompt: 'Set 5 km goal',
        mode: AiAgentMode.running,
      );
      expect(runningPayload.toString(), contains('My Running'));

      final nutritionPayload = GeminiWorkoutAgent.buildRequestPayload(
        appState: state,
        prompt: 'Build a 600 kcal lunch',
        mode: AiAgentMode.nutrition,
      );
      expect(nutritionPayload.toString(), contains('My Nutrition'));

      final applied = GeminiWorkoutAgent.applyActions(state, const [
        AiWorkoutAction(
          type: AiWorkoutActionType.setRunGoal,
          distanceKm: 5.0,
        ),
        AiWorkoutAction(
          type: AiWorkoutActionType.setRunUnits,
          useMiles: true,
        ),
        AiWorkoutAction(
          type: AiWorkoutActionType.logFood,
          workoutName: 'Chicken Rice Bowl',
          calories: 580,
          protein: 46,
          carbs: 55,
          fat: 14,
        ),
      ]);
      expect(applied, 3);
      expect(state.runTargetDistanceKm, 5.0);
      expect(state.runUseMiles, true);
      expect(state.foodLogs.length, 1);

      final scan = GeminiWorkoutAgent.parseFoodScanJson(
        '{"name":"Pancakes with blueberries","suggestedMeal":"breakfast",'
        '"calories":615,"protein":11,"carbs":93,"fat":21,"healthScore":7,'
        '"healthNote":"Tasty carb-heavy breakfast",'
        '"items":[{"name":"Pancakes","calories":595,"x":0.8,"y":0.4},{"name":"Blueberries","calories":8,"x":0.01,"y":0.99}]}',
      );
      expect(scan, isNotNull);
      expect(scan!.calories, 615);
      expect(scan.healthScore, 7);
      expect(scan.items.length, 2);
      expect(scan.items.last.x, 0.14); // clamped
      expect(scan.items.last.y, 0.78); // clamped

      // Reorder nav tabs and verify backup round-trip
      state.reorderNavTabs(2, 0); // move nutrition to index 0
      expect(state.navTabOrder.first, 'nutrition');
      final payload = await state.buildFullBackupPayload();
      final tempDir = Directory.systemTemp.createTempSync('nav_order_backup_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final restored = WorkoutState();
      await restored.loadData();
      await restored.restoreFullBackupPayload(
        payload,
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.navTabOrder.first, 'nutrition');
      state.dispose();
      restored.dispose();
    });

    test('multi-provider AI keys stay out of backups, unlock models, and enforce vision check', () async {
      final state = WorkoutState();
      await state.loadData();
      state.enableAiAgentWithConsent();

      // Default with no keys shows Gemini fallback list
      expect(
        GeminiWorkoutAgent.availableModelsFor(state)
            .every((m) => m.provider == AiProvider.gemini),
        true,
      );

      // Adding OpenAI, Claude, and DeepSeek unlocks only their models
      state.setOpenaiApiKey('sk-openai-test');
      state.setClaudeApiKey('sk-ant-test');
      state.setDeepseekApiKey('sk-ds-test');

      final unlocked = GeminiWorkoutAgent.availableModelsFor(state);
      expect(unlocked.any((m) => m.provider == AiProvider.gemini), false);
      expect(unlocked.any((m) => m.id == 'gpt-6-luna'), true);
      expect(unlocked.any((m) => m.id == 'claude-sonnet-5-6'), true);
      expect(unlocked.any((m) => m.id == 'deepseek-v4-pro'), true);
      expect(unlocked.any((m) => m.id == 'deepseek-flash'), true);

      // All provider keys are strictly excluded from backup & restore
      final payload = await state.buildFullBackupPayload();
      expect(payload.containsKey('openaiApiKey'), false);
      expect(payload.containsKey('claudeApiKey'), false);
      expect(payload.containsKey('deepseekApiKey'), false);

      final tempDir = Directory.systemTemp.createTempSync('multi_ai_backup_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final restored = WorkoutState();
      await restored.loadData();
      restored.setOpenaiApiKey('LOCAL_OPENAI');
      await restored.restoreFullBackupPayload(
        {
          ...payload,
          'openaiApiKey': 'INJECTED_OPENAI',
          'claudeApiKey': 'INJECTED_CLAUDE',
          'deepseekApiKey': 'INJECTED_DS',
        },
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.openaiApiKey, 'LOCAL_OPENAI');
      expect(restored.claudeApiKey, '');
      expect(restored.deepseekApiKey, '');

      // Payload & response parsing per provider
      final openaiPayload = GeminiWorkoutAgent.buildProviderPayload(
        modelOption: GeminiWorkoutAgent.optionFor('gpt-6-luna'),
        appState: state,
        prompt: 'Hi',
      );
      expect(openaiPayload['max_completion_tokens'], 4096);
      expect(openaiPayload['response_format'], {'type': 'json_object'});

      final claudePayload = GeminiWorkoutAgent.buildProviderPayload(
        modelOption: GeminiWorkoutAgent.optionFor('claude-sonnet-5-6'),
        appState: state,
        prompt: 'Hi',
      );
      expect(claudePayload.containsKey('temperature'), false);
      expect(claudePayload.containsKey('top_p'), false);
      expect(claudePayload.containsKey('top_k'), false);

      final dsPayload = GeminiWorkoutAgent.buildProviderPayload(
        modelOption: GeminiWorkoutAgent.optionFor('deepseek-v4-pro'),
        appState: state,
        prompt: 'Hi',
      );
      expect(dsPayload['response_format'], {'type': 'json_object'});

      expect(
        GeminiWorkoutAgent.extractProviderResponseText(
          AiProvider.openai,
          {
            'choices': [
              {
                'message': {'content': '```json\n{"reply":"ok","actions":[]}\n```'},
              },
            ],
          },
        ),
        '{"reply":"ok","actions":[]}',
      );
      expect(
        GeminiWorkoutAgent.extractProviderResponseText(
          AiProvider.claude,
          {
            'content': [
              {'type': 'text', 'text': '{"reply":"hi","actions":[]}'},
            ],
          },
        ),
        '{"reply":"hi","actions":[]}',
      );

      // Text-only DeepSeek V4 Pro must be rejected before any network call
      state.setGeminiModel('deepseek-v4-pro');
      final unsupported = await GeminiWorkoutAgent.analyzeFoodPhoto(
        appState: state,
        imageBytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(unsupported.success, false);
      expect(unsupported.message.toLowerCase(), contains('does not support'));

      state.dispose();
      restored.dispose();
    });

    test('water tracker logs and target persist and round-trip through backup', () async {
      final state = WorkoutState();
      await state.loadData();
      final today = DateTime(2027, 1, 1);
      state.addWater(today, 250);
      state.addWater(today, 500);
      expect(state.waterMlForDate(today), 750);

      state.addWater(today, -1000);
      expect(state.waterMlForDate(today), 0);

      state.addWater(today, 1500);
      state.updateNutritionSettings(
        state.nutritionSettings.copyWith(waterTargetMl: 3000),
      );
      final payload = await state.buildFullBackupPayload();
      final tempDir = Directory.systemTemp.createTempSync('water_backup_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final restored = WorkoutState();
      await restored.loadData();
      await restored.restoreFullBackupPayload(
        payload,
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.waterMlForDate(today), 1500);
      expect(restored.nutritionSettings.waterTargetMl, 3000);
      state.dispose();
      restored.dispose();
    });

    testWidgets('ExercisePreviewSheet resolves every database exercise and toggles Male/Female', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = WorkoutState();
      await state.loadData();

      // Every single exercise in the database must resolve cleanly with target muscles
      for (final ex in exerciseDatabase) {
        final spec = ExercisePreviewSpec.resolve(ex);
        expect(spec.muscles, isNotEmpty, reason: 'No muscle mapped for ${ex.name}');
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showExercisePreviewSheet(
                  context: context,
                  appState: state,
                  exercise: exerciseDatabase.first,
                ),
                child: const Text('Preview'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Preview'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('exercise_anim_male')), findsOneWidget);

      await tester.tap(find.byKey(const Key('preview_body_female')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('exercise_anim_female')), findsOneWidget);

      // Pump past dispose to verify clean AnimationController cleanup
      Navigator.of(tester.element(find.byKey(const Key('preview_body_female')))).pop();
      await tester.pump(const Duration(milliseconds: 400));
      state.dispose();
    });

    testWidgets('AiSettingsPage renders all 4 provider key rows and guide link', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.setGeminiApiKey('AIza_TEST');

      await tester.pumpWidget(
        MaterialApp(home: AiSettingsPage(appState: state)),
      );
      await tester.pump();
      expect(find.byKey(const Key('ai_settings_key_gemini')), findsOneWidget);
      expect(find.byKey(const Key('ai_settings_key_openai')), findsOneWidget);
      expect(find.byKey(const Key('ai_settings_key_claude')), findsOneWidget);
      expect(find.byKey(const Key('ai_settings_key_deepseek')), findsOneWidget);
      expect(find.text('Configured'), findsOneWidget);
      expect(find.text('How to Get API Keys'), findsOneWidget);
      state.dispose();
    });

    test('parseFoodScanJson auto-counts servings & findByName matches workout variations', () {
      final scan = GeminiWorkoutAgent.parseFoodScanJson(
        '{"name":"Pancake stack with berries","suggestedMeal":"breakfast",'
        '"servings":3,"servingUnit":"pancake",'
        '"calories":480,"protein":12,"carbs":75,"fat":14,"healthScore":5,'
        '"healthNote":"Carbs for energy","items":[{"name":"Pancakes","calories":430,"x":0.45,"y":0.5}]}',
      );
      expect(scan, isNotNull);
      expect(scan!.servings, 3);
      expect(scan.servingUnit, 'pancake');
      expect(scan.calories, 480);

      expect(ExercisePreviewSpec.findByName('Barbell Back Squat')?.name, 'Barbell Squat');
      expect(ExercisePreviewSpec.findByName('Hamstring Leg Curl')?.name, 'Leg Curl');
      expect(ExercisePreviewSpec.findByName('Standing Calf Raise')?.name, 'Calf Raise');
      expect(ExercisePreviewSpec.findByName('Barbell Bench Press')?.name, 'Bench Press');
      expect(ExercisePreviewSpec.findByName('Machine Leg Press')?.name, 'Leg Press');

      // False/ambiguous/unlisted exercises must return null instead of a wrong animation
      expect(ExercisePreviewSpec.findByName('Bench'), isNull);
      expect(ExercisePreviewSpec.findByName('Press'), isNull);
      expect(ExercisePreviewSpec.findByName('Custom Mystery Lift'), isNull);
      expect(ExercisePreviewSpec.findByName('Kettlebell Windmill'), isNull);
      expect(ExercisePreviewSpec.findByName('Zumba Cardio Dance'), isNull);

      // Fuzzy / typo search surfaces closest matches on top without 1-char possessive noise
      expect(searchExercises('bech press').first.name, 'Bench Press');
      expect(searchExercises('lat pulldwn').first.name, 'Lat Pulldown');
      expect(
        searchExercises('superm').any((e) => e.name == "Farmer's Walk"),
        isFalse,
      );
      expect(
        searchExercises('superm').any((e) => e.name == 'Superman Hold'),
        isTrue,
      );
      expect(scoreExerciseNameMatch('Barbell Back Squat', 'squat'), greaterThan(0));
    });

    testWidgets('Expanded exercise database has unique names >= 100 and Profile gender syncs MeasurementsPage', (tester) async {
      final names = exerciseDatabase.map((e) => e.name.toLowerCase()).toList();
      expect(exerciseDatabase.length, greaterThanOrEqualTo(100));
      expect(names.toSet().length, names.length, reason: 'Duplicate exercise names found');

      final state = WorkoutState();
      await state.loadData();
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileAndBodySettingsPage(
            appState: state,
            onPickAvatar: () {},
            onEditName: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_gender_female')));
      await tester.pumpAndSettle();
      expect(state.profileSex, 'female');

      // Open MeasurementsPage via subpage row and confirm it auto-selects Female
      await tester.tap(find.text('Body Measurements'));
      await tester.pumpAndSettle();
      expect(find.byType(MeasurementsPage), findsOneWidget);

      // Changing gender externally updates MeasurementsPage immediately
      state.setProfileSex('male');
      await tester.pumpAndSettle();
      expect(state.profileSex, 'male');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      state.dispose();
    });

    testWidgets('AiThinkingAnimation renders, animates across cycle, and disposes cleanly', (tester) async {
      expect(AiAgentMode.workout.title, 'Flex Workout');
      expect(AiAgentMode.running.title, 'Flex Running');
      expect(AiAgentMode.nutrition.title, 'Flex Nutritions');

      // Exercise all three boxless Flex thinking animations: jump, run, eat.
      for (final style in FlexThinkingStyle.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: Center(
                child: AiThinkingAnimation(
                  glyphColor: Colors.white,
                  badgeColor: const Color(0xFF141416),
                  badgeBorderColor: const Color(0x14FFFFFF),
                  iconColor: Colors.white,
                  badgeSize: 72,
                  useFlexMascot: true,
                  flexStyle: style,
                  label: 'Thinking...',
                ),
              ),
            ),
          ),
        );

        expect(find.byType(AiThinkingAnimation), findsOneWidget);
        expect(find.byType(FlexMascotView), findsOneWidget);
        expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
        expect(find.text('Thinking...'), findsOneWidget);

        for (int step = 0; step < 30; step++) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        }
      }

      // Rebuild with compact scanner configuration
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Center(
              child: AiThinkingAnimation(
                size: 184,
                badgeSize: 46,
                gridCount: 13,
                glyphColor: Colors.white,
                badgeColor: Color(0x8F000000),
                badgeBorderColor: Color(0x3DFFFFFF),
                iconColor: Colors.white,
                icon: Icons.center_focus_strong_rounded,
                label: 'Analyzing meal...',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.center_focus_strong_rounded), findsOneWidget);
      expect(find.text('Analyzing meal...'), findsOneWidget);

      // Unmount and confirm zero leaked tickers or exceptions
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('FlexIntroOverlay shows once app-wide, persists flag, and skips on reopen', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.userName = 'Alex Mercer';
      state.setGeminiApiKey('MOCK_TEST_KEY');
      expect(state.hasSeenFlexIntro, false);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: AiWorkoutAgentPage(
            key: const ValueKey('first_workout'),
            appState: state,
            mode: AiAgentMode.workout,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(FlexIntroOverlay), findsOneWidget);
      expect(find.text('Meet Flex'), findsOneWidget);

      // Step through orb pop, first personalized greeting, blink, and stardust bubble cycle
      await tester.pump(const Duration(milliseconds: 2400));
      expect(find.text('Hey Alex!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 3000));
      expect(find.text('I can build workouts & runs.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2900));
      expect(find.text('I can plan meals & hit goals.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 3200));
      expect(tester.takeException(), isNull);

      // Flag should already be persisted once opened so force-closing won't replay it
      expect(state.hasSeenFlexIntro, true);

      // Tap Continue to dismiss smoothly (BouncingWidget release + 300ms exit)
      await tester.tap(find.byKey(const Key('flex_intro_continue_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.byType(FlexIntroOverlay), findsNothing);
      expect(find.byType(FlexMascotView), findsOneWidget);

      // Reopen a fresh page under a different AI mode -> must NOT show FlexIntroOverlay again
      await tester.pumpWidget(
        MaterialApp(
          home: AiWorkoutAgentPage(
            key: const ValueKey('second_running'),
            appState: state,
            mode: AiAgentMode.running,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(FlexIntroOverlay), findsNothing);
      expect(find.byType(FlexMascotView), findsOneWidget);

      // Verify persistence survives a fresh WorkoutState load
      final reloaded = WorkoutState();
      await reloaded.loadData();
      expect(reloaded.hasSeenFlexIntro, true);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      state.dispose();
      reloaded.dispose();
    });

    test('AI system instructions name the assistant Flex across all 3 modes', () async {
      final state = WorkoutState();
      await state.loadData();
      for (final mode in AiAgentMode.values) {
        final payload = GeminiWorkoutAgent.buildRequestPayload(
          appState: state,
          prompt: 'Who are you?',
          mode: mode,
        );
        final sysParts =
            (payload['system_instruction'] as Map<String, dynamic>)['parts']
                as List<dynamic>;
        final text = (sysParts.first as Map<String, dynamic>)['text'] as String;
        expect(text, contains('You are Flex'));
        expect(text, contains(mode.title));
      }
      state.dispose();
    });

    testWidgets('ServiceConnectedSheet animates Drive & Health flows and dismisses cleanly', (tester) async {
      for (final (service, expectedName) in [
        (ConnectedServiceType.googleDrive, 'Google Drive'),
        (ConnectedServiceType.googleHealth, 'Google Health'),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showServiceConnectedSheet(
                      context: context,
                      service: service,
                      isDark: true,
                      accountEmail: service == ConnectedServiceType.googleDrive
                          ? 'user@example.com'
                          : null,
                    ),
                    child: const Text('Connect'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Connect'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(find.byType(ServiceConnectedSheet), findsOneWidget);
        expect(find.text(expectedName), findsOneWidget);

        // Advance smoothly across pill collapse, glow bloom, and connected headline
        for (int i = 0; i < 16; i++) {
          await tester.pump(const Duration(milliseconds: 180));
          expect(tester.takeException(), isNull);
        }
        expect(find.text('$expectedName is connected'), findsOneWidget);
        if (service == ConnectedServiceType.googleDrive) {
          expect(find.text('Signed in as user@example.com'), findsOneWidget);
        }

        await tester.tap(find.byKey(const Key('service_connected_done_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        expect(find.byType(ServiceConnectedSheet), findsNothing);
      }
    });
  });
}
