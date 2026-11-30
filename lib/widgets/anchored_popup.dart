import 'package:flutter/material.dart';
import 'bouncing_widget.dart';

/// Computes normalized [Alignment] in `[-1, 1]` corresponding to the center
/// of [sourceContext] within the current viewport so dialogs and pushed routes
/// zoom cleanly out from the tapped button or card.
Alignment computeSourceAlignment(
  BuildContext? sourceContext, {
  Alignment fallback = Alignment.center,
}) {
  if (sourceContext == null) return fallback;
  final RenderObject? renderObj = sourceContext.findRenderObject();
  if (renderObj is! RenderBox || !renderObj.hasSize || !renderObj.attached) {
    return fallback;
  }
  final Size screenSize =
      MediaQuery.maybeSizeOf(sourceContext) ?? Size.zero;
  if (screenSize.width <= 0 || screenSize.height <= 0) return fallback;

  final Offset center = renderObj.localToGlobal(renderObj.size.center(Offset.zero));
  final double ax = ((center.dx / screenSize.width) * 2.0 - 1.0).clamp(-1.0, 1.0);
  final double ay = ((center.dy / screenSize.height) * 2.0 - 1.0).clamp(-1.0, 1.0);
  return Alignment(ax, ay);
}

/// Shows a dialog that zooms & fades smoothly out from [anchorContext] (or [alignment]),
/// mirroring the tactile pop-out feel of the top-right profile avatar -> Settings transition.
Future<T?> showAnchoredGeneralDialog<T>({
  required BuildContext context,
  BuildContext? anchorContext,
  Alignment? alignment,
  required Widget Function(BuildContext dialogContext) builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  Duration transitionDuration = const Duration(milliseconds: 290),
}) {
  final Alignment resolvedAlignment =
      alignment ?? computeSourceAlignment(anchorContext);

  return showGeneralDialog<T>(
    context: context,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.72),
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Dismiss',
    transitionDuration: transitionDuration,
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      return _AnchoredPopTransition(
        animation: animation,
        alignment: resolvedAlignment,
        beginScale: 0.74,
        scaleCurve: Curves.easeOutBack,
        scaleReverseCurve: Curves.easeInCubic,
        fadeCurve: Curves.easeOut,
        fadeReverseCurve: Curves.easeIn,
        child: child,
      );
    },
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
  );
}

/// Builds a [PageRouteBuilder] that zooms and fades a full page cleanly out
/// from [anchorContext] (or [alignment]), matching ProfileAvatarButton -> SettingsPage.
Route<T> buildAnchoredPageRoute<T>({
  required WidgetBuilder builder,
  BuildContext? anchorContext,
  Alignment? alignment,
  Duration transitionDuration = const Duration(milliseconds: 300),
  Duration reverseTransitionDuration = const Duration(milliseconds: 220),
}) {
  final Alignment resolvedAlignment =
      alignment ?? computeSourceAlignment(anchorContext);

  return PageRouteBuilder<T>(
    transitionDuration: transitionDuration,
    reverseTransitionDuration: reverseTransitionDuration,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return _AnchoredPopTransition(
        animation: animation,
        alignment: resolvedAlignment,
        beginScale: 0.88,
        scaleCurve: Curves.easeOutCubic,
        scaleReverseCurve: Curves.easeInCubic,
        fadeCurve: Curves.easeOutCubic,
        fadeReverseCurve: Curves.easeInCubic,
        child: child,
      );
    },
  );
}

class _AnchoredPopTransition extends StatefulWidget {
  final Animation<double> animation;
  final Alignment alignment;
  final double beginScale;
  final Curve scaleCurve;
  final Curve scaleReverseCurve;
  final Curve fadeCurve;
  final Curve fadeReverseCurve;
  final Widget child;

  const _AnchoredPopTransition({
    required this.animation,
    required this.alignment,
    required this.beginScale,
    required this.scaleCurve,
    required this.scaleReverseCurve,
    required this.fadeCurve,
    required this.fadeReverseCurve,
    required this.child,
  });

  @override
  State<_AnchoredPopTransition> createState() => _AnchoredPopTransitionState();
}

class _AnchoredPopTransitionState extends State<_AnchoredPopTransition> {
  late CurvedAnimation _scaleCurved;
  late CurvedAnimation _fadeCurved;
  late Animation<double> _scaleAnimation;

  void _initAnimations() {
    _scaleCurved = CurvedAnimation(
      parent: widget.animation,
      curve: widget.scaleCurve,
      reverseCurve: widget.scaleReverseCurve,
    );
    _fadeCurved = CurvedAnimation(
      parent: widget.animation,
      curve: widget.fadeCurve,
      reverseCurve: widget.fadeReverseCurve,
    );
    _scaleAnimation = Tween<double>(
      begin: widget.beginScale,
      end: 1.0,
    ).animate(_scaleCurved);
  }

  void _disposeAnimations() {
    _scaleCurved.dispose();
    _fadeCurved.dispose();
  }

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  @override
  void didUpdateWidget(covariant _AnchoredPopTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.scaleCurve != widget.scaleCurve ||
        oldWidget.scaleReverseCurve != widget.scaleReverseCurve ||
        oldWidget.fadeCurve != widget.fadeCurve ||
        oldWidget.fadeReverseCurve != widget.fadeReverseCurve ||
        oldWidget.beginScale != widget.beginScale) {
      _disposeAnimations();
      _initAnimations();
    }
  }

  @override
  void dispose() {
    _disposeAnimations();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeCurved,
      child: ScaleTransition(
        alignment: widget.alignment,
        scale: _scaleAnimation,
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

/// Shows an anchored single-field text input dialog whose [TextEditingController]
/// is safely owned and disposed by dialog state when unmounted.
Future<void> showAnchoredTextPrompt({
  required BuildContext context,
  required String title,
  required String hint,
  String initialValue = '',
  String confirmLabel = 'Save',
  bool multiline = false,
  Color? cursorColor,
  Color? focusedBorderColor,
  required Color dialogBg,
  required Color textColor,
  required Color hintColor,
  required Color underlineColor,
  required ValueChanged<String> onConfirm,
  BuildContext? anchorContext,
  Alignment? alignment,
}) {
  return showAnchoredGeneralDialog<void>(
    context: context,
    anchorContext: anchorContext,
    alignment: alignment,
    builder: (_) => _AnchoredTextPromptDialog(
      title: title,
      hint: hint,
      initialValue: initialValue,
      confirmLabel: confirmLabel,
      multiline: multiline,
      cursorColor: cursorColor ?? textColor,
      focusedBorderColor: focusedBorderColor ?? textColor,
      dialogBg: dialogBg,
      textColor: textColor,
      hintColor: hintColor,
      underlineColor: underlineColor,
      onConfirm: onConfirm,
    ),
  );
}

class _AnchoredTextPromptDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String initialValue;
  final String confirmLabel;
  final bool multiline;
  final Color cursorColor;
  final Color focusedBorderColor;
  final Color dialogBg;
  final Color textColor;
  final Color hintColor;
  final Color underlineColor;
  final ValueChanged<String> onConfirm;

  const _AnchoredTextPromptDialog({
    required this.title,
    required this.hint,
    required this.initialValue,
    required this.confirmLabel,
    required this.multiline,
    required this.cursorColor,
    required this.focusedBorderColor,
    required this.dialogBg,
    required this.textColor,
    required this.hintColor,
    required this.underlineColor,
    required this.onConfirm,
  });

  @override
  State<_AnchoredTextPromptDialog> createState() =>
      _AnchoredTextPromptDialogState();
}

class _AnchoredTextPromptDialogState extends State<_AnchoredTextPromptDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: PopupStaggerItem(
        index: 0,
        child: Text(
          widget.title,
          style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold),
        ),
      ),
      content: PopupStaggerItem(
        index: 1,
        child: TextField(
          controller: _controller,
          style: TextStyle(color: widget.textColor),
          cursorColor: widget.cursorColor,
          autofocus: true,
          maxLines: widget.multiline ? null : 1,
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: TextStyle(color: widget.hintColor),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: widget.underlineColor),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: widget.focusedBorderColor),
            ),
          ),
        ),
      ),
      actions: [
        BouncingWidget(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              'Cancel',
              style: TextStyle(color: widget.hintColor, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        BouncingWidget(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            final String trimmed = _controller.text.trim();
            if (trimmed.isNotEmpty) {
              widget.onConfirm(trimmed);
            }
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              widget.confirmLabel,
              style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

/// Lightweight staggered fade + slide + micro-scale entrance for popup contents.
class PopupStaggerItem extends StatelessWidget {
  final int index;
  final Widget child;
  final Duration baseDuration;

  const PopupStaggerItem({
    super.key,
    this.index = 0,
    required this.child,
    this.baseDuration = const Duration(milliseconds: 260),
  });

  @override
  Widget build(BuildContext context) {
    final int extraMs = (index * 36).clamp(0, 220);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: baseDuration.inMilliseconds + extraMs),
      curve: Curves.easeOutCubic,
      builder: (context, t, builtChild) {
        final double dy = 10.0 * (1.0 - t);
        final double scale = 0.96 + (0.04 * t);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(
              scale: scale,
              child: builtChild,
            ),
          ),
        );
      },
      child: child,
    );
  }
}
