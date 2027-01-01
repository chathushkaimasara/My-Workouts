import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/data/gemini_workout_agent.dart';
import 'package:flutter_application_8/models/workout_models.dart';
import 'package:flutter_application_8/screens/ai_workout_agent_sheet.dart';
import 'package:flutter_application_8/screens/main_shell_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';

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
  });
}
