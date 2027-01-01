import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/gemini_workout_agent.dart';
import '../state/workout_state.dart';
import '../widgets/ai_thinking_animation.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/flex_intro_overlay.dart';
import '../widgets/high_craft_transitions.dart';

/// Shows an explicit offline/data-usage warning before enabling the Gemini AI Workout Agent.
Future<bool> showAiEnableWarningDialog({
  required BuildContext context,
  required WorkoutState appState,
  BuildContext? anchorContext,
}) async {
  final bool isDark = appState.isDarkMode;
  final bool useMaterialYou = appState.useMaterialYou;
  final ColorScheme scheme = Theme.of(context).colorScheme;
  final bool isPremiumBlack =
      !useMaterialYou && appState.themePresetId == 'default_black';
  final Color dialogBg = isPremiumBlack
      ? (isDark ? const Color(0xFF141416) : Colors.white)
      : scheme.surfaceContainerHigh;
  final Color textColor = isPremiumBlack
      ? (isDark ? Colors.white : Colors.black)
      : scheme.onSurface;
  final Color subTextColor = isPremiumBlack
      ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
      : scheme.onSurfaceVariant;
  final Color accent =
      isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
  final Color onAccent =
      isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;

  final bool? accepted = await showAnchoredGeneralDialog<bool>(
    context: context,
    anchorContext: anchorContext,
    builder: (dlgCtx) => AlertDialog(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Enable AI Features?',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        'My Workouts is offline by default.\n\n'
        '• Enabling this feature uses mobile data or Wi-Fi.\n'
        '• Your prompt and current workout schedule are sent directly from your device to Google\'s Gemini API using your own API key.\n'
        '• Your API key stays strictly on this device and is never included in local or Google Drive backups.\n'
        '• You will review and confirm every change before anything is modified.',
        style: TextStyle(color: subTextColor, fontSize: 13.5, height: 1.45),
      ),
      actions: [
        BouncingWidget(
          onTap: () => Navigator.pop(dlgCtx, false),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text('Cancel', style: TextStyle(color: subTextColor)),
          ),
        ),
        BouncingWidget(
          onTap: () => Navigator.pop(dlgCtx, true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              'I Understand, Enable',
              style: TextStyle(
                color: onAccent,
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
              ),
            ),
          ),
        ),
      ],
    ),
  );
  return accepted == true;
}

/// Dialog for entering, obscuring, and clearing the user's Gemini API key locally.
Future<void> showGeminiApiKeyDialog({
  required BuildContext context,
  required WorkoutState appState,
  BuildContext? anchorContext,
  AiProvider provider = AiProvider.gemini,
}) {
  return showAnchoredGeneralDialog<void>(
    context: context,
    anchorContext: anchorContext,
    builder: (_) => _GeminiApiKeyDialogContent(
      appState: appState,
      provider: provider,
    ),
  );
}

class _GeminiApiKeyDialogContent extends StatefulWidget {
  final WorkoutState appState;
  final AiProvider provider;

  const _GeminiApiKeyDialogContent({
    required this.appState,
    required this.provider,
  });

  @override
  State<_GeminiApiKeyDialogContent> createState() =>
      _GeminiApiKeyDialogContentState();
}

class _GeminiApiKeyDialogContentState
    extends State<_GeminiApiKeyDialogContent> {
  late final TextEditingController _controller;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: GeminiWorkoutAgent.apiKeyFor(widget.appState, widget.provider),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color fieldBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
        : scheme.surfaceContainerHighest;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
        : scheme.onSurfaceVariant;
    final Color accent =
        isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
    final Color onAccent =
        isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;

    return AlertDialog(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        widget.provider.dialogTitle,
        style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Stored locally on this device only. Never exported in local or Google Drive backups.',
              style: TextStyle(color: subTextColor, fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              style: TextStyle(color: textColor, fontSize: 14),
              cursorColor: accent,
              decoration: InputDecoration(
                filled: true,
                fillColor: fieldBg,
                hintText: 'Paste ${widget.provider.keyHint} API key',
                hintStyle: TextStyle(color: subTextColor, fontSize: 13),
                prefixIcon: Icon(Icons.key_rounded, color: subTextColor, size: 18),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: subTextColor,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            BouncingWidget(
              onTap: () {
                Navigator.push(
                  context,
                  buildSlidePageRoute(
                    builder: (_) => AiApiKeyGuidePage(
                      appState: widget.appState,
                      initialProvider: widget.provider,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  'Need a key? View step-by-step guide →',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (GeminiWorkoutAgent.apiKeyFor(widget.appState, widget.provider).isNotEmpty)
          BouncingWidget(
            onTap: () {
              GeminiWorkoutAgent.clearApiKeyFor(widget.appState, widget.provider);
              final next = GeminiWorkoutAgent.effectiveModelFor(widget.appState);
              widget.appState.setGeminiModel(next.id);
              Navigator.pop(context);
              CraftToast.show(
                context,
                message: '${widget.provider.label} key cleared',
              );
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                'Clear',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        BouncingWidget(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text('Cancel', style: TextStyle(color: subTextColor)),
          ),
        ),
        BouncingWidget(
          onTap: () {
            final String trimmed = _controller.text.trim();
            GeminiWorkoutAgent.setApiKeyFor(
              widget.appState,
              widget.provider,
              trimmed,
            );
            final next = GeminiWorkoutAgent.effectiveModelFor(widget.appState);
            if (widget.appState.geminiModel != next.id) {
              widget.appState.setGeminiModel(next.id);
            }
            Navigator.pop(context);
            CraftToast.show(
              context,
              message: trimmed.isEmpty
                  ? '${widget.provider.label} key cleared'
                  : '${widget.provider.label} key saved on device',
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              'Save',
              style: TextStyle(color: onAccent, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

/// Minimal bottom-sheet picker displaying models for every configured provider.
Future<void> showGeminiModelPicker({
  required BuildContext context,
  required WorkoutState appState,
  bool visionMode = false,
}) {
  final bool isDark = appState.isDarkMode;
  final bool useMaterialYou = appState.useMaterialYou;
  final ColorScheme scheme = Theme.of(context).colorScheme;
  final bool isPremiumBlack =
      !useMaterialYou && appState.themePresetId == 'default_black';
  final Color sheetBg = isPremiumBlack
      ? (isDark ? const Color(0xFF141416) : Colors.white)
      : scheme.surfaceContainerHigh;
  final Color textColor = isPremiumBlack
      ? (isDark ? Colors.white : Colors.black)
      : scheme.onSurface;
  final Color subTextColor = isPremiumBlack
      ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
      : scheme.onSurfaceVariant;
  final Color hairlineColor = isPremiumBlack
      ? (isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.07))
      : scheme.outlineVariant.withValues(alpha: 0.45);
  final Color accent =
      isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
  final List<GeminiModelOption> available =
      GeminiWorkoutAgent.availableModelsFor(appState);
  final String currentId =
      GeminiWorkoutAgent.effectiveModelFor(appState).id;
  final bool multiProvider =
      available.map((m) => m.provider).toSet().length > 1;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: sheetBg,
    showDragHandle: true,
    sheetAnimationStyle: craftSheetAnimationStyle,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetCtx) {
      final double bottomPad = MediaQuery.paddingOf(sheetCtx).bottom;
      final double maxHeight = MediaQuery.sizeOf(sheetCtx).height * 0.68;
      AiProvider? lastProvider;
      final List<Widget> rows = [];
      for (int i = 0; i < available.length; i++) {
        final model = available[i];
        if (multiProvider && lastProvider != model.provider) {
          if (lastProvider != null) {
            rows.add(const SizedBox(height: 10));
          }
          rows.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Text(
                model.provider.label.toUpperCase(),
                style: TextStyle(
                  color: subTextColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                ),
              ),
            ),
          );
          lastProvider = model.provider;
        }
        final bool selected = model.id == currentId;
        final bool unsupportedForVision = visionMode && !model.supportsVision;
        rows.add(
          BouncingWidget(
            pressedScale: 0.98,
            releaseOvershoot: 1.0,
            onTap: () {
              HapticFeedback.selectionClick();
              appState.setGeminiModel(model.id);
              Navigator.pop(sheetCtx);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? textColor.withValues(alpha: 0.06)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                model.label,
                                style: TextStyle(
                                  color: unsupportedForVision
                                      ? subTextColor
                                      : textColor,
                                  fontSize: 15,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (!model.supportsVision) ...[
                              const SizedBox(width: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (visionMode
                                          ? Colors.amber
                                          : subTextColor)
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  visionMode ? 'No scan' : 'Text only',
                                  style: TextStyle(
                                    color: visionMode
                                        ? Colors.amber
                                        : subTextColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          model.subtitle,
                          style: TextStyle(
                            color: subTextColor,
                            fontSize: 12.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (selected)
                    Icon(Icons.check_rounded, color: accent, size: 20)
                  else
                    const SizedBox(width: 20),
                ],
              ),
            ),
          ),
        );
        if (i < available.length - 1 &&
            available[i + 1].provider == model.provider) {
          rows.add(
            Divider(height: 1, color: hairlineColor, indent: 14, endIndent: 14),
          );
        }
      }

      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                child: Row(
                  children: [
                    Text(
                      'Model',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${available.length} available',
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: rows,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Interactive AI Workout Agent screen: accepts natural-language requests,
/// calls Gemini directly from the device, and lets the user review/confirm
/// every proposed add/edit/delete action before changing saved workouts.
class AiWorkoutAgentPage extends StatefulWidget {
  final WorkoutState appState;
  final AiAgentMode mode;

  const AiWorkoutAgentPage({
    super.key,
    required this.appState,
    this.mode = AiAgentMode.workout,
  });

  @override
  State<AiWorkoutAgentPage> createState() => _AiWorkoutAgentPageState();
}

class _AiWorkoutAgentPageState extends State<AiWorkoutAgentPage> {
  final TextEditingController _promptController = TextEditingController();
  bool _isLoading = false;
  String? _statusMessage;
  bool _isError = false;
  List<AiWorkoutAction> _pendingActions = const [];
  bool _hasText = false;
  late bool _showFlexIntro;

  static const Map<AiAgentMode, List<(String label, String prompt)>> _examplesByMode = {
    AiAgentMode.workout: [
      ('3-day PPL split', 'Create a 3-day Push / Pull / Legs split'),
      ('Add Lateral Raises', 'Add 3×12 Lateral Raises to my Push day'),
      ('Schedule my week', 'Schedule my existing workout days across the week'),
      ('Bench Press 4×6', 'Update Bench Press to 4×6 at RPE 8'),
    ],
    AiAgentMode.running: [
      ('Set 5 km goal', 'Set my running target distance goal to 5 km'),
      ('Log 3 km run', 'Log a 3 km easy run taking 18 minutes'),
      ('Switch to miles', 'Switch my running units to miles'),
      ('5K training tips', 'Give me a simple 3-runs-a-week plan to improve my 5K pace'),
    ],
    AiAgentMode.nutrition: [
      ('600 kcal meal', 'Build a 600 kcal high-protein lunch using chicken, rice, and avocado'),
      ('Eggs & oats', 'Make a filling breakfast with 3 eggs, oats, and a banana'),
      ('Hit protein goal', 'Suggest a quick snack to hit my remaining protein target today'),
      ('Log 2 eggs', 'Log 2 whole eggs for breakfast'),
    ],
  };

  List<(String label, String prompt)> get _examplePrompts =>
      _examplesByMode[widget.mode] ?? _examplesByMode[AiAgentMode.workout]!;

  @override
  void initState() {
    super.initState();
    _promptController.addListener(_handleTextChanged);
    _showFlexIntro = !widget.appState.hasSeenFlexIntro;
    if (_showFlexIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.appState.markFlexIntroSeen();
        }
      });
    }
  }

  void _handleTextChanged() {
    final bool nonEmpty = _promptController.text.trim().isNotEmpty;
    if (nonEmpty != _hasText) {
      setState(() => _hasText = nonEmpty);
    }
  }

  @override
  void dispose() {
    _promptController.removeListener(_handleTextChanged);
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _submitPrompt([String? overrideText]) async {
    if (_isLoading) return;
    final String text = (overrideText ?? _promptController.text).trim();
    if (text.isEmpty) return;

    if (overrideText != null) {
      _promptController.text = overrideText;
      _promptController.selection =
          TextSelection.collapsed(offset: overrideText.length);
    }

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isLoading = true;
      _isError = false;
      _statusMessage = null;
      _pendingActions = const [];
    });

    final result = await GeminiWorkoutAgent.planChanges(
      appState: widget.appState,
      prompt: text,
      mode: widget.mode,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isError = !result.success;
      _statusMessage = result.message;
      _pendingActions = result.success ? result.actions : const [];
    });
  }

  void _applyPendingActions() {
    if (_pendingActions.isEmpty) return;
    final int count =
        GeminiWorkoutAgent.applyActions(widget.appState, _pendingActions);
    HapticFeedback.mediumImpact();
    setState(() {
      _pendingActions = const [];
      _isError = false;
      _statusMessage =
          'Applied $count change${count == 1 ? '' : 's'} to your schedule.';
      _promptController.clear();
    });
    CraftToast.show(
      context,
      message: 'Applied $count change${count == 1 ? '' : 's'}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final bool isPremiumBlack =
            !useMaterialYou && widget.appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack
            ? (isDark ? Colors.black : const Color(0xFFF6F6F8))
            : scheme.surface;
        final Color surfaceColor = isPremiumBlack
            ? (isDark ? const Color(0xFF141416) : Colors.white)
            : scheme.surfaceContainer;
        final Color subtleFill = isPremiumBlack
            ? (isDark ? const Color(0xFF161618) : const Color(0xFFECECF0))
            : scheme.surfaceContainerHighest.withValues(alpha: 0.7);
        final Color textColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.onSurface;
        final Color subTextColor = isPremiumBlack
            ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
            : scheme.onSurfaceVariant;
        final Color hairlineColor = isPremiumBlack
            ? (isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.07))
            : scheme.outlineVariant.withValues(alpha: 0.45);
        final Color accent = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.primary;
        final Color onAccent = isPremiumBlack
            ? (isDark ? Colors.black : Colors.white)
            : scheme.onPrimary;

        final bool hasKey = widget.appState.hasAnyAiApiKey;
        final bool canSend = hasKey && _hasText && !_isLoading;
        final bool showSuggestions =
            hasKey && !_isLoading && _pendingActions.isEmpty && _statusMessage == null;
        final bool showLoadingState =
            hasKey && _isLoading && _pendingActions.isEmpty && _statusMessage == null;
        final bool showEmptyState =
            hasKey && !_isLoading && _pendingActions.isEmpty && _statusMessage == null;
        final GeminiModelOption activeModel =
            GeminiWorkoutAgent.effectiveModelFor(widget.appState);
        final double topPad = MediaQuery.paddingOf(context).top;
        final double bottomPad = MediaQuery.paddingOf(context).bottom;

        return Scaffold(
          backgroundColor: bgColor,
          body: Stack(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                child: Column(
              children: [
                // Minimal header with interactive model picker
                Padding(
                  padding: EdgeInsets.fromLTRB(12, topPad + 8, 12, 8),
                  child: Row(
                    children: [
                      BouncingWidget(
                        onTap: () => Navigator.pop(context),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: textColor,
                            size: 19,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.mode.title,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 1),
                            BouncingWidget(
                              pressedScale: 0.94,
                              releaseOvershoot: 1.04,
                              onTap: () => showGeminiModelPicker(
                                context: context,
                                appState: widget.appState,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      activeModel.label,
                                      style: TextStyle(
                                        color: subTextColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: subTextColor,
                                      size: 15,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      BouncingWidget(
                        onTap: () => Navigator.push(
                          context,
                          buildSlidePageRoute(
                            builder: (_) =>
                                AiApiKeyGuidePage(appState: widget.appState),
                          ),
                        ),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.help_outline_rounded,
                            color: subTextColor,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Open canvas content above bottom dock
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: showEmptyState
                        ? Center(
                            key: const ValueKey('agent_empty'),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const FlexMascotView(width: 96),
                                  const SizedBox(height: 14),
                                  Text(
                                    widget.mode.emptyPrompt,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : showLoadingState
                            ? LayoutBuilder(
                                key: const ValueKey('agent_loading'),
                                builder: (context, constraints) {
                                  final double maxW = constraints.maxWidth - 12;
                                  final double maxH = constraints.maxHeight - 52;
                                  final double rawSide =
                                      maxW < maxH ? maxW : maxH;
                                  final double matrixSize =
                                      rawSide.clamp(180.0, 420.0);
                                  final FlexThinkingStyle flexStyle =
                                      switch (widget.mode) {
                                    AiAgentMode.workout =>
                                      FlexThinkingStyle.jump,
                                    AiAgentMode.running =>
                                      FlexThinkingStyle.run,
                                    AiAgentMode.nutrition =>
                                      FlexThinkingStyle.eat,
                                  };
                                  return Center(
                                    child: AiThinkingAnimation(
                                      glyphColor: accent,
                                      badgeColor: surfaceColor,
                                      badgeBorderColor: hairlineColor,
                                      iconColor: textColor,
                                      maxGlyphOpacity: isDark ? 0.38 : 0.28,
                                      size: matrixSize,
                                      badgeSize: 72,
                                      gridCount: 21,
                                      useFlexMascot: true,
                                      flexStyle: flexStyle,
                                      label: 'Thinking...',
                                      labelColor: subTextColor,
                                      labelGap: 6,
                                    ),
                                  );
                                },
                              )
                            : SingleChildScrollView(
                                key: const ValueKey('agent_content'),
                                physics: const BouncingScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(20, 14, 20, 16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (!hasKey)
                                      Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 16),
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: surfaceColor,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: hairlineColor,
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.key_rounded,
                                              color: subTextColor,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                'Add a Gemini API key to get started',
                                                style: TextStyle(
                                                  color: textColor,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            BouncingWidget(
                                              onTap: () =>
                                                  showGeminiApiKeyDialog(
                                                context: context,
                                                appState: widget.appState,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 13,
                                                  vertical: 7,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: accent,
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                                child: Text(
                                                  'Add',
                                                  style: TextStyle(
                                                    color: onAccent,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                    if (_statusMessage != null) ...[
                                if (_isError)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Padding(
                                          padding: EdgeInsets.only(top: 1),
                                          child: Icon(
                                            Icons.error_outline_rounded,
                                            color: Colors.redAccent,
                                            size: 17,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            _statusMessage!,
                                            style: const TextStyle(
                                              color: Colors.redAccent,
                                              fontSize: 13.5,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                        if (canSend) ...[
                                          const SizedBox(width: 8),
                                          BouncingWidget(
                                            onTap: () => _submitPrompt(),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              child: Text(
                                                'Retry',
                                                style: TextStyle(
                                                  color: textColor,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  )
                                else
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: Text(
                                      _statusMessage!,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 15,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                              ],

                              if (_pendingActions.isNotEmpty) ...[
                                const SizedBox(height: 22),
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 2,
                                    bottom: 10,
                                  ),
                                  child: Text(
                                    '${_pendingActions.length} PROPOSED CHANGE${_pendingActions.length == 1 ? '' : 'S'}',
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: surfaceColor,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: hairlineColor,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      for (int i = 0;
                                          i < _pendingActions.length;
                                          i++) ...[
                                        _ActionPreviewTile(
                                          action: _pendingActions[i],
                                          textColor: textColor,
                                          subTextColor: subTextColor,
                                        ),
                                        if (i < _pendingActions.length - 1)
                                          Divider(
                                            height: 1,
                                            color: hairlineColor,
                                            indent: 36,
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                  ),
                ),

                // Bottom-anchored dock: suggestions or Apply/Discard directly above composer
                Container(
                  color: bgColor,
                  padding: EdgeInsets.only(bottom: bottomPad + 12, top: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_pendingActions.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                          child: Row(
                            children: [
                              BouncingWidget(
                                onTap: () =>
                                    setState(() => _pendingActions = const []),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  child: Text(
                                    'Discard',
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: BouncingWidget(
                                  onTap: _applyPendingActions,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'Apply ${_pendingActions.length} Change${_pendingActions.length == 1 ? '' : 's'}',
                                        style: TextStyle(
                                          color: onAccent,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.bottomCenter,
                        child: showSuggestions
                            ? Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 6,
                                  ),
                                  child: Row(
                                    children: [
                                      for (int i = 0;
                                          i < _examplePrompts.length;
                                          i++) ...[
                                        BouncingWidget(
                                          onTap: () {
                                            final prompt =
                                                _examplePrompts[i].$2;
                                            _promptController.text = prompt;
                                            _promptController.selection =
                                                TextSelection.collapsed(
                                              offset: prompt.length,
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 13,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color: hairlineColor,
                                                width: 0.9,
                                              ),
                                            ),
                                            child: Text(
                                              _examplePrompts[i].$1,
                                              style: TextStyle(
                                                color: subTextColor,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (i < _examplePrompts.length - 1)
                                          const SizedBox(width: 8),
                                      ],
                                    ],
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),

                      // Minimalist inline prompt composer at the bottom
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                        decoration: BoxDecoration(
                          color: subtleFill,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _promptController,
                                enabled: hasKey && !_isLoading,
                                minLines: 1,
                                maxLines: 5,
                                maxLength: 2000,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) {
                                  if (canSend) _submitPrompt();
                                },
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 15,
                                  height: 1.38,
                                ),
                                cursorColor: accent,
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  counterText: '',
                                  hintText: widget.mode.hintText,
                                  hintStyle: TextStyle(
                                    color: subTextColor,
                                    fontSize: 15,
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            BouncingWidget(
                              onTap: canSend ? () => _submitPrompt() : null,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: canSend
                                      ? accent
                                      : (_isLoading
                                          ? accent.withValues(alpha: 0.9)
                                          : textColor.withValues(alpha: 0.12)),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: _isLoading
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: onAccent,
                                          ),
                                        )
                                      : Icon(
                                          Icons.arrow_upward_rounded,
                                          color: canSend
                                              ? onAccent
                                              : subTextColor,
                                          size: 19,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
              if (_showFlexIntro)
                Positioned.fill(
                  child: FlexIntroOverlay(
                    userName: widget.appState.userName,
                    isDark: isDark,
                    isPremiumBlack: isPremiumBlack,
                    accentColor: accent,
                    onAccentColor: onAccent,
                    onDismiss: () {
                      widget.appState.markFlexIntroSeen();
                      if (mounted) {
                        setState(() => _showFlexIntro = false);
                      }
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionPreviewTile extends StatelessWidget {
  final AiWorkoutAction action;
  final Color textColor;
  final Color subTextColor;

  const _ActionPreviewTile({
    required this.action,
    required this.textColor,
    required this.subTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final Color dotColor = action.isDestructive
        ? Colors.redAccent
        : (action.type == AiWorkoutActionType.addDay ||
                action.type == AiWorkoutActionType.addWorkout
            ? const Color(0xFF22C55E)
            : const Color(0xFF3B82F6));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  action.title,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                if (action.subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    action.subtitle!,
                    style: TextStyle(
                      color: subTextColor,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Step-by-step guide teaching users how to obtain and manage a Gemini API key safely.
class AiSettingsPage extends StatelessWidget {
  final WorkoutState appState;

  const AiSettingsPage({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final bool isDark = appState.isDarkMode;
        final bool useMaterialYou = appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final bool isPremiumBlack =
            !useMaterialYou && appState.themePresetId == 'default_black';
        final Color bgColor = isPremiumBlack
            ? (isDark ? Colors.black : const Color(0xFFF2F2F7))
            : scheme.surface;
        final Color cardColor = isPremiumBlack
            ? (isDark ? const Color(0xFF1C1C1E) : Colors.white)
            : scheme.surfaceContainer;
        final Color textColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.onSurface;
        final Color subTextColor = isPremiumBlack
            ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
            : scheme.onSurfaceVariant;
        final Color dividerColor = isPremiumBlack
            ? (isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.07))
            : scheme.outlineVariant.withValues(alpha: 0.4);
        final double topPad = MediaQuery.paddingOf(context).top;
        final double bottomPad = MediaQuery.paddingOf(context).bottom;

        return Scaffold(
          backgroundColor: bgColor,
          body: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 12),
                child: Row(
                  children: [
                    BouncingWidget(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: cardColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: textColor,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'AI Settings',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16, 6, 16, bottomPad + 24),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                      child: Text(
                        'API KEYS',
                        style: TextStyle(
                          color: subTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          for (int i = 0; i < AiProvider.values.length; i++) ...[
                            Builder(
                              builder: (rowCtx) {
                                final provider = AiProvider.values[i];
                                final bool hasKey = GeminiWorkoutAgent
                                        .apiKeyFor(appState, provider)
                                    .isNotEmpty;
                                return BouncingWidget(
                                  key: Key('ai_settings_key_${provider.id}'),
                                  onTap: () => showGeminiApiKeyDialog(
                                    context: context,
                                    appState: appState,
                                    anchorContext: rowCtx,
                                    provider: provider,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.key_rounded,
                                          color: textColor,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text(
                                            provider.label,
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          hasKey ? 'Configured' : 'Add key',
                                          style: TextStyle(
                                            color: hasKey
                                                ? const Color(0xFF22C55E)
                                                : subTextColor,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.arrow_forward_ios,
                                          color: subTextColor,
                                          size: 14,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (i < AiProvider.values.length - 1)
                              Divider(
                                height: 1,
                                color: dividerColor,
                                indent: 52,
                              ),
                          ],
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 22),
                      child: Text(
                        'Stored on this device only. Never included in local or Google Drive backups.',
                        style: TextStyle(
                          color: subTextColor,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                      child: Text(
                        'MODEL & GUIDE',
                        style: TextStyle(
                          color: subTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          BouncingWidget(
                            key: const Key('ai_settings_model_row'),
                            onTap: () => showGeminiModelPicker(
                              context: context,
                              appState: appState,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.memory_rounded,
                                    color: textColor,
                                    size: 21,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      'Active Model',
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    GeminiWorkoutAgent.effectiveModelFor(appState)
                                        .label,
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.unfold_more_rounded,
                                    color: subTextColor,
                                    size: 16,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Divider(
                            height: 1,
                            color: dividerColor,
                            indent: 52,
                          ),
                          BouncingWidget(
                            key: const Key('ai_settings_guide_row'),
                            onTap: () => Navigator.push(
                              context,
                              buildSlidePageRoute(
                                builder: (_) =>
                                    AiApiKeyGuidePage(appState: appState),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.menu_book_outlined,
                                    color: textColor,
                                    size: 21,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      'How to Get API Keys',
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.arrow_forward_ios,
                                    color: subTextColor,
                                    size: 14,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AiApiKeyGuidePage extends StatefulWidget {
  final WorkoutState appState;
  final AiProvider initialProvider;

  const AiApiKeyGuidePage({
    super.key,
    required this.appState,
    this.initialProvider = AiProvider.gemini,
  });

  @override
  State<AiApiKeyGuidePage> createState() => _AiApiKeyGuidePageState();
}

class _AiApiKeyGuidePageState extends State<AiApiKeyGuidePage> {
  late AiProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = widget.initialProvider;
  }

  Future<void> _openPortal() async {
    try {
      final Uri? uri = Uri.tryParse(_provider.portalUrl);
      if (uri == null || uri.scheme != 'https' || !uri.hasAuthority) return;
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (kDebugMode) debugPrint('Could not open provider portal');
    }
  }

  List<(String, String)> _stepsFor(AiProvider provider) => switch (provider) {
        AiProvider.gemini => const [
            ('1. Open Google AI Studio', 'Visit aistudio.google.com/apikey in your browser.'),
            ('2. Sign in with Google', 'Use any Google account for your personal key.'),
            ('3. Create an API key', 'Tap "Create API key" and choose or create a project.'),
            ('4. Paste in Settings', 'Copy the key ("AIza...") into Settings → AI Features → Gemini.'),
          ],
        AiProvider.openai => const [
            ('1. Open OpenAI Platform', 'Visit platform.openai.com/api-keys in your browser.'),
            ('2. Sign in & set up billing', 'OpenAI API keys require an active API billing balance.'),
            ('3. Create a secret key', 'Tap "Create new secret key" and copy it immediately.'),
            ('4. Paste in Settings', 'Paste the key ("sk-...") into Settings → AI Features → ChatGPT.'),
          ],
        AiProvider.claude => const [
            ('1. Open Anthropic Console', 'Visit console.anthropic.com/settings/keys in your browser.'),
            ('2. Sign in & check credits', 'Ensure your workspace has API credits available.'),
            ('3. Create an API key', 'Click "Create Key", name it, and copy it.'),
            ('4. Paste in Settings', 'Paste the key ("sk-ant-...") into Settings → AI Features → Claude.'),
          ],
        AiProvider.deepseek => const [
            ('1. Open DeepSeek Platform', 'Visit platform.deepseek.com/api_keys in your browser.'),
            ('2. Sign in & top up', 'Ensure your account has API balance.'),
            ('3. Create an API key', 'Tap "Create new API key" and copy it.'),
            ('4. Paste in Settings', 'Paste the key ("sk-...") into Settings → AI Features → DeepSeek. Note: DeepSeek V4 Pro is text-only; use V4.1 Flash for food scanning.'),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color bgColor = isPremiumBlack
        ? (isDark ? Colors.black : const Color(0xFFF2F2F7))
        : scheme.surface;
    final Color cardColor = isPremiumBlack
        ? (isDark ? const Color(0xFF1C1C1E) : Colors.white)
        : scheme.surfaceContainer;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
        : scheme.onSurfaceVariant;
    final Color accent =
        isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
    final Color onAccent =
        isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;
    final double topPad = MediaQuery.paddingOf(context).top;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;
    final steps = _stepsFor(_provider);

    return Scaffold(
      backgroundColor: bgColor,
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 12),
            child: Row(
              children: [
                BouncingWidget(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cardColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: textColor,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'How to Get API Keys',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: AiProvider.values.map((p) {
                  final bool selected = p == _provider;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: BouncingWidget(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _provider = p);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? accent : cardColor,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          p.label,
                          style: TextStyle(
                            color: selected ? onAccent : textColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad + 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int i = 0; i < steps.length; i++) ...[
                          Text(
                            steps[i].$1,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            steps[i].$2,
                            style: TextStyle(
                              color: subTextColor,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                          if (i < steps.length - 1) const SizedBox(height: 16),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          'Privacy & backup safety',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'All API keys stay strictly on this device and are never included in local JSON exports or Google Drive backups.',
                          style: TextStyle(
                            color: subTextColor,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  BouncingWidget(
                    onTap: _openPortal,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.open_in_new_rounded,
                              color: onAccent, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Open ${_provider.label} Portal',
                            style: TextStyle(
                              color: onAccent,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Models appear automatically in the model picker once you add that provider\'s API key. Sending prompts uses internet data.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: subTextColor, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
