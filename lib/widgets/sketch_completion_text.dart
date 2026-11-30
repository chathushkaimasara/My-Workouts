import 'package:flutter/material.dart';

class SketchCompletionText extends StatelessWidget {
  final String text;
  final bool isCompleted;
  final TextStyle style;
  final Color? strikeColor;

  const SketchCompletionText({
    super.key,
    required this.text,
    required this.isCompleted,
    required this.style,
    this.strikeColor,
  });

  @override
  Widget build(BuildContext context) {
    final Color effectiveStrike = strikeColor ?? style.color ?? Colors.white;

    return AnimatedScale(
      scale: isCompleted ? 1.04 : 1.0,
      alignment: Alignment.centerLeft,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: style,
            child: Text(text),
          ),
          Positioned(
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: isCompleted ? 1.0 : 0.0),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                builder: (context, progress, child) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress.clamp(0.0, 1.0),
                      child: child,
                    ),
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 2,
                  decoration: BoxDecoration(
                    color: effectiveStrike,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
