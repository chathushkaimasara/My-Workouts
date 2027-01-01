import 'dart:convert';
import 'dart:io';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/data/app_legal_notices.dart';
import 'package:flutter_application_8/data/health_sync_service.dart';
import 'package:flutter_application_8/data/map_tile_config.dart';
import 'package:flutter_application_8/models/workout_models.dart';
import 'package:flutter_application_8/screens/google_health_page.dart';
import 'package:flutter_application_8/screens/progress_page.dart';
import 'package:flutter_application_8/screens/settings_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';
import 'package:flutter_application_8/widgets/health_heart_icon.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HealthSyncService formatting & aggregation', () {
    test('formats wearable and fitness app sources cleanly', () {
      expect(
        HealthSyncService.formatSourceName('com.sec.android.app.shealth'),
        'Samsung Health',
      );
      expect(
        HealthSyncService.formatSourceName('com.samsung.android.wear.shealth'),
        'Galaxy Watch',
      );
      expect(
        HealthSyncService.formatSourceName('com.garmin.android.apps.connectmobile'),
        'Garmin Connect',
      );
      expect(HealthSyncService.formatSourceName('com.fitbit.FitbitMobile'), 'Fitbit');
      expect(HealthSyncService.formatSourceName('com.strava'), 'Strava');
      expect(
        HealthSyncService.formatWorkoutActivityType('TRADITIONAL_STRENGTH_TRAINING'),
        'Strength Training',
      );
      expect(
        HealthSyncService.formatWorkoutActivityType('HIGH_INTENSITY_INTERVAL_TRAINING'),
        'HIIT',
      );
    });

    test('maps HR curve, time-weighted calories/steps, active mins, and source onto session window', () {
      final start = DateTime(2026, 11, 30, 9, 0);
      final end = DateTime(2026, 11, 30, 9, 40);

      final samples = <HealthSyncSample>[
        HealthSyncSample(
          kind: HealthSyncMetricKind.heartRate,
          numericValue: 68,
          startTime: start.subtract(const Duration(minutes: 25)),
          endTime: start.subtract(const Duration(minutes: 25)),
          sourceName: 'Galaxy Watch',
        ),
        for (int i = 0; i < 32; i++)
          HealthSyncSample(
            kind: HealthSyncMetricKind.heartRate,
            numericValue: (110 + (i % 40)).toDouble(),
            startTime: start.add(Duration(minutes: i + 1)),
            endTime: start.add(Duration(minutes: i + 1)),
            sourceName: 'com.sec.android.app.shealth',
          ),
        HealthSyncSample(
          kind: HealthSyncMetricKind.activeCalories,
          numericValue: 400.0,
          startTime: DateTime(2026, 11, 30, 8, 40),
          endTime: DateTime(2026, 11, 30, 9, 20),
          sourceName: 'com.sec.android.app.shealth',
        ),
        HealthSyncSample(
          kind: HealthSyncMetricKind.activeCalories,
          numericValue: 120.0,
          startTime: DateTime(2026, 11, 30, 9, 20),
          endTime: DateTime(2026, 11, 30, 9, 38),
          sourceName: 'com.sec.android.app.shealth',
        ),
        HealthSyncSample(
          kind: HealthSyncMetricKind.steps,
          numericValue: 1850,
          startTime: DateTime(2026, 11, 30, 9, 5),
          endTime: DateTime(2026, 11, 30, 9, 35),
          sourceName: 'com.sec.android.app.shealth',
        ),
      ];

      final metrics = HealthSyncService.aggregateSessionMetrics(
        samples: samples,
        windowStart: start,
        windowEnd: end,
      );

      expect(metrics.hasMetrics, true);
      expect(metrics.minHeartRate, 110);
      expect(metrics.maxHeartRate, 141);
      expect(metrics.avgHeartRate, inInclusiveRange(124, 127));
      expect(metrics.heartRateSamples.length, 24);
      expect(metrics.activeCalories, 320);
      expect(metrics.steps, 1850);
      expect(metrics.activeMinutes, 38);
      expect(metrics.sourceName, 'com.sec.android.app.shealth');
    });
  });

  group('WorkoutState Health mapping, Watch Runs & Lossless Backup', () {
    test('enriches sessions & runs, imports unmatched watch runs & workouts idempotently', () {
      final state = WorkoutState();
      final now = DateTime(2026, 11, 30, 14, 0);
      final wStart = now.subtract(const Duration(hours: 2));
      final wEnd = now.subtract(const Duration(hours: 1, minutes: 15));
      final rStart = now.subtract(const Duration(hours: 5));
      final rEnd = now.subtract(const Duration(hours: 4, minutes: 30));

      state.sessionHistory.add(
        WorkoutSession(
          id: 's1',
          dayId: 'd1',
          dayName: 'Push Day',
          startTime: wStart,
          endTime: wEnd,
        ),
      );
      state.runHistory.add(
        RunSession(
          id: 'r1',
          title: 'Morning Run',
          startTime: rStart,
          endTime: rEnd,
          durationSeconds: 1800,
          distanceMeters: 5000,
          calories: 300,
          usedGps: true,
          routePoints: const [],
        ),
      );

      final samples = <HealthSyncSample>[
        HealthSyncSample(
          kind: HealthSyncMetricKind.workout,
          numericValue: 0,
          startTime: wStart,
          endTime: wEnd,
          sourceName: 'Wear OS',
          uuid: 'hc-w1',
          workoutActivityType: 'STRENGTH_TRAINING',
          workoutCalories: 280,
        ),
        HealthSyncSample(
          kind: HealthSyncMetricKind.heartRate,
          numericValue: 136,
          startTime: wStart.add(const Duration(minutes: 10)),
          endTime: wStart.add(const Duration(minutes: 10)),
          sourceName: 'Wear OS',
        ),
        HealthSyncSample(
          kind: HealthSyncMetricKind.heartRate,
          numericValue: 158,
          startTime: rStart.add(const Duration(minutes: 10)),
          endTime: rStart.add(const Duration(minutes: 10)),
          sourceName: 'Wear OS',
        ),
        HealthSyncSample(
          kind: HealthSyncMetricKind.activeCalories,
          numericValue: 355,
          startTime: rStart,
          endTime: rEnd,
          sourceName: 'Wear OS',
        ),
        // Unmatched standalone watch strength workout
        HealthSyncSample(
          kind: HealthSyncMetricKind.workout,
          numericValue: 0,
          startTime: now.subtract(const Duration(hours: 10)),
          endTime: now.subtract(const Duration(hours: 9, minutes: 25)),
          sourceName: 'Garmin Connect',
          uuid: 'garmin-hiit-1',
          workoutActivityType: 'HIGH_INTENSITY_INTERVAL_TRAINING',
          workoutCalories: 310,
        ),
        // Unmatched standalone watch running activity
        HealthSyncSample(
          kind: HealthSyncMetricKind.workout,
          numericValue: 0,
          startTime: now.subtract(const Duration(hours: 8)),
          endTime: now.subtract(const Duration(hours: 7, minutes: 35)),
          sourceName: 'Garmin Connect',
          uuid: 'garmin-run-1',
          workoutActivityType: 'RUNNING',
          workoutCalories: 260,
          workoutDistanceMeters: 4200,
        ),
        HealthSyncSample(
          kind: HealthSyncMetricKind.weightKg,
          numericValue: 74.2,
          startTime: now.subtract(const Duration(hours: 1)),
          endTime: now.subtract(const Duration(hours: 1)),
          sourceName: 'Fitbit',
        ),
      ];

      final res = state.applyHealthSamplesToHistory(
        samples,
        importUnmatchedWorkouts: true,
        importWatchRuns: true,
        syncBodyMetrics: true,
        referenceNow: now,
      );

      expect(res.authorized, true);
      expect(res.updatedWorkoutSessions, 1);
      expect(res.updatedRunSessions, 1);
      expect(res.importedWatchRuns.length, 1);
      expect(state.profileWeightKg, closeTo(74.2, 0.01));

      // Verify both unmatched watch HIIT workout AND unmatched watch run imported cleanly
      expect(state.sessionHistory.length, 2);
      expect(state.runHistory.length, 2);
      final importedRun = state.runHistory.firstWhere((r) => r.id == 'hc_run_garmin-run-1');
      expect(importedRun.distanceMeters, 4200);
      expect(importedRun.calories, 260);
      expect(importedRun.locationLabel, 'Garmin Connect');

      // Re-running with identical data never duplicates either imported run or session
      state.applyHealthSamplesToHistory(
        samples,
        importUnmatchedWorkouts: true,
        importWatchRuns: true,
        referenceNow: now,
      );
      expect(state.sessionHistory.length, 2);
      expect(state.runHistory.length, 2);
    });

    test('buildFullBackupPayload & restoreFullBackupPayload preserve images, GPS runs, healthData & Gmail fallback', () async {
      final tempRoot = await Directory.systemTemp.createTemp('mw_backup_test_');
      addTearDown(() => tempRoot.delete(recursive: true));

      const avatarBytes = [0xFF, 0xD8, 0xFF, 0xE0, 0, 1, 2, 3, 4, 5, 6, 7, 1, 2, 3];
      const dayBytes = [0xFF, 0xD8, 0xFF, 0xE0, 0, 1, 2, 3, 4, 5, 6, 7, 9, 8, 7];
      final profileImg = File('${tempRoot.path}/avatar_orig.jpg')
        ..writeAsBytesSync(avatarBytes);
      final dayImg = File('${tempRoot.path}/push_day.jpg')
        ..writeAsBytesSync(dayBytes);

      final source = WorkoutState();
      await source.loadData();
      source.userName = 'My Name';
      source.googleAccountName = 'Alex Athlete';
      source.googleAccountEmail = 'alex@gmail.com';
      expect(source.effectiveDisplayName, 'Alex Athlete');

      source.userName = 'Custom Name';
      expect(source.effectiveDisplayName, 'Custom Name');

      source.profileImagePath = profileImg.path;
      source.days = [
        WorkoutDay(
          id: 'day_1',
          name: 'Push',
          imagePath: dayImg.path,
          isPinned: true,
          scheduledDays: const [1, 4],
          workouts: [WorkoutItem(id: 'w_1', name: 'Bench Press', sets: 4, reps: 8, isCompleted: true)],
        ),
      ];
      source.runLocationEnabled = true;
      source.autoSyncRunsToHealth = true;
      source.healthConnectEnabled = true;
      source.runHistory = [
        RunSession(
          id: 'r_track',
          title: 'Trail 5K',
          startTime: DateTime(2026, 11, 29, 7, 0),
          endTime: DateTime(2026, 11, 29, 7, 25),
          durationSeconds: 1500,
          distanceMeters: 5000,
          calories: 380,
          usedGps: true,
          routePoints: [
            RunPoint(lat: 6.9271, lng: 79.8612, timestamp: DateTime(2026, 11, 29, 7, 0)),
            RunPoint(lat: 6.9290, lng: 79.8630, timestamp: DateTime(2026, 11, 29, 7, 15)),
          ],
          healthData: HealthSessionMetrics(avgHeartRate: 154, activeCalories: 392, sourceName: 'Garmin Connect'),
        ),
      ];
      source.sessionHistory = [
        WorkoutSession(
          id: 's_1',
          dayId: 'day_1',
          dayName: 'Push',
          startTime: DateTime(2026, 11, 29, 17, 0),
          endTime: DateTime(2026, 11, 29, 17, 45),
          healthData: HealthSessionMetrics(avgHeartRate: 132, activeCalories: 295, activeMinutes: 39),
        ),
      ];

      final payload = jsonDecode(jsonEncode(
        await source.buildFullBackupPayload(
          overrideAllowedImageRoots: [tempRoot.path],
        ),
      )) as Map<String, dynamic>;
      expect(payload['profileImageBase64'], isNotNull);
      expect((payload['days'] as List).first['imageBase64'], isNotNull);
      // Active OAuth identity and secrets must not be exported in unencrypted backups
      expect(payload['googleAccountEmail'], isNull);

      final restoredDir = Directory('${tempRoot.path}/restored')..createSync();
      final target = WorkoutState();
      await target.loadData();
      await target.restoreFullBackupPayload(
        payload,
        overrideDocumentsDir: restoredDir.path,
      );

      expect(target.userName, 'Custom Name');
      // Restoring an untrusted backup must not spoof active Google Sign-In state
      expect(target.googleAccountEmail, isNull);
      expect(target.runLocationEnabled, true);
      expect(target.autoSyncRunsToHealth, true);
      expect(target.healthConnectEnabled, true);
      expect(target.profileImagePath, isNotNull);
      expect(File(target.profileImagePath!).readAsBytesSync(), avatarBytes);
      expect(target.days.length, 1);
      expect(target.days.first.imagePath, isNotNull);
      expect(File(target.days.first.imagePath!).readAsBytesSync(), dayBytes);
      expect(target.runHistory.single.routePoints.length, 2);
      expect(target.runHistory.single.healthData?.activeCalories, 392);
      expect(target.sessionHistory.single.healthData?.activeMinutes, 39);
    });
  });

  group('Google Health & Settings UI widgets', () {
    testWidgets('ProgressPage shows burned calories card + bottom-right Google Health FAB + Session HR dialog', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.healthConnectEnabled = true;
      final now = DateTime.now();
      state.sessionHistory.add(
        WorkoutSession(
          id: 'sess_hr',
          dayId: 'd1',
          dayName: 'Upper Power',
          startTime: now.subtract(const Duration(minutes: 45)),
          endTime: now,
          healthData: HealthSessionMetrics(
            avgHeartRate: 138,
            minHeartRate: 102,
            maxHeartRate: 169,
            heartRateSamples: const [105, 122, 138, 152, 169, 144, 130],
            activeCalories: 340,
            activeMinutes: 36,
            steps: 940,
            sourceName: 'Samsung Health',
          ),
        ),
      );

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: ProgressPage(appState: state, showBackButton: false),
        ),
      );
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tester.tap(find.text('Sessions'));
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Decluttered inline banner gone; burned calories & Google Health FAB shown cleanly
      expect(find.text('Google Health Telemetry'), findsNothing);
      expect(find.text('Burned Calories'), findsOneWidget);
      expect(find.text('340'), findsOneWidget);
      expect(find.byType(HealthHeartIcon), findsOneWidget);

      // Tap bottom-right Google Health FAB to pop quick telemetry hub
      await tester.tap(find.byType(HealthHeartIcon));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Google Health'), findsOneWidget);
      expect(find.text('Workout Burn'), findsOneWidget);
      expect(find.text('Overview Panel'), findsOneWidget);
      // Dismiss quick popup
      await tester.tapAt(const Offset(10, 10));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Open session detail dialog and verify HR chart renders cleanly
      await tester.tap(find.text('Upper Power'));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('Synced from Samsung Health'), findsOneWidget);
      expect(find.text('138 / 169 bpm'), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);

      await tester.tap(find.text('Done'));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    });

    testWidgets('Redesigned GoogleHealthPage renders Overview Panel and 2x2 Bento cards cleanly', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.googleAccountEmail = 'athlete@gmail.com';
      state.todayHealthOverview = TodayHealthOverview(
        todaySteps: 8420,
        todayActiveCalories: 485,
        latestHeartRate: 72,
        latestHeartRateSource: 'Galaxy Watch',
        todayActiveMinutes: 46,
        connectedSources: const ['Galaxy Watch'],
        fetchedAt: DateTime.now(),
      );

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: GoogleHealthPage(appState: state)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Overview Panel'), findsOneWidget);
      expect(find.text('Wearable Insights'), findsOneWidget);
      expect(find.text('485'), findsOneWidget);
      expect(find.text('72'), findsOneWidget);
      expect(find.text('46'), findsOneWidget);
      expect(find.text('8420'), findsOneWidget);
      expect(find.byType(HealthHeartIcon), findsWidgets);

      final switches = tester.widgetList<CupertinoSwitch>(find.byType(CupertinoSwitch)).toList();
      expect(switches, isNotEmpty);
      for (final sw in switches) {
        expect(sw.thumbColor, Colors.black);
        expect(sw.inactiveTrackColor, const Color(0xFF2C2C2E));
        expect(sw.activeTrackColor, Colors.white);
      }
    });

    testWidgets('SettingsPage shows clean single Calorie Profile, Google Health & Drive rows', (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.googleAccountName = 'Jordan Runner';
      state.googleAccountEmail = 'jordan@gmail.com';

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: SettingsPage(appState: state)),
      );
      await tester.pump(const Duration(milliseconds: 350));

      // Gmail fallback name & email rendered in header
      expect(find.text('Jordan Runner'), findsOneWidget);
      expect(find.text('jordan@gmail.com'), findsOneWidget);

      // Verify Layout subpage links and Health row remain clean on Settings root
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_homescreen_row')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('settings_homescreen_row')), findsOneWidget);
      expect(find.byKey(const Key('settings_navigation_row')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Google Health'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Google Health'), findsOneWidget);
      expect(find.byType(HealthHeartIcon), findsOneWidget);

      // Verify Data section renders Google Drive Backup with signed-in Gmail
      await tester.scrollUntilVisible(
        find.text('Google Drive Backup'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Google Drive Backup'), findsOneWidget);
      expect(find.text('jordan@gmail.com'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Privacy, Terms & Legal'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Privacy, Terms & Legal'), findsOneWidget);
      expect(find.text('App Licenses'), findsOneWidget);

      // Scroll back to top and tap the profile card to verify Profile & Body subpage
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1600));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_profile_card')));
      await tester.pumpAndSettle();

      expect(find.text('Profile & Body'), findsOneWidget);
      expect(find.byKey(const Key('settings_gender_male')), findsOneWidget);
      expect(find.byKey(const Key('settings_gender_female')), findsOneWidget);
      expect(find.text('Body Measurements'), findsOneWidget);
      expect(find.text('Calorie Profile'), findsOneWidget);
    });

    test('MapTileConfig clamps zoom per provider and exposes attributions', () {
      expect(MapTileConfig.clampZoom('opentopomap', 24.0), 17.0);
      expect(MapTileConfig.clampZoom('osm_standard', 24.0), 19.0);
      expect(MapTileConfig.clampZoom('osm_hot', 24.0), 19.0);
      expect(MapTileConfig.clampZoom('carto', 24.0), 19.0);
      expect(MapTileConfig.clampZoom('osm_standard', 0.5), 3.0);

      for (final p in MapTileConfig.providers) {
        expect(p.maxNativeZoom <= p.maxZoom, true);
        expect(p.attribution, isNotEmpty);
      }
    });

    testWidgets('GuidePage, LegalCompliancePage & AppLicensesPage cover updated features and complete licenses', (tester) async {
      AppLegalNotices.registerAppLicenses();
      final licenses = await LicenseRegistry.licenses.toList();
      final pkgNames = licenses.expand((l) => l.packages).toSet();
      expect(pkgNames, contains('My Workout (Application)'));
      expect(pkgNames, contains('Permanent Marker Font (Font Diner)'));
      expect(pkgNames, contains('OpenStreetMap / OSM Humanitarian / OpenTopoMap / CARTO'));
      expect(pkgNames, contains('AndroidX, Health Connect Jetpack & Google Play Services'));
      expect(pkgNames, contains('uCrop (Android Image Cropper)'));
      expect(pkgNames, contains('Health Disclaimer & Trademarks Notice'));

      final state = WorkoutState();
      await state.loadData();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: GuidePage(appState: state)));
      await tester.pumpAndSettle();
      expect(find.text('How to Use'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('My Nutrition & Hydration'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('My Nutrition & Hydration'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Google Health, Drive & Local Backups'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Google Health, Drive & Local Backups'), findsOneWidget);

      await tester.pumpWidget(MaterialApp(home: LegalCompliancePage(appState: state)));
      await tester.pumpAndSettle();
      expect(find.text('Privacy & Legal'), findsOneWidget);
      expect(find.text('Health & Fitness Disclaimer'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Privacy & Data Handling Policy (2027)'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Privacy & Data Handling Policy (2027)'), findsOneWidget);
      expect(AppLegalNotices.appLicenseText, contains('Copyright (c) 2027'));

      await tester.pumpWidget(MaterialApp(home: AppLicensesPage(appState: state)));
      await tester.pumpAndSettle();
      expect(find.text('App Licenses'), findsOneWidget);
    });
  });
}
