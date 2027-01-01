import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/data/theme_helper.dart';
import 'package:flutter_application_8/screens/google_health_page.dart';
import 'package:flutter_application_8/screens/home_page.dart';
import 'package:flutter_application_8/screens/progress_page.dart';
import 'package:flutter_application_8/screens/settings_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'use_material_you': true,
    });
  });

  group('Material You ColorScheme normalization', () {
    test('populates distinct surfaceContainer elevation ramp from flat dark/light dynamic schemes', () {
      // Simulate a legacy dynamic_color ColorScheme where all surfaceContainer*
      // tokens fall back to `surface` (#1B1B1F in dark, #FFFBFE in light).
      const legacyFlatDark = ColorScheme(
        brightness: Brightness.dark,
        primary: Color(0xFFBAC3FF),
        onPrimary: Color(0xFF222C61),
        primaryContainer: Color(0xFF394379),
        onPrimaryContainer: Color(0xFFDEE1FF),
        secondary: Color(0xFFC4C5DD),
        onSecondary: Color(0xFF2D2F42),
        secondaryContainer: Color(0xFF434559),
        onSecondaryContainer: Color(0xFFE0E1F9),
        tertiary: Color(0xFFE6BAD7),
        onTertiary: Color(0xFF45263D),
        error: Color(0xFFFFB4AB),
        onError: Color(0xFF690005),
        surface: Color(0xFF1B1B1F),
        onSurface: Color(0xFFE4E1E6),
      );
      expect(legacyFlatDark.surfaceContainer, legacyFlatDark.surface);
      expect(legacyFlatDark.surfaceContainerLow, legacyFlatDark.surface);
      expect(legacyFlatDark.surfaceContainerHigh, legacyFlatDark.surface);

      final normalizedDark = normalizeMaterialYouScheme(
        dynamicScheme: legacyFlatDark,
        brightness: Brightness.dark,
      );

      expect(normalizedDark.primary, isNotNull);
      expect(normalizedDark.surfaceContainer, isNot(normalizedDark.surface));
      expect(normalizedDark.surfaceContainerLow, isNot(normalizedDark.surface));
      expect(normalizedDark.surfaceContainerHigh, isNot(normalizedDark.surface));
      expect(normalizedDark.surfaceContainerHighest, isNot(normalizedDark.surface));

      // Verify monotonic dark tonal elevation steps (darker bg -> brighter containers).
      expect(
        normalizedDark.surface.computeLuminance() < normalizedDark.surfaceContainerLow.computeLuminance(),
        isTrue,
      );
      expect(
        normalizedDark.surfaceContainerLow.computeLuminance() < normalizedDark.surfaceContainer.computeLuminance(),
        isTrue,
      );
      expect(
        normalizedDark.surfaceContainer.computeLuminance() < normalizedDark.surfaceContainerHigh.computeLuminance(),
        isTrue,
      );
      expect(
        normalizedDark.surfaceContainerHigh.computeLuminance() < normalizedDark.surfaceContainerHighest.computeLuminance(),
        isTrue,
      );

      const legacyFlatLight = ColorScheme(
        brightness: Brightness.light,
        primary: Color(0xFF515B92),
        onPrimary: Color(0xFFFFFFFF),
        primaryContainer: Color(0xFFDEE1FF),
        onPrimaryContainer: Color(0xFF0A154B),
        secondary: Color(0xFF5B5D72),
        onSecondary: Color(0xFFFFFFFF),
        secondaryContainer: Color(0xFFE0E1F9),
        onSecondaryContainer: Color(0xFF181A2C),
        tertiary: Color(0xFF77536D),
        onTertiary: Color(0xFFFFFFFF),
        error: Color(0xFFBA1A1A),
        onError: Color(0xFFFFFFFF),
        surface: Color(0xFFFEFBFF),
        onSurface: Color(0xFF1B1B1F),
      );
      expect(legacyFlatLight.surfaceContainer, legacyFlatLight.surface);

      final normalizedLight = normalizeMaterialYouScheme(
        dynamicScheme: legacyFlatLight,
        brightness: Brightness.light,
      );

      expect(normalizedLight.surfaceContainer, isNot(normalizedLight.surface));
      expect(normalizedLight.surfaceContainerLow, isNot(normalizedLight.surface));
      expect(normalizedLight.surfaceContainerHigh, isNot(normalizedLight.surface));
      expect(normalizedLight.surfaceContainerHighest, isNot(normalizedLight.surface));

      // Verify monotonic light tonal elevation steps (bright bg -> deeper containers).
      expect(
        normalizedLight.surface.computeLuminance() > normalizedLight.surfaceContainerLow.computeLuminance(),
        isTrue,
      );
      expect(
        normalizedLight.surfaceContainerLow.computeLuminance() > normalizedLight.surfaceContainer.computeLuminance(),
        isTrue,
      );
      expect(
        normalizedLight.surfaceContainer.computeLuminance() > normalizedLight.surfaceContainerHigh.computeLuminance(),
        isTrue,
      );
      expect(
        normalizedLight.surfaceContainerHigh.computeLuminance() > normalizedLight.surfaceContainerHighest.computeLuminance(),
        isTrue,
      );
    });

    test('synthesizes complete tonal scheme when OS dynamicScheme is null', () {
      final fallbackDark = normalizeMaterialYouScheme(
        dynamicScheme: null,
        brightness: Brightness.dark,
      );
      final fallbackLight = normalizeMaterialYouScheme(
        dynamicScheme: null,
        brightness: Brightness.light,
      );

      expect(fallbackDark.surfaceContainer, isNot(fallbackDark.surface));
      expect(fallbackDark.surfaceContainerHigh, isNot(fallbackDark.surfaceContainer));
      expect(fallbackLight.surfaceContainer, isNot(fallbackLight.surface));
      expect(fallbackLight.surfaceContainerHigh, isNot(fallbackLight.surfaceContainer));
    });
  });

  group('Material You screen surfaces contrast', () {
    Future<WorkoutState> createMaterialYouState({required bool isDarkMode}) async {
      SharedPreferences.setMockInitialValues({
        'use_material_you': true,
        'is_dark_mode': isDarkMode,
      });
      final state = WorkoutState();
      await state.loadData();
      state.addDay('Push Day');
      return state;
    }

    for (final isDark in [true, false]) {
      testWidgets('HomePage separates cards, calendar pills, and timer track from scaffold (${isDark ? "dark" : "light"})', (tester) async {
        final state = await createMaterialYouState(isDarkMode: isDark);
        final scheme = normalizeMaterialYouScheme(
          dynamicScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF4D66B2),
            brightness: isDark ? Brightness.dark : Brightness.light,
          ),
          brightness: isDark ? Brightness.dark : Brightness.light,
        );

        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: scheme,
              scaffoldBackgroundColor: scheme.surface,
            ),
            home: HomePage(appState: state),
          ),
        );
        await tester.pumpAndSettle();

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        final scaffoldBg = scaffold.backgroundColor!;

        // Workout day card container must not match scaffold background.
        final dayTitleFinder = find.text('Push Day');
        expect(dayTitleFinder, findsOneWidget);
        final decoratedContainers = tester.widgetList<Container>(find.byType(Container)).where((c) {
          final dec = c.decoration;
          return dec is BoxDecoration && dec.color == scheme.surfaceContainer;
        }).toList();
        expect(decoratedContainers, isNotEmpty);
        for (final c in decoratedContainers) {
          expect((c.decoration! as BoxDecoration).color, isNot(scaffoldBg));
        }

        // Rest timer bar track & unselected calendar chips use surfaceContainerHigh != scaffold.
        final elevatedContainers = tester.widgetList<Container>(find.byType(Container)).where((c) {
          final dec = c.decoration;
          return dec is BoxDecoration && dec.color == scheme.surfaceContainerHigh;
        }).toList();
        expect(elevatedContainers, isNotEmpty);
        expect(scheme.surfaceContainerHigh, isNot(scaffoldBg));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 400));
      });

      testWidgets('SettingsPage, ProgressPage & GoogleHealthPage render cleanly in Material You (${isDark ? "dark" : "light"})', (tester) async {
        final state = await createMaterialYouState(isDarkMode: isDark);
        final scheme = normalizeMaterialYouScheme(
          dynamicScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF3E7B58),
            brightness: isDark ? Brightness.dark : Brightness.light,
          ),
          brightness: isDark ? Brightness.dark : Brightness.light,
        );

        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final theme = ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: scheme.surface,
        );

        await tester.pumpWidget(MaterialApp(theme: theme, home: SettingsPage(appState: state)));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Settings'), findsOneWidget);

        await tester.pumpWidget(MaterialApp(theme: theme, home: ProgressPage(appState: state)));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('My Progress'), findsOneWidget);

        await tester.pumpWidget(MaterialApp(theme: theme, home: GoogleHealthPage(appState: state)));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Overview Panel'), findsOneWidget);
        expect(scheme.surfaceContainer, isNot(scheme.surface));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 400));
      });
    }
  });
}
