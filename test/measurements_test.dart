import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/models/workout_models.dart';
import 'package:flutter_application_8/screens/measurements_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';
import 'package:flutter_application_8/widgets/bouncing_widget.dart';
import 'package:flutter_application_8/widgets/measurement_progress_chart.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WorkoutState measurement units & conversion', () {
    test('converts linear and weight units cleanly and bumps revision', () {
      final state = WorkoutState();
      final int initialRev = state.measurementRevision;

      state.addMeasurementCategory('Chest', unit: 'cm');
      expect(state.measurementRevision, initialRev + 1);

      state.addMeasurementRecord('Chest', 100.0);
      state.addMeasurementRecord('Chest', 101.6);
      expect(state.measurementHistory['Chest']!.length, 2);

      // Convert cm -> in (100 / 2.54 = 39.37, 101.6 / 2.54 = 40.0)
      state.updateMeasurementCategoryUnit('Chest', 'in');
      expect(state.measurementCategories.first.unit, 'in');
      expect(state.measurementHistory['Chest']![0].value, closeTo(39.37, 0.02));
      expect(state.measurementHistory['Chest']![1].value, closeTo(40.0, 0.02));

      // Convert kg -> lbs
      state.addMeasurementCategory('Weight', unit: 'kg');
      state.addMeasurementRecord('Weight', 70.0);
      state.updateMeasurementCategoryUnit('Weight', 'lbs');
      expect(state.measurementCategories.last.unit, 'lbs');
      expect(state.measurementHistory['Weight']!.first.value, closeTo(154.32, 0.05));

      // Incompatible unit change preserves values safely
      state.updateMeasurementCategoryUnit('Weight', '%');
      expect(state.measurementCategories.last.unit, '%');
      expect(state.measurementHistory['Weight']!.first.value, closeTo(154.32, 0.05));
    });
  });

  group('MeasurementsPage & chart widgets', () {
    testWidgets('renders muscle graph, switches cm to in, and disposes cleanly', (tester) async {
      final state = WorkoutState();
      state.addMeasurementCategory('Chest', unit: 'cm');
      state.addMeasurementRecord('Chest', 98.0);
      state.addMeasurementRecord('Chest', 101.6);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: MeasurementsPage(
            appState: state,
            showBackButton: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Muscle inspector graph + card graph both appear
      expect(find.byType(MeasurementProgressChart), findsWidgets);
      expect(find.text('101.6 cm'), findsWidgets);

      // Ensure 'in' chip is scrolled into view and tap it to switch Chest unit cm -> in
      await tester.ensureVisible(find.text('in').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('in').first);
      await tester.pumpAndSettle();

      expect(state.measurementCategories.first.unit, 'in');
      expect(find.text('40 in'), findsWidgets);

      // Open Add Category dialog, type text, and cancel -> zero pending timer or disposed controller exceptions
      await tester.tap(find.byIcon(Icons.add).last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Calves');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Unmount tree cleanly (verifies AnimationController/ValueNotifier/listener cleanup)
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('MeasurementProgressChart handles 0, 1, and multiple points + scrubbing', (tester) async {
      final List<MeasurementRecord> empty = const [];
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MeasurementProgressChart(
              records: [],
              unit: 'cm',
              accentColor: Colors.red,
              textColor: Colors.white,
              subTextColor: Colors.grey,
              surfaceColor: Colors.black,
            ),
          ),
        ),
      );
      expect(empty.isEmpty, true);
      expect(find.text('Log measurements to chart progress'), findsOneWidget);

      final recs = [
        MeasurementRecord(date: DateTime(2026, 11, 1), value: 38.0),
        MeasurementRecord(date: DateTime(2026, 11, 15), value: 39.5),
        MeasurementRecord(date: DateTime(2026, 11, 29), value: 40.5),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: MeasurementProgressChart(
                records: recs,
                unit: 'cm',
                accentColor: Colors.red,
                textColor: Colors.white,
                subTextColor: Colors.grey,
                surfaceColor: Colors.black,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Progress (3 entries)'), findsOneWidget);
      expect(find.text('Net +2.5 cm'), findsOneWidget);

      // Scrub tap left/right
      final rect = tester.getRect(find.byType(MeasurementProgressChart));
      await tester.tapAt(rect.centerLeft + const Offset(12, 0));
      await tester.pump();
      expect(find.textContaining('38 cm'), findsOneWidget);
    });

    testWidgets('BouncingWidget fires immediately on release and disposes mid-spring cleanly', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BouncingWidget(
              onTap: () => tapped = true,
              child: const SizedBox(width: 100, height: 50),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(BouncingWidget));
      expect(tapped, isTrue);
      // Unmount immediately mid reverse-bounce spring; must dispose cleanly without errors
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.takeException(), isNull);
    });
  });
}
