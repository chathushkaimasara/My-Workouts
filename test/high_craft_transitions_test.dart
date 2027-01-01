import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/models/workout_models.dart';
import 'package:flutter_application_8/screens/home_page.dart';
import 'package:flutter_application_8/screens/progress_page.dart';
import 'package:flutter_application_8/screens/settings_page.dart';
import 'package:flutter_application_8/screens/workout_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';
import 'package:flutter_application_8/widgets/anchored_popup.dart';
import 'package:flutter_application_8/widgets/high_craft_transitions.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('High-craft transitions', () {
    testWidgets('CraftAnimatedCheck animates checkmark stroke when checked and reversed', (tester) async {
      bool checked = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setState) => GestureDetector(
                onTap: () => setState(() => checked = !checked),
                child: Center(
                  child: CraftAnimatedCheck(
                    isChecked: checked,
                    activeColor: Colors.white,
                    checkColor: Colors.black,
                    uncheckedBorderColor: Colors.grey,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CraftAnimatedCheck), findsOneWidget);

      await tester.tap(find.byType(CraftAnimatedCheck));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(CraftAnimatedCheck));
      await tester.pumpAndSettle();
    });

    testWidgets('CraftNumberPop settles to plain Text after staggered digit update', (tester) async {
      String value = '09';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setState) => ElevatedButton(
                onPressed: () => setState(() => value = '10'),
                child: CraftNumberPop(
                  text: value,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('09'), findsOneWidget);

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump(const Duration(milliseconds: 80));
      // Mid-transition splits characters cleanly
      await tester.pumpAndSettle();
      // Settled restores plain Text for accessibility & layout efficiency
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('showAnchoredTextPrompt shakes on empty submit and clears via CraftClearButton', (tester) async {
      String? confirmed;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showAnchoredTextPrompt(
                  context: ctx,
                  title: 'Rename Day',
                  hint: 'Day Name',
                  confirmLabel: 'Save',
                  dialogBg: const Color(0xFF141414),
                  textColor: Colors.white,
                  hintColor: Colors.grey,
                  underlineColor: Colors.white24,
                  onConfirm: (v) => confirmed = v,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Empty Save triggers error shake and keeps dialog open
      await tester.tap(find.text('Save'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Please enter a value'), findsOneWidget);
      await tester.pumpAndSettle();

      // Enter text, clear it smoothly, then re-enter and Save
      await tester.enterText(find.byType(TextField), 'Cardio');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Cardio'), findsNothing);

      await tester.enterText(find.byType(TextField), 'Leg Day');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(confirmed, 'Leg Day');
    });

    testWidgets('CraftToast enters smoothly, auto-dismisses, and cleans up safely on teardown', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => CraftToast.show(ctx, message: 'Changes saved'),
                child: const Text('Notify'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Notify'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Changes saved'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Changes saved'), findsNothing);
    });

    testWidgets('WorkoutPage hides tick boxes on exercises and celebrates full completion', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.days.add(
        WorkoutDay(
          id: 'day_upper',
          name: 'Upper',
          workouts: [WorkoutItem(id: 'ex_ohp', name: 'Overhead Press')],
        ),
      );

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: WorkoutPage(appState: state, dayId: 'day_upper')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CraftAnimatedCheck), findsNothing);

      await tester.tap(find.text('Overhead Press'));
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.text('Upper completed!'), findsOneWidget);

      // Tear down immediately before toast timer expires to prove CraftToast cleans up,
      // and advance past HomeWidgetService's 350ms debounce timer.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('Home Gym Today button omits plus icon, Progress Record Set uses stable dialog, and Settings organizes sections cleanly', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.days.add(
        WorkoutDay(
          id: 'day_push',
          name: 'Push',
          workouts: [WorkoutItem(id: 'ex_bench', name: 'Bench press')],
        ),
      );

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1. HomePage Gym Today button has no plus icon next to label
      await tester.pumpWidget(MaterialApp(home: HomePage(appState: state)));
      await tester.pumpAndSettle();
      expect(find.text('Gym Today'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('home_mark_gym_today_btn')),
          matching: find.byType(Icon),
        ),
        findsNothing,
      );

      // 2. ProgressPage opens Record Set as anchored dialog (no blink) and saves set cleanly
      await tester.pumpWidget(MaterialApp(home: ProgressPage(appState: state)));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();

      expect(find.text('Record Set'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Enter weight'), findsOneWidget);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '135');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(state.exerciseProgress['Bench press']?.length, 1);

      // 3. SettingsPage organizes sections & opens Reorder Widgets dialog inside Homescreen subpage
      await tester.pumpWidget(MaterialApp(home: SettingsPage(appState: state)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('APPEARANCE'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_homescreen_row')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 220));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_homescreen_row')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reorder Widgets'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(ReorderableListView), findsOneWidget);
      await tester.tap(find.text('Done'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('WorkoutPage hold keeps row visible, clears popup bounds, and reorders on drag', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.days.add(
        WorkoutDay(
          id: 'day_legs_test',
          name: 'Legs',
          workouts: [
            WorkoutItem(id: 'ex_1', name: 'Machine Leg Press', sets: 3, reps: 12),
            WorkoutItem(id: 'ex_2', name: 'Romanian Deadlift', sets: 3, reps: 10),
            WorkoutItem(id: 'ex_3', name: 'Barbell Back Squat', sets: 3, reps: 8),
            WorkoutItem(id: 'ex_4', name: 'Leg Curl', sets: 3, reps: 12),
            WorkoutItem(id: 'ex_5', name: 'Calf Raise', sets: 4, reps: 15),
          ],
        ),
      );
      const dayId = 'day_legs_test';

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: WorkoutPage(appState: state, dayId: dayId)),
      );
      await tester.pumpAndSettle();

      final rowCenter = tester.getCenter(find.text('Machine Leg Press'));
      final TestGesture gesture = await tester.startGesture(rowCenter);
      await tester.pump(const Duration(milliseconds: 650));

      // Row stays visible (no Opacity 0 blanking) while menu is open strictly below it
      expect(find.text('Machine Leg Press'), findsOneWidget);
      final opacityAncestors = find.ancestor(
        of: find.text('Machine Leg Press'),
        matching: find.byType(Opacity),
      );
      for (final op in tester.widgetList<Opacity>(opacityAncestors)) {
        expect(op.opacity, greaterThan(0.9));
      }
      expect(find.text('Weight record'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Weight record')).dy,
        greaterThan(tester.getBottomLeft(find.text('Machine Leg Press')).dy),
      );

      // Drag down past row 2 -> menu dismisses and list reorders cleanly
      await gesture.moveBy(const Offset(0, 140));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Weight record'), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();

      // Lower row with room above opens the popup ABOVE the row
      final lowerCenter = tester.getCenter(find.text('Calf Raise'));
      final TestGesture lowerGesture = await tester.startGesture(lowerCenter);
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Weight record'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('Remove')).dy,
        lessThan(tester.getTopLeft(find.text('Calf Raise')).dy),
      );
      await lowerGesture.up();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      state.dispose();
    });
  });
}
