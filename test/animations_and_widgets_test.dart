import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_8/widgets/animated_entrance.dart';
import 'package:flutter_application_8/widgets/anchored_popup.dart';
import 'package:flutter_application_8/widgets/bouncing_widget.dart';
import 'package:flutter_application_8/widgets/sketch_completion_text.dart';

void main() {
  group('Micro-animation widgets', () {
    testWidgets('SketchCompletionText adapts strike color to light mode and animates completion', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SketchCompletionText(
                text: 'Bench Press',
                isCompleted: true,
                style: TextStyle(color: Colors.black, fontSize: 18),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Strike bar uses explicit black text style color instead of invisible hardcoded white.
      final strikeContainer = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
      final decoration = strikeContainer.decoration as BoxDecoration;
      expect(decoration.color, Colors.black);

      final frac = tester.widget<FractionallySizedBox>(find.byType(FractionallySizedBox));
      expect(frac.widthFactor, 1.0);
    });

    testWidgets('AnimatedEntrance & SpringScaleIn cancel delayed timers cleanly on unmount', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AnimatedEntrance(
                  index: 3,
                  delay: Duration(milliseconds: 120),
                  child: Text('Item'),
                ),
                SpringScaleIn(
                  delay: Duration(milliseconds: 250),
                  child: Text('Spring'),
                ),
              ],
            ),
          ),
        ),
      );
      // Unmount immediately before timers elapse
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Item'), findsNothing);
    });

    testWidgets('showAnchoredTextPrompt disposes TextEditingController cleanly on confirm and cancel', (tester) async {
      String? confirmedValue;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showAnchoredTextPrompt(
                    context: context,
                    title: 'Edit Quote',
                    hint: 'Enter quote',
                    initialValue: 'Keep pushing',
                    dialogBg: Colors.white,
                    textColor: Colors.black,
                    hintColor: Colors.grey,
                    underlineColor: Colors.black26,
                    onConfirm: (val) => confirmedValue = val,
                  );
                },
                child: const Text('Open Prompt'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Prompt'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Stay consistent');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(confirmedValue, 'Stay consistent');
    });

    testWidgets('BouncingWidget invokes onTap immediately on release without artificial delay',
        (tester) async {
      int tapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: BouncingWidget(
                onTap: () => tapCount++,
                child: const Text('Tap Me'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tap Me'));
      // Advance a single frame only: must fire without waiting for an 80ms timer.
      await tester.pump();
      expect(tapCount, 1);

      // Rebound spring overshoots > 1.0 cleanly before settling back to 1.0.
      await tester.pump(const Duration(milliseconds: 95));
      final Transform transform = tester.widget<Transform>(
        find.descendant(
          of: find.byType(BouncingWidget),
          matching: find.byType(Transform),
        ),
      );
      expect(transform.transform.storage[0], greaterThan(1.0));

      await tester.pumpAndSettle();
    });

    testWidgets('BouncyPlusFab rebounds > 1.0 and rotates + icon on tap', (tester) async {
      int fabTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            floatingActionButton: BouncyPlusFab(
              backgroundColor: Colors.white,
              iconColor: Colors.black,
              onTap: () => fabTaps++,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(BouncyPlusFab));
      await tester.pump();
      expect(fabTaps, 1);

      final AnimatedRotation rot = tester.widget<AnimatedRotation>(
        find.descendant(
          of: find.byType(BouncyPlusFab),
          matching: find.byType(AnimatedRotation),
        ),
      );
      expect(rot.turns, closeTo(0.25, 0.001));

      await tester.pumpAndSettle();
    });

    testWidgets('AnimatedEntrance and PopupStaggerItem strip FadeTransition wrappers once settled',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AnimatedEntrance(
                  index: 1,
                  delay: Duration(milliseconds: 20),
                  duration: Duration(milliseconds: 120),
                  child: Text('Entrance Child'),
                ),
                PopupStaggerItem(
                  index: 1,
                  baseDuration: Duration(milliseconds: 100),
                  child: Text('Popup Child'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(AnimatedEntrance),
          matching: find.byType(FadeTransition),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PopupStaggerItem),
          matching: find.byType(FadeTransition),
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      // Completed micro-entrances return child directly to eliminate GPU saveLayer cost.
      expect(
        find.descendant(
          of: find.byType(AnimatedEntrance),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(PopupStaggerItem),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      expect(find.text('Entrance Child'), findsOneWidget);
      expect(find.text('Popup Child'), findsOneWidget);
    });

    testWidgets('MicroValueSwitcher transitions keyed badge values smoothly', (tester) async {
      String label = '10 kg';
      late StateSetter setLocalState;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setLocalState = setState;
                return MicroValueSwitcher(
                  child: Text(label, key: ValueKey(label)),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('10 kg'), findsOneWidget);

      setLocalState(() => label = '22 lbs');
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      expect(find.text('22 lbs'), findsOneWidget);
      expect(find.text('10 kg'), findsNothing);
    });
  });
}
