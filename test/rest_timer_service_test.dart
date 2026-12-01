import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/data/rest_timer_service.dart';
import 'package:flutter_application_8/models/workout_models.dart';
import 'package:flutter_application_8/screens/workout_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'workout_timer_duration': 40,
    });
  });

  group('RestTimerService snapshot parsing', () {
    test('parses complete and partial maps with safe defaults', () {
      final full = RestTimerSnapshot.fromMap({
        'isResting': true,
        'remainingSeconds': 35,
        'totalSeconds': 40,
        'exerciseName': 'Bench Press',
        'dayId': 'push_1',
        'dayName': 'Push Day',
        'completed': false,
      });

      expect(full.isResting, isTrue);
      expect(full.remainingSeconds, 35);
      expect(full.totalSeconds, 40);
      expect(full.exerciseName, 'Bench Press');
      expect(full.dayId, 'push_1');
      expect(full.dayName, 'Push Day');
      expect(full.completed, isFalse);

      final partial = RestTimerSnapshot.fromMap({
        'completed': true,
      });
      expect(partial.isResting, isFalse);
      expect(partial.remainingSeconds, 0);
      expect(partial.totalSeconds, 60);
      expect(partial.exerciseName, '');
      expect(partial.completed, isTrue);
    });
  });

  group('WorkoutPage rest timer pill interactions', () {
    testWidgets('completing an exercise starts Active Rest countdown, +15s extends, and Skip stops cleanly', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.days.add(
        WorkoutDay(
          id: 'day_push',
          name: 'Push Day',
          workouts: [
            WorkoutItem(
              id: 'w_bench',
              name: 'Bench Press',
              sets: 4,
              reps: 8,
            ),
          ],
        ),
      );

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: WorkoutPage(appState: state, dayId: 'day_push'),
        ),
      );
      await tester.pumpAndSettle();

      // Tap the exercise row to complete it
      await tester.tap(find.text('Bench Press'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(state.days.first.workouts.first.isCompleted, isTrue);
      expect(find.text('ACTIVE REST'), findsOneWidget);
      expect(find.text('00:40'), findsOneWidget);

      // Tick 2 seconds locally
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('00:38'), findsOneWidget);

      // Tap +15s button (BouncingWidget invokes onTap after 80ms bounce delay)
      await tester.tap(find.text('+15s'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('00:53'), findsOneWidget);

      // Tap Skip icon to dismiss Active Rest pill
      await tester.tap(find.byIcon(Icons.skip_next_rounded));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 550));

      final pillPositioned = tester.widgetList<AnimatedPositioned>(find.byType(AnimatedPositioned))
          .where((w) => w.bottom == -150)
          .toList();
      expect(pillPositioned, isNotEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
