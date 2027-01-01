import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../data/gemini_workout_agent.dart';
import '../models/nutrition_models.dart';
import '../state/workout_state.dart';
import '../widgets/ai_thinking_animation.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/high_craft_transitions.dart';
import 'ai_workout_agent_sheet.dart';

/// AI-powered Food Calorie Scanner inspired by modern minimalist vision scanners:
/// 1. Capture a photo or pick from Gallery with corner scanner brackets.
/// 2. View floating ingredient calorie pills overlaid on the meal photo.
/// 3. Adjust servings, meal type, or tap any 2x2 macro card to fine-tune.
/// 4. Use "Fix Results" to send corrections back to Gemini, or "Done" to log.
class FoodScannerPage extends StatefulWidget {
  final WorkoutState appState;
  final DateTime? targetDate;
  final MealCategory? initialMeal;

  const FoodScannerPage({
    super.key,
    required this.appState,
    this.targetDate,
    this.initialMeal,
  });

  @override
  State<FoodScannerPage> createState() => _FoodScannerPageState();
}

class _FoodScannerPageState extends State<FoodScannerPage> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  bool _isAnalyzing = false;
  String? _errorMessage;
  FoodScanResult? _result;

  late MealCategory _meal;
  int _servings = 1;
  int _detectedServings = 1;
  String _servingUnit = '';
  String _mealName = '';
  double _baseCalories = 0;
  double _baseProtein = 0;
  double _baseCarbs = 0;
  double _baseFat = 0;

  @override
  void initState() {
    super.initState();
    _meal = widget.initialMeal ?? _inferMealFromClock();
  }

  MealCategory _inferMealFromClock() {
    final hour = DateTime.now().hour;
    if (hour < 11) return MealCategory.breakfast;
    if (hour < 16) return MealCategory.lunch;
    if (hour < 21) return MealCategory.dinner;
    return MealCategory.snack;
  }

  void _applyScanResult(FoodScanResult res) {
    _result = res;
    _mealName = res.name;
    _meal = widget.initialMeal ?? res.suggestedMeal;
    _detectedServings = res.servings.clamp(1, 50);
    _servings = _detectedServings;
    _servingUnit = res.servingUnit.trim();
    _baseCalories = res.calories / _detectedServings;
    _baseProtein = res.protein / _detectedServings;
    _baseCarbs = res.carbs / _detectedServings;
    _baseFat = res.fat / _detectedServings;
  }

  Future<void> _pickAndScan(ImageSource source) async {
    if (_isAnalyzing) return;
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file == null || !mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _isAnalyzing = true;
        _errorMessage = null;
        _result = null;
      });
      await _runAnalysis(bytes);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _errorMessage = 'Could not access camera or gallery.';
      });
    }
  }

  Future<void> _runAnalysis(
    Uint8List bytes, {
    String? correctionPrompt,
  }) async {
    final resp = await GeminiWorkoutAgent.analyzeFoodPhoto(
      appState: widget.appState,
      imageBytes: bytes,
      correctionPrompt: correctionPrompt,
      previousResult: _result,
    );
    if (!mounted) return;
    if (resp.success && resp.result != null) {
      HapticFeedback.lightImpact();
      setState(() {
        _isAnalyzing = false;
        _errorMessage = null;
        _applyScanResult(resp.result!);
      });
    } else {
      setState(() {
        _isAnalyzing = false;
        _errorMessage = resp.message;
      });
    }
  }

  void _cycleMeal() {
    HapticFeedback.selectionClick();
    final idx = MealCategory.values.indexOf(_meal);
    setState(() {
      _meal = MealCategory.values[(idx + 1) % MealCategory.values.length];
    });
  }

  void _editMacro({
    required String title,
    required String initialValue,
    required String suffix,
    required void Function(double val) onSave,
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog<void>(
      context: context,
      anchorContext: anchorContext,
      builder: (dlgCtx) => CraftDialogTextController(
        initialText: initialValue,
        builder: (ctrlCtx, controller) => AlertDialog(
        title: Text('Edit $title'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: suffix),
        ),
        actions: [
          BouncingWidget(
            pressedScale: 0.94,
            onTap: () => Navigator.pop(dlgCtx),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Cancel', style: TextStyle(fontWeight: FontWeight.w500)),
            ),
          ),
          BouncingWidget(
            pressedScale: 0.94,
            onTap: () {
              final v = double.tryParse(controller.text.trim());
              if (v != null && v.isFinite && v >= 0) {
                setState(() => onSave(v));
              }
              Navigator.pop(dlgCtx);
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _openFixResultsDialog({BuildContext? anchorContext}) {
    if (_imageBytes == null) return;
    showAnchoredGeneralDialog<void>(
      context: context,
      anchorContext: anchorContext,
      builder: (dlgCtx) => CraftDialogTextController(
        builder: (ctrlCtx, controller) => AlertDialog(
        title: const Text('Fix Results'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'e.g., "Half portion", "turkey bacon instead of pork"',
          ),
        ),
        actions: [
          BouncingWidget(
            pressedScale: 0.94,
            onTap: () => Navigator.pop(dlgCtx),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Cancel', style: TextStyle(fontWeight: FontWeight.w500)),
            ),
          ),
          BouncingWidget(
            pressedScale: 0.94,
            onTap: () {
              final text = controller.text.trim();
              Navigator.pop(dlgCtx);
              if (text.isEmpty || _imageBytes == null) return;
              setState(() {
                _isAnalyzing = true;
                _errorMessage = null;
              });
              _runAnalysis(_imageBytes!, correctionPrompt: text);
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Update', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _saveMealAndClose() {
    final DateTime date = widget.targetDate ?? DateTime.now();
    final int totalCalories = (_baseCalories * _servings).round();
    final double totalP = _baseProtein * _servings;
    final double totalC = _baseCarbs * _servings;
    final double totalF = _baseFat * _servings;

    widget.appState.addFoodLog(
      FoodLogEntry(
        id: 'fl_scan_${DateTime.now().microsecondsSinceEpoch}',
        dateKey: CalorieCalculator.dateKey(date),
        meal: _meal,
        name: _mealName.isNotEmpty ? _mealName : 'Scanned Meal',
        servingLabel: _servingUnit.isNotEmpty ? _servingUnit : 'scanned plate',
        servings: _servings.toDouble(),
        calories: totalCalories,
        protein: totalP,
        carbs: totalC,
        fat: totalF,
        loggedAt: DateTime.now(),
      ),
    );
    HapticFeedback.mediumImpact();
    CraftToast.show(context, message: 'Logged to ${_meal.label}');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bool hasResult = _result != null && _imageBytes != null;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey('food_scan_view_$hasResult'),
        child: hasResult ? _buildResultView(context) : _buildScannerView(context),
      ),
    );
  }

  Widget _buildScannerView(BuildContext context) {
    final double topPad = MediaQuery.paddingOf(context).top;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;

    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final activeModel =
            GeminiWorkoutAgent.effectiveModelFor(widget.appState);
        final bool visionSupported = activeModel.supportsVision;

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (_imageBytes != null)
                Image.memory(_imageBytes!, fit: BoxFit.cover)
              else
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF141416), Color(0xFF060608)],
                    ),
                  ),
                ),
              if (_imageBytes != null)
                Container(color: Colors.black.withValues(alpha: 0.35)),

              // Top header
              Positioned(
                top: topPad + 10,
                left: 14,
                right: 14,
                child: Row(
                  children: [
                    BouncingWidget(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Scanner',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    BouncingWidget(
                      onTap: () => showGeminiModelPicker(
                        context: context,
                        appState: widget.appState,
                        visionMode: true,
                      ),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.more_horiz_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Viewfinder brackets
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 70),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 248,
                        height: 248,
                        child: CustomPaint(
                          painter: _ScannerBracketPainter(),
                          child: Center(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              child: _isAnalyzing
                                  ? AiThinkingAnimation(
                                      key: const ValueKey('scanner_analyzing'),
                                      size: 236,
                                      badgeSize: 44,
                                      gridCount: 15,
                                      glyphColor: Colors.white,
                                      maxGlyphOpacity: 0.56,
                                      badgeColor:
                                          Colors.black.withValues(alpha: 0.56),
                                      badgeBorderColor:
                                          Colors.white.withValues(alpha: 0.24),
                                      iconColor: Colors.white,
                                      icon: Icons.center_focus_strong_rounded,
                                    )
                                  : (!visionSupported
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 18),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.visibility_off_outlined,
                                              color: Colors.amber,
                                              size: 34,
                                            ),
                                            const SizedBox(height: 10),
                                            const Text(
                                              'Not supported for scan',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${activeModel.label} is text-only.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.65),
                                                fontSize: 12,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            BouncingWidget(
                                              key: const Key(
                                                  'scanner_switch_model_btn'),
                                              onTap: () =>
                                                  showGeminiModelPicker(
                                                context: context,
                                                appState: widget.appState,
                                                visionMode: true,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 7,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.amber,
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                ),
                                                child: const Text(
                                                  'Switch Model',
                                                  style: TextStyle(
                                                    color: Colors.black,
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : (_imageBytes == null
                                        ? Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.restaurant_menu_rounded,
                                                color: Colors.white
                                                    .withValues(alpha: 0.45),
                                                size: 38,
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                'Frame your meal',
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.72),
                                                  fontSize: 14,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                activeModel.label,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.45),
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          )
                                        : const SizedBox.shrink())),
                            ),
                          ),
                        ),
                      ),
                      if (_isAnalyzing) ...[
                        const SizedBox(height: 14),
                        const Text(
                          'Analyzing meal...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 18),
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 28),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Bottom controls matching reference scanner aesthetic
              Positioned(
                left: 0,
                right: 0,
                bottom: bottomPad + 22,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          BouncingWidget(
                            onTap: visionSupported
                                ? () => _pickAndScan(ImageSource.camera)
                                : () => showGeminiModelPicker(
                                      context: context,
                                      appState: widget.appState,
                                      visionMode: true,
                                    ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: visionSupported
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.center_focus_strong_rounded,
                                    color: Colors.black,
                                    size: 17,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Scan food',
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          BouncingWidget(
                            key: const Key('scanner_gallery_btn'),
                            onTap: visionSupported
                                ? () => _pickAndScan(ImageSource.gallery)
                                : () => showGeminiModelPicker(
                                      context: context,
                                      appState: widget.appState,
                                      visionMode: true,
                                    ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              child: Icon(
                                Icons.photo_library_outlined,
                                color: visionSupported
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.35),
                                size: 19,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    BouncingWidget(
                      key: const Key('scanner_shutter_btn'),
                      onTap: visionSupported
                          ? () => _pickAndScan(ImageSource.camera)
                          : () => showGeminiModelPicker(
                                context: context,
                                appState: widget.appState,
                                visionMode: true,
                              ),
                      child: Opacity(
                        opacity: visionSupported ? 1.0 : 0.35,
                        child: Container(
                          width: 68,
                          height: 68,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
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

  Widget _buildResultView(BuildContext context) {
    final FoodScanResult res = _result!;
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';

    final Color sheetBg = isPremiumBlack
        ? (isDark ? const Color(0xFF121214) : Colors.white)
        : scheme.surface;
    final Color tileBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1C1C1F) : const Color(0xFFF6F6F8))
        : scheme.surfaceContainer;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
        : scheme.onSurfaceVariant;
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onAccent = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;

    final double topPad = MediaQuery.paddingOf(context).top;
    final double bottomPad = MediaQuery.paddingOf(context).bottom;
    final double screenH = MediaQuery.sizeOf(context).height;
    final double photoH = (screenH * 0.40).clamp(240.0, 360.0);

    final int kcal = (_baseCalories * _servings).round();
    final int p = (_baseProtein * _servings).round();
    final int c = (_baseCarbs * _servings).round();
    final int f = (_baseFat * _servings).round();
    final Color scoreColor = res.healthScore >= 7
        ? const Color(0xFF22C55E)
        : (res.healthScore >= 4
            ? const Color(0xFFF59E0B)
            : const Color(0xFFEF4444));

    return Scaffold(
      backgroundColor: sheetBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Top meal photo with floating frosted ingredient pills
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: photoH + 28,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(_imageBytes!, fit: BoxFit.cover),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.45),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.25),
                          ],
                        ),
                      ),
                    ),
                    // Floating ingredient calorie callouts (scaled relative to detected count)
                    for (int i = 0; i < res.items.length; i++)
                      Builder(
                        builder: (_) {
                          final item = res.items[i];
                          final double scaledItemKcal =
                              (item.calories / _detectedServings) * _servings;
                          return Positioned(
                            left: (item.x * constraints.maxWidth - 46)
                                .clamp(12.0, constraints.maxWidth - 118.0),
                            top: (item.y * (photoH - topPad) + topPad)
                                .clamp(topPad + 54.0, photoH - 58.0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.16),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${scaledItemKcal.round()}',
                                    style: const TextStyle(
                                      color: Colors.black87,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                    if (_isAnalyzing)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.54),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 16,
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final double maxSide = constraints.maxWidth <
                                      constraints.maxHeight - 40
                                  ? constraints.maxWidth
                                  : constraints.maxHeight - 40;
                              final double matrixSize =
                                  maxSide.clamp(160.0, 340.0);
                              return FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AiThinkingAnimation(
                                  size: matrixSize,
                                  badgeSize: 64,
                                  gridCount: 17,
                                  glyphColor: Colors.white,
                                  maxGlyphOpacity: 0.58,
                                  badgeColor:
                                      Colors.black.withValues(alpha: 0.58),
                                  badgeBorderColor:
                                      Colors.white.withValues(alpha: 0.24),
                                  iconColor: Colors.white,
                                  useFlexMascot: true,
                                  flexStyle: FlexThinkingStyle.eat,
                                  label: 'Updating results...',
                                  labelColor: Colors.white,
                                  labelGap: 8,
                                  labelFontSize: 13.5,
                                  labelFontWeight: FontWeight.w600,
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                    // Overlay header
                    Positioned(
                      top: topPad + 10,
                      left: 14,
                      right: 14,
                      child: Row(
                        children: [
                          BouncingWidget(
                            onTap: () => setState(() => _result = null),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.42),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'Nutrition',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          BouncingWidget(
                            onTap: () => _pickAndScan(ImageSource.gallery),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.42),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.photo_library_outlined,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Rounded bottom nutrition result card
          Positioned(
            top: photoH,
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    BouncingWidget(
                                      pressedScale: 0.95,
                                      releaseOvershoot: 1.0,
                                      onTap: _cycleMeal,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tileBg,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          _meal.label,
                                          style: TextStyle(
                                            color: subTextColor,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _mealName,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 21,
                                        fontWeight: FontWeight.bold,
                                        height: 1.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Servings stepper
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: textColor.withValues(alpha: 0.14),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        BouncingWidget(
                                          pressedScale: 0.86,
                                          onTap: () {
                                            if (_servings > 1) {
                                              HapticFeedback.selectionClick();
                                              setState(() => _servings--);
                                            }
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Icon(
                                              Icons.remove_rounded,
                                              color: textColor,
                                              size: 18,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '$_servings',
                                          key: const Key('scanner_servings_count'),
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        BouncingWidget(
                                          pressedScale: 0.86,
                                          onTap: () {
                                            if (_servings < 50) {
                                              HapticFeedback.selectionClick();
                                              setState(() => _servings++);
                                            }
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Icon(
                                              Icons.add_rounded,
                                              color: textColor,
                                              size: 18,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_servingUnit.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: Text(
                                        _servings == 1
                                            ? _servingUnit
                                            : (_servingUnit.endsWith('s')
                                                ? _servingUnit
                                                : '${_servingUnit}s'),
                                        style: TextStyle(
                                          color: subTextColor,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // 2x2 macro grid cards
                          Row(
                            children: [
                              Expanded(
                                child: _MacroResultTile(
                                  icon: Icons.local_fire_department_rounded,
                                  iconColor: textColor,
                                  label: 'Calories',
                                  value: '$kcal',
                                  tileBg: tileBg,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                  onTap: (ctx) => _editMacro(
                                    title: 'Calories',
                                    initialValue: _baseCalories.round().toString(),
                                    suffix: 'kcal',
                                    onSave: (v) =>
                                        _baseCalories = v.clamp(0, 10000),
                                    anchorContext: ctx,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MacroResultTile(
                                  icon: Icons.grain_rounded,
                                  iconColor: const Color(0xFFD97706),
                                  label: 'Carbs',
                                  value: '${c}g',
                                  tileBg: tileBg,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                  onTap: (ctx) => _editMacro(
                                    title: 'Carbs',
                                    initialValue:
                                        _baseCarbs.toStringAsFixed(0),
                                    suffix: 'g',
                                    onSave: (v) => _baseCarbs = v.clamp(0, 1000),
                                    anchorContext: ctx,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _MacroResultTile(
                                  icon: Icons.fitness_center_rounded,
                                  iconColor: const Color(0xFFEF4444),
                                  label: 'Protein',
                                  value: '${p}g',
                                  tileBg: tileBg,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                  onTap: (ctx) => _editMacro(
                                    title: 'Protein',
                                    initialValue:
                                        _baseProtein.toStringAsFixed(0),
                                    suffix: 'g',
                                    onSave: (v) =>
                                        _baseProtein = v.clamp(0, 500),
                                    anchorContext: ctx,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MacroResultTile(
                                  icon: Icons.water_drop_rounded,
                                  iconColor: const Color(0xFF3B82F6),
                                  label: 'Fats',
                                  value: '${f}g',
                                  tileBg: tileBg,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                  onTap: (ctx) => _editMacro(
                                    title: 'Fats',
                                    initialValue: _baseFat.toStringAsFixed(0),
                                    suffix: 'g',
                                    onSave: (v) => _baseFat = v.clamp(0, 500),
                                    anchorContext: ctx,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Health score bar
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: tileBg,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.favorite_rounded,
                                  color: scoreColor,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'Health score',
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            '${res.healthScore}/10',
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 7),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: res.healthScore / 10.0,
                                          minHeight: 6,
                                          backgroundColor: textColor
                                              .withValues(alpha: 0.08),
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            scoreColor,
                                          ),
                                        ),
                                      ),
                                      if (res.healthNote.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          res.healthNote,
                                          style: TextStyle(
                                            color: subTextColor,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Sticky Fix Results + Done buttons
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, 8, 20, bottomPad + 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Builder(
                            builder: (fixCtx) => BouncingWidget(
                              onTap: _isAnalyzing
                                  ? null
                                  : () => _openFixResultsDialog(anchorContext: fixCtx),
                              child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: textColor.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: textColor,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Fix Results',
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: BouncingWidget(
                            key: const Key('scanner_done_btn'),
                            onTap: _isAnalyzing ? null : _saveMealAndClose,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Center(
                                child: Text(
                                  'Done',
                                  style: TextStyle(
                                    color: onAccent,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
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
          ),
        ],
      ),
    );
  }
}

class _MacroResultTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color tileBg;
  final Color textColor;
  final Color subTextColor;
  final ValueChanged<BuildContext> onTap;

  const _MacroResultTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.tileBg,
    required this.textColor,
    required this.subTextColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncingWidget(
      pressedScale: 0.97,
      releaseOvershoot: 1.0,
      onTap: () => onTap(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: tileBg,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(color: subTextColor, fontSize: 11.5),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.edit_outlined, color: subTextColor, size: 15),
          ],
        ),
      ),
    );
  }
}

class _ScannerBracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    const double len = 34.0;
    const double r = 18.0;
    final double w = size.width;
    final double h = size.height;

    final Path path = Path()
      // Top-left
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      // Top-right
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, len)
      // Bottom-left
      ..moveTo(0, h - len)
      ..lineTo(0, h - r)
      ..quadraticBezierTo(0, h, r, h)
      ..lineTo(len, h)
      // Bottom-right
      ..moveTo(w - len, h)
      ..lineTo(w - r, h)
      ..quadraticBezierTo(w, h, w, h - r)
      ..lineTo(w, h - len);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
