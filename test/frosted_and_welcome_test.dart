import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_8/screens/home_page.dart';
import 'package:flutter_application_8/screens/main_shell_page.dart';
import 'package:flutter_application_8/screens/settings_page.dart';
import 'package:flutter_application_8/screens/welcome_page.dart';
import 'package:flutter_application_8/state/workout_state.dart';
import 'package:flutter_application_8/widgets/anchored_popup.dart';
import 'package:flutter_application_8/widgets/frosted_surface.dart';
import 'package:flutter_application_8/widgets/profile_avatar_button.dart';
import 'package:flutter_application_8/widgets/running_shoe_icon.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppFrostedSurface optimization and rendering', () {
    test('computeSigma strictly bounds blur radius to [2.5 .. 14.0]', () {
      expect(AppFrostedSurface.computeSigma(-1.0), 2.5);
      expect(AppFrostedSurface.computeSigma(0.0), 2.5);
      expect(AppFrostedSurface.computeSigma(0.5), closeTo(8.25, 0.001));
      expect(AppFrostedSurface.computeSigma(1.0), 14.0);
      expect(AppFrostedSurface.computeSigma(3.0), 14.0);
    });

    testWidgets('omits BackdropFilter completely when disabled and uses capped sigma when enabled',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppFrostedSurface(
              enabled: false,
              intensity: 0.75,
              baseColor: Color(0xFF141414),
              isDark: true,
              child: Text('Solid Header'),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Solid Header'), findsOneWidget);

      final BackdropKey sharedKey = BackdropKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BackdropGroup(
              backdropKey: sharedKey,
              child: AppFrostedSurface(
                enabled: true,
                intensity: 1.0,
                baseColor: const Color(0xFF141414),
                isDark: true,
                borderRadius: BorderRadius.circular(20),
                backdropKey: sharedKey,
                child: const Text('Frosted Header'),
              ),
            ),
          ),
        ),
      );

      final backdrop = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
      expect(backdrop.backdropGroupKey, same(sharedKey));
      expect(
        backdrop.filter,
        ImageFilter.blur(
          sigmaX: 14.0,
          sigmaY: 14.0,
          tileMode: TileMode.clamp,
        ),
      );
      expect(find.byType(ClipRRect), findsOneWidget);
      expect(find.text('Frosted Header'), findsOneWidget);
    });
  });

  group('WorkoutState blur settings & SettingsPage UI', () {
    test('defaults Frosted Glass off and persists toggled blur state and intensity', () async {
      final state = WorkoutState();
      await state.loadData();

      expect(state.frostedBlurEnabled, isFalse);
      expect(state.blurIntensity, closeTo(0.55, 0.001));

      state.toggleFrostedBlur();
      state.setBlurIntensity(0.82);

      expect(state.frostedBlurEnabled, isTrue);
      expect(state.blurIntensity, closeTo(0.82, 0.001));

      state.setBlurIntensity(2.5);
      expect(state.blurIntensity, 1.0);
      state.setBlurIntensity(0.01);
      expect(state.blurIntensity, 0.15);

      state.setBlurIntensity(0.68);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final reloaded = WorkoutState();
      await reloaded.loadData();
      expect(reloaded.frostedBlurEnabled, isTrue);
      expect(reloaded.blurIntensity, closeTo(0.68, 0.001));
    });

    testWidgets('SettingsPage toggles Frosted Glass and updates Blur Intensity live',
        (tester) async {
      final state = WorkoutState();
      await state.loadData();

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

      // Drag down cleanly so Frosted Glass sits centered below sticky Settings header
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      final Finder switchFinder = find.byKey(const Key('frosted_blur_switch'));
      expect(switchFinder, findsOneWidget);

      // Default OFF -> slider hidden, sticky header has zero BackdropFilter
      expect(find.byKey(const Key('frosted_blur_slider')), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.tap(switchFinder);
      await tester.pump(const Duration(milliseconds: 350));

      expect(state.frostedBlurEnabled, isTrue);
      expect(find.byKey(const Key('frosted_blur_slider')), findsOneWidget);
      expect(find.text('55%'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsWidgets);

      final Slider slider =
          tester.widget<Slider>(find.byKey(const Key('frosted_blur_slider')));
      slider.onChanged!(0.9);
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('90%'), findsOneWidget);
      expect(state.blurIntensity, closeTo(0.9, 0.001));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });
  });

  group('Home static title, Profile pop-out & MainShell tab slide', () {
    testWidgets('HomePage renders static My Workouts title cleanly with no animation wrapper',
        (tester) async {
      final state = WorkoutState();
      await state.loadData();
      state.addDay('Upper Body');

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(appState: state),
        ),
      );
      await tester.pumpAndSettle();

      final Finder titleFinder = find.byKey(const Key('home_header_title'));
      expect(titleFinder, findsOneWidget);
      expect(find.text('My Schedule'), findsOneWidget);
      expect(find.text('My Schedule >'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('ProfileAvatarButton pops SettingsPage out from profile icon and buildSlidePageRoute slides',
        (tester) async {
      final state = WorkoutState();
      await state.loadData();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: ProfileAvatarButton(
                  appState: state,
                  textColor: Colors.white,
                  borderColor: Colors.white24,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(ProfileAvatarButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      // Pop-out uses anchored ScaleTransition starting near 0.05 (expanded < 1.0 mid-flight)
      expect(find.byType(ScaleTransition), findsWidgets);

      await tester.pump(const Duration(milliseconds: 360));
      expect(find.byType(SettingsPage), findsOneWidget);

      final route = buildSlidePageRoute<void>(builder: (_) => const SizedBox());
      expect(route.runtimeType.toString(), contains('CupertinoPageRoute'));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('MainShellPage slides pages cleanly on navbar tap and blurs bottom dock when enabled',
        (tester) async {
      final state = WorkoutState();
      await state.loadData();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: MainShellPage(appState: state),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);

      final State homeStateBefore = tester.state(find.byType(HomePage));

      // Tapping Running nav icon slides PageView tabs smoothly side-by-side.
      await tester.tap(find.byType(RunningShoeIcon));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));

      final PageView pageView = tester.widget<PageView>(
        find.byKey(const Key('main_shell_page_view')),
      );
      expect(pageView.controller!.page, greaterThan(0.0));
      expect(pageView.controller!.page, lessThan(1.0));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('tab_slot_0'))).dx,
        lessThan(0.0),
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('tab_slot_1'))).dx,
        greaterThan(0.0),
      );

      state.toggleFrostedBlur();
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsWidgets);
      expect(
        tester.state(find.byType(HomePage, skipOffstage: false)),
        same(homeStateBefore),
      );

      // Returning via navbar slides HomePage back cleanly without triggering FAB bounce.
      await tester.tap(find.byIcon(Icons.fitness_center_rounded).last);
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(HomePage)), same(homeStateBefore));
      final Transform fabTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byKey(const Key('home_add_fab')),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(fabTransform.transform.storage[0], closeTo(1.0, 0.001));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });
  });

  group('WelcomePage clean slides without eyebrow clutter', () {
    testWidgets('renders big titles + chips without eyebrow pills above titles and completes onboarding',
        (tester) async {
      final state = WorkoutState();
      await state.loadData();
      expect(state.isFirstLaunch, isTrue);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: WelcomePage(appState: state),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      // Slide 0: clean title + feature chips, NO extra eyebrow text pill above title
      expect(find.byKey(const Key('welcome_eyebrow_0')), findsNothing);
      expect(find.textContaining('v2.5.0'), findsNothing);
      expect(find.text('Daily Splits'), findsOneWidget);
      expect(find.text('Live Rest Pill'), findsOneWidget);

      // Drag the IosSlideToStart knob to enter slide 1
      await tester.drag(find.byIcon(Icons.arrow_forward_ios_rounded), const Offset(340, 0));
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 600));

      // Slide 1: Running GPS & Calorie Profile
      expect(find.text('4 Map Styles'), findsOneWidget);
      expect(find.text('Calorie Profile'), findsOneWidget);

      await tester.tap(find.byKey(const Key('welcome_continue_button')));
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 600));

      // Slide 2: Body Atlas & 1RM Charts
      expect(find.text('Male & Female Atlas'), findsOneWidget);
      expect(find.text('1RM Curves'), findsOneWidget);

      await tester.tap(find.byKey(const Key('welcome_continue_button')));
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 600));

      // Slide 3: Health Connect, Frosted & Icons, Drive & JSON
      expect(find.text('Health Connect'), findsOneWidget);
      expect(find.text('Frosted & Icons'), findsOneWidget);
      expect(find.text('Drive & JSON'), findsOneWidget);

      await tester.tap(find.byKey(const Key('welcome_continue_button')));
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 600));

      // Slide 4: Profile setup & completion
      expect(find.text("Who's lifting today?"), findsOneWidget);
      await tester.enterText(find.byKey(const Key('welcome_name_input')), 'Alex');
      await tester.pump();

      await tester.tap(find.byKey(const Key('welcome_continue_button')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 550));

      expect(state.userName, 'Alex');
      expect(state.isFirstLaunch, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    });
  });
}
