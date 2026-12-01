import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/data/app_icon_service.dart';
import 'package:flutter_application_8/screens/settings_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppIconService & WorkoutState persistence', () {
    test('defaults to dark and maps dark, light, and legacy icon options cleanly', () {
      expect(AppIconService.normalizeIconId(null), 'dark');
      expect(AppIconService.normalizeIconId('invalid'), 'dark');
      expect(AppIconService.normalizeIconId('light'), 'light');
      expect(AppIconService.normalizeIconId('legacy'), 'legacy');

      expect(AppIconService.optionForId('dark').assetPath, 'assets/app_icon_dark.png');
      expect(AppIconService.optionForId('light').assetPath, 'assets/app_icon_light.png');
      expect(AppIconService.optionForId('legacy').assetPath, 'assets/app_icon.webp');
    });

    test('persists and restores appIconId across SharedPreferences and full backup', () async {
      final state = WorkoutState();
      await state.loadData();
      expect(state.appIconId, 'dark');

      await state.setAppIcon('light');
      expect(state.appIconId, 'light');

      final reloaded = WorkoutState();
      await reloaded.loadData();
      expect(reloaded.appIconId, 'light');

      final backup = await reloaded.buildFullBackupPayload();
      expect(backup['appIconId'], 'light');

      final tempDir = Directory.systemTemp.createTempSync('icon_backup_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final restored = WorkoutState();
      await restored.loadData();
      await restored.restoreFullBackupPayload(
        backup,
        overrideDocumentsDir: tempDir.path,
      );
      expect(restored.appIconId, 'light');
    });
  });

  group('SettingsPage App Icon picker UI', () {
    testWidgets('displays App Icon row and switches Dark -> Light -> Legacy cleanly', (tester) async {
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

      // Drag down cleanly so App Icon sits centered below the pinned Settings header
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -180));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('App Icon'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);

      await tester.tap(find.text('App Icon'));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('Dark'), findsWidgets);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Legacy'), findsOneWidget);

      await tester.tap(find.text('Light'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(state.appIconId, 'light');

      await tester.tap(find.text('Legacy'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(state.appIconId, 'legacy');

      await tester.tap(find.text('Done'));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('Legacy'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
