import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/data/app_icon_service.dart';
import 'package:flutter_application_8/screens/app_icon_picker_page.dart';
import 'package:flutter_application_8/screens/settings_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppIconService & WorkoutState persistence', () {
    test('defaults to dark and maps all 8 icon options cleanly', () {
      expect(appIconOptions.length, 8);
      expect(AppIconService.normalizeIconId(null), 'dark');
      expect(AppIconService.normalizeIconId('invalid'), 'dark');
      for (final opt in appIconOptions) {
        expect(AppIconService.normalizeIconId(opt.id), opt.id);
        expect(AppIconService.optionForId(opt.id).assetPath, opt.assetPath);
        expect(File(opt.assetPath).existsSync(), true,
            reason: 'Missing asset ${opt.assetPath}');
      }
      expect(AppIconService.optionForId('dark').name, 'Onyx');
      expect(AppIconService.optionForId('light').name, 'Whiteout');
      expect(AppIconService.optionForId('wireframe').name, 'Wireframe');
      expect(AppIconService.optionForId('neon').name, 'Neon');
      expect(AppIconService.optionForId('volt').name, 'Volt');
      expect(AppIconService.optionForId('midnight').name, 'Midnight');
      expect(AppIconService.optionForId('ember').name, 'Ember');
      expect(AppIconService.optionForId('legacy').name, 'Legacy');
    });

    test('persists and restores appIconId across SharedPreferences and full backup', () async {
      final state = WorkoutState();
      await state.loadData();
      expect(state.appIconId, 'dark');

      await state.setAppIcon('midnight');
      expect(state.appIconId, 'midnight');

      final reloaded = WorkoutState();
      await reloaded.loadData();
      expect(reloaded.appIconId, 'midnight');

      final backup = await reloaded.buildFullBackupPayload();
      expect(backup['appIconId'], 'midnight');

      final tempDir = Directory.systemTemp.createTempSync('icon_backup_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final restored = WorkoutState();
      await restored.loadData();
      await restored.restoreFullBackupPayload(
        backup,
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.appIconId, 'midnight');
    });
  });

  group('SettingsPage App Icon picker UI', () {
    testWidgets('opens AppIconPickerPage, swipes carousel, and applies icons cleanly', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      expect(state.appIconId, 'dark');

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(appState: state),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      await tester.drag(find.byType(Scrollable).first, const Offset(0, -180));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('App Icon'), findsOneWidget);
      expect(find.text('Onyx'), findsOneWidget);

      await tester.tap(find.text('App Icon'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(AppIconPickerPage), findsOneWidget);
      expect(find.text('MY WORKOUTS'), findsNothing);
      expect(find.byIcon(Icons.fitness_center_rounded), findsNothing);
      expect(find.text('Onyx'), findsOneWidget);
      expect(find.text('Your Icon'), findsOneWidget);

      // Swipe to Whiteout
      await tester.drag(find.byType(PageView), const Offset(-200, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Whiteout'), findsOneWidget);
      expect(find.text('Use Whiteout'), findsOneWidget);

      await tester.tap(find.byKey(const Key('app_icon_apply_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(state.appIconId, 'light');
      expect(find.text('Your Icon'), findsOneWidget);

      // Navigate back to Settings and confirm updated row label
      await tester.tap(find.byKey(const Key('app_icon_back_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(AppIconPickerPage), findsNothing);
      expect(find.text('Whiteout'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
