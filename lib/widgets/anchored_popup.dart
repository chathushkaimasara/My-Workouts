import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'bouncing_widget.dart';
import 'high_craft_transitions.dart';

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

/// Shows a dialog that pops & bounces lightly out from [anchorContext] (or [alignment]).
Future<T?> showAnchoredGeneralDialog<T>({
  required BuildContext context,
  BuildContext? anchorContext,
  Alignment? alignment,
  required Widget Function(BuildContext dialogContext) builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  Duration transitionDuration = const Duration(milliseconds: 250),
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
        beginScale: 0.78,
        scaleCurve: const Cubic(0.20, 1.12, 0.36, 1.0),
        scaleReverseCurve: Curves.easeInCubic,
        fadeCurve: Curves.easeOut,
        fadeReverseCurve: Curves.easeIn,
        child: child,
      );
    },
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
  );
}

/// Builds a crisp native-feeling horizontal slide [Route] with edge swipe-back
/// for full-screen navigation pushes, tuned to zero-jank GPU pacing.
Route<T> buildSlidePageRoute<T>({
  required WidgetBuilder builder,
}) {
  return _FastCupertinoPageRoute<T>(builder: builder);
}

class _FastCupertinoPageRoute<T> extends CupertinoPageRoute<T> {
  _FastCupertinoPageRoute({required super.builder});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  @override
  Color? get barrierColor => null;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      RepaintBoundary(child: child),
    );
  }
}

/// Builds a [PageRouteBuilder] that expands smoothly out from [anchorContext]
/// (or [alignment]) while culling the route underneath once settled (`opaque: true`).
Route<T> buildAnchoredPageRoute<T>({
  required WidgetBuilder builder,
  BuildContext? anchorContext,
  Alignment? alignment,
  double beginScale = 0.90,
  Duration transitionDuration = const Duration(milliseconds: 230),
  Duration reverseTransitionDuration = const Duration(milliseconds: 190),
}) {
  final Alignment resolvedAlignment =
      alignment ?? computeSourceAlignment(anchorContext);

  return PageRouteBuilder<T>(
    opaque: true,
    transitionDuration: transitionDuration,
    reverseTransitionDuration: reverseTransitionDuration,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return _AnchoredPopTransition(
        animation: animation,
        alignment: resolvedAlignment,
        beginScale: beginScale,
        scaleCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
        scaleReverseCurve: Curves.easeInCubic,
        fadeCurve: Curves.easeOut,
        fadeReverseCurve: Curves.easeInCubic,
        useFadeOnChild: true,
        showBackdropScrim: false,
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
  final bool useFadeOnChild;
  final bool showBackdropScrim;
  final Widget child;

  const _AnchoredPopTransition({
    required this.animation,
    required this.alignment,
    required this.beginScale,
    required this.scaleCurve,
    required this.scaleReverseCurve,
    required this.fadeCurve,
    required this.fadeReverseCurve,
    this.useFadeOnChild = true,
    this.showBackdropScrim = false,
    required this.child,
  });

  @override
  State<_AnchoredPopTransition> createState() => _AnchoredPopTransitionState();
}

class _AnchoredPopTransitionState extends State<_AnchoredPopTransition> {
  final GlobalKey _isolatedChildKey = GlobalKey();
  late CurvedAnimation _scaleCurved;
  late CurvedAnimation _fadeCurved;
  late Animation<double> _scaleAnimation;

  void _initAnimations() {
    _scaleCurved = CurvedAnimation(
      parent: widget.animation,
      curve: widget.scaleCurve,
      reverseCurve: widget.scaleReverseCurve,
    );
    // Complete fade quickly so GPU saveLayer exits early while scale settles.
    _fadeCurved = CurvedAnimation(
      parent: widget.animation,
      curve: Interval(
        0.0,
        widget.useFadeOnChild ? 0.38 : 0.75,
        curve: widget.fadeCurve,
      ),
      reverseCurve: widget.fadeReverseCurve,
    );
    _scaleAnimation = Tween<double>(
      begin: widget.beginScale,
      end: 1.0,
    ).animate(_scaleCurved);
    if (widget.useFadeOnChild) {
      widget.animation.addStatusListener(_handleStatus);
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (mounted) {
      setState(() {});
    }
  }

  void _disposeAnimations() {
    if (widget.useFadeOnChild) {
      widget.animation.removeStatusListener(_handleStatus);
    }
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
        oldWidget.beginScale != widget.beginScale ||
        oldWidget.useFadeOnChild != widget.useFadeOnChild) {
      if (oldWidget.useFadeOnChild) {
        oldWidget.animation.removeStatusListener(_handleStatus);
      }
      _scaleCurved.dispose();
      _fadeCurved.dispose();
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
    final Widget isolatedChild = RepaintBoundary(
      key: _isolatedChildKey,
      child: widget.child,
    );
    if (widget.useFadeOnChild &&
        widget.animation.status == AnimationStatus.completed) {
      return isolatedChild;
    }

    if (!widget.useFadeOnChild) {
      // Scale purely on the cached RepaintBoundary texture without wrapping the page
      // in an offscreen FadeTransition saveLayer.
      final Widget scaled = ScaleTransition(
        alignment: widget.alignment,
        scale: _scaleAnimation,
        child: isolatedChild,
      );
      if (!widget.showBackdropScrim) {
        return scaled;
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: FadeTransition(
              opacity: _fadeCurved,
              child: const ColoredBox(color: Color(0x52000000)),
            ),
          ),
          scaled,
        ],
      );
    }

    return FadeTransition(
      opacity: _fadeCurved,
      child: ScaleTransition(
        alignment: widget.alignment,
        scale: _scaleAnimation,
        child: isolatedChild,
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
  late final CraftErrorShakeController _shakeController;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue)
      ..selection = TextSelection.collapsed(offset: widget.initialValue.length);
    _shakeController = CraftErrorShakeController();
  }

  @override
  void dispose() {
    _shakeController.dispose();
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
        child: CraftErrorShake(
          controller: _shakeController,
          child: TextField(
            controller: _controller,
            style: TextStyle(color: widget.textColor),
            cursorColor: widget.cursorColor,
            autofocus: true,
            selectAllOnFocus: false,
            maxLines: widget.multiline ? null : 1,
            onChanged: (_) => _shakeController.clearError(),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: TextStyle(color: widget.hintColor),
              suffixIcon: widget.multiline
                  ? null
                  : CraftClearButton(
                      controller: _controller,
                      iconColor: widget.hintColor,
                      onCleared: _shakeController.clearError,
                    ),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: widget.underlineColor),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: widget.focusedBorderColor),
              ),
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
            final String trimmed = _controller.text.trim();
            if (trimmed.isEmpty) {
              _shakeController.shake('Please enter a value');
              return;
            }
            FocusManager.instance.primaryFocus?.unfocus();
            widget.onConfirm(trimmed);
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

/// Lightweight staggered slide + quick-fade micro-entrance for popup contents.
/// Strips its transition wrappers immediately once finished so settled dialogs
/// keep zero extra GPU saveLayers.
class PopupStaggerItem extends StatefulWidget {
  final int index;
  final Widget child;
  final Duration baseDuration;

  const PopupStaggerItem({
    super.key,
    this.index = 0,
    required this.child,
    this.baseDuration = const Duration(milliseconds: 210),
  });

  @override
  State<PopupStaggerItem> createState() => _PopupStaggerItemState();
}

class _PopupStaggerItemState extends State<PopupStaggerItem>
    with SingleTickerProviderStateMixin {
  final GlobalKey _childKey = GlobalKey();
  late final AnimationController _controller;
  late final CurvedAnimation _slideCurve;
  late final CurvedAnimation _fadeCurve;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    final int extraMs = (widget.index * 24).clamp(0, 120);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.baseDuration.inMilliseconds + extraMs),
    );
    _slideCurve = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.20, 1.08, 0.36, 1.0),
    );
    _fadeCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.36, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.10),
      end: Offset.zero,
    ).animate(_slideCurve);
    _scaleAnimation = Tween<double>(begin: 0.94, end: 1.0).animate(_slideCurve);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {});
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _slideCurve.dispose();
    _fadeCurve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget keyedChild = KeyedSubtree(
      key: _childKey,
      child: widget.child,
    );
    if (_controller.isCompleted) {
      return keyedChild;
    }
    return FadeTransition(
      opacity: _fadeCurve,
      child: SlideTransition(
        position: _slideAnimation,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: keyedChild,
        ),
      ),
    );
  }
}

/// Owns a [TextEditingController] inside a dialog route so disposal runs
/// strictly in [State.dispose] after exit animations complete rather than
/// prematurely when `Navigator.pop` resolves.
class CraftDialogTextController extends StatefulWidget {
  final String initialText;
  final Widget Function(BuildContext context, TextEditingController controller)
      builder;

  const CraftDialogTextController({
    super.key,
    this.initialText = '',
    required this.builder,
  });

  @override
  State<CraftDialogTextController> createState() =>
      _CraftDialogTextControllerState();
}

class _CraftDialogTextControllerState extends State<CraftDialogTextController> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
