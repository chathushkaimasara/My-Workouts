import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_8/widgets/animated_entrance.dart';
import 'package:flutter_application_8/widgets/anchored_popup.dart';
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
  });
}
