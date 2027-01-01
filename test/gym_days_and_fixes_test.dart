import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/models/workout_models.dart';
import 'package:flutter_application_8/screens/home_page.dart';
import 'package:flutter_application_8/screens/progress_page.dart';
import 'package:flutter_application_8/screens/settings_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';
import 'package:flutter_application_8/widgets/anchored_popup.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Gym Days attendance state & export/import', () {
    test('marks, removes, counts, and round-trips gym days through JSON backup payload', () async {
      final state = WorkoutState();
      await state.loadData();

      expect(state.gymDayColorValue, 0);
      expect(state.calendarSortEnabled, isTrue);

      expect(state.isTodayGymMarked, isFalse);
      expect(state.toggleTodayGymDay(), isTrue);
      expect(state.isTodayGymMarked, isTrue);

      final DateTime pastDay1 = DateTime(2026, 2, 10);
      final DateTime pastDay2 = DateTime(2026, 2, 14);
      state.toggleGymDay(pastDay1);
      state.toggleGymDay(pastDay2);
      state.setGymDayColor(0xFF22C55E);
      state.toggleCalendarSort();
      expect(state.calendarSortEnabled, isFalse);

      expect(state.gymDayCountForMonth(2026, 2), 2);
      expect(state.isGymDay(pastDay1), isTrue);

      // Remove a mistakenly added day
      expect(state.toggleGymDay(pastDay1), isFalse);
      expect(state.isGymDay(pastDay1), isFalse);
      expect(state.gymDayCountForMonth(2026, 2), 1);

      final Directory tempDir = await Directory.systemTemp.createTemp('gym_days_backup_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final Map<String, dynamic> payload = await state.buildFullBackupPayload();
      final String encoded = jsonEncode(payload);
      final Map<String, dynamic> decoded =
          Map<String, dynamic>.from(jsonDecode(encoded) as Map);

      SharedPreferences.setMockInitialValues({});
      final restored = WorkoutState();
      await restored.loadData();
      await restored.restoreFullBackupPayload(
        decoded,
        overrideDocumentsDir: tempDir.path,
      );

      expect(restored.isTodayGymMarked, isTrue);
      expect(restored.isGymDay(pastDay2), isTrue);
      expect(restored.isGymDay(pastDay1), isFalse);
      expect(restored.gymDayColorValue, 0xFF22C55E);
      expect(restored.calendarSortEnabled, isFalse);
    });
  });

  group('Gym Days UI, Rename cursor stability & Settings website', () {
    testWidgets('HomePage toggles Gym Today pill and ProgressPage Days tab supports year heatmap & removal', (tester) async {
      final state = WorkoutState();
      await state.loadData();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: HomePage(appState: state)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_mark_gym_today_btn')), findsOneWidget);
      expect(find.text('Gym Today'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home_mark_gym_today_btn')));
      await tester.pumpAndSettle();
      expect(state.isTodayGymMarked, isTrue);
      expect(find.text('Gym ✓'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home_mark_gym_today_btn')));
      await tester.pumpAndSettle();
      expect(state.gymDayColorValue, 0);
      expect(state.calendarSortEnabled, isTrue);

      expect(state.isTodayGymMarked, isFalse);
      expect(find.text('Gym Today'), findsOneWidget);

      await tester.pumpWidget(MaterialApp(home: ProgressPage(appState: state)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('progress_days_tab')));
      await tester.pumpAndSettle();

      expect(find.text('Gym Attendance'), findsOneWidget);
      expect(find.text('One square per day. Lit on the days you trained.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('gym_mark_today_btn')));
      await tester.pumpAndSettle();
      expect(state.isTodayGymMarked, isTrue);
      expect(state.gymDayCountForYear(DateTime.now().year), 1);

      // Tap again to remove today cleanly
      await tester.tap(find.byKey(const Key('gym_mark_today_btn')));
      await tester.pumpAndSettle();
      expect(state.gymDayColorValue, 0);
      expect(state.calendarSortEnabled, isTrue);

      expect(state.isTodayGymMarked, isFalse);
      expect(state.gymDayCountForYear(DateTime.now().year), 0);

      // Open current month editor dialog, add day 1, then remove day 1
      final int nowYear = DateTime.now().year;
      await tester.tap(find.byKey(Key('gym_month_tile_${nowYear}_1')));
      await tester.pumpAndSettle();
      final Finder dayOneInDialog = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('1'),
      );
      await tester.tap(dayOneInDialog);
      await tester.pumpAndSettle();
      expect(state.isGymDay(DateTime(nowYear, 1, 1)), isTrue);
      await tester.tap(dayOneInDialog);
      await tester.pumpAndSettle();
      expect(state.isGymDay(DateTime(nowYear, 1, 1)), isFalse);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('Rename text prompt preserves cursor placement without selectAll', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showAnchoredTextPrompt(
                  context: ctx,
                  title: 'Rename Day',
                  hint: 'Day Name',
                  initialValue: 'Bench Press',
                  dialogBg: const Color(0xFF141414),
                  textColor: Colors.white,
                  hintColor: Colors.grey,
                  underlineColor: Colors.white24,
                  onConfirm: (_) {},
                ),
                child: const Text('Rename'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();

      final TextField field = tester.widget<TextField>(find.byType(TextField));
      expect(field.selectAllOnFocus, isFalse);
      expect(field.controller!.selection.isCollapsed, isTrue);
      expect(field.controller!.selection.baseOffset, 'Bench Press'.length);

      // Place caret in the middle and verify it remains collapsed there cleanly
      field.controller!.selection = const TextSelection.collapsed(offset: 5);
      await tester.pump(const Duration(milliseconds: 100));
      expect(field.controller!.selection.isCollapsed, isTrue);
      expect(field.controller!.selection.baseOffset, 5);
    });

    testWidgets('SettingsPage shows website shortcut and renders cleanly with frosted blur enabled', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.frostedBlurEnabled = true;

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: SettingsPage(appState: state)));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_website_shortcut')),
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Official Website'), findsOneWidget);
      expect(find.text('chathushkaimasara.github.io/My-Workouts-Site'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets("Gym Today defaults to theme color and Calendar schedule sort honors Settings toggle", (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.setThemePreset('blue_ocean');
      state.days = [
        WorkoutDay(
          id: 'other_day_1',
          name: 'Leg Day',
          workouts: [WorkoutItem(id: 'ex_0', name: 'Squat')],
          scheduledDays: [(DateTime.now().weekday % 7) + 1],
        ),
        WorkoutDay(
          id: 'today_day_1',
          name: 'Full Body #4',
          workouts: [WorkoutItem(id: 'ex_1', name: 'Bench Press')],
          scheduledDays: [DateTime.now().weekday],
        ),
      ];

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const Color oceanPrimary = Color(0xFF007AFF);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(primary: oceanPrimary),
          ),
          home: HomePage(appState: state),
        ),
      );
      await tester.pumpAndSettle();

      final BuildContext homeCtx = tester.element(find.byType(HomePage));
      expect(state.gymDayColorValue, 0);
      expect(state.resolveGymDayColor(homeCtx), oceanPrimary);

      final Text gymLabel = tester.widget<Text>(find.text('Gym Today'));
      expect(gymLabel.style?.color, oceanPrimary);

      // Today's Workout section is removed; today's scheduled day is promoted above Leg Day
      expect(find.text("Today's Workout"), findsNothing);
      final double fullBodyY = tester.getTopLeft(find.text('Full Body #4')).dy;
      final double legDayY = tester.getTopLeft(find.text('Leg Day')).dy;
      expect(fullBodyY, lessThan(legDayY));

      // Open Settings -> Homescreen and toggle Calendar Schedule Sorting OFF
      await tester.pumpWidget(MaterialApp(home: SettingsPage(appState: state)));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_homescreen_row')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 220));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_homescreen_row')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_toggle_calendar_sort')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(state.calendarSortEnabled, isFalse);

      // Pop subpage so the next MaterialApp replacement shows HomePage cleanly
      Navigator.of(
        tester.element(find.byKey(const Key('settings_toggle_calendar_sort'))),
      ).pop();
      await tester.pumpAndSettle();

      // Return to HomePage: original order (Leg Day before Full Body #4) is restored
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(primary: oceanPrimary),
          ),
          home: HomePage(appState: state),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Leg Day')).dy,
        lessThan(tester.getTopLeft(find.text('Full Body #4')).dy),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });
  });
}
