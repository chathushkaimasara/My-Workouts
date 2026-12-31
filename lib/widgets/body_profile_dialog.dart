import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workout_state.dart';
import 'anchored_popup.dart';
import 'bouncing_widget.dart';

/// Origin-anchored dialog allowing users to set Weight, Height, Age, and Sex
/// for accurate ACSM / Mifflin-St Jeor running calorie expenditure.
Future<void> showBodyProfileDialog({
  required BuildContext context,
  required WorkoutState appState,
  BuildContext? anchorContext,
}) {
  final bool isDark = appState.isDarkMode;
  final bool useMaterialYou = appState.useMaterialYou;
  final ColorScheme scheme = Theme.of(context).colorScheme;
  final bool isPremiumBlack = !useMaterialYou && appState.themePresetId == 'default_black';

  final Color dialogBg = isPremiumBlack
      ? (isDark ? const Color(0xFF141416) : Colors.white)
      : scheme.surfaceContainerHigh;
  final Color cardBg = isPremiumBlack
      ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
      : scheme.surfaceContainerHighest;
  final Color textColor = isPremiumBlack
      ? (isDark ? Colors.white : Colors.black)
      : scheme.onSurface;
  final Color subTextColor = isPremiumBlack
      ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
      : scheme.onSurfaceVariant;
  final Color accent = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
  final Color onAccent = isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;

  return showAnchoredGeneralDialog<void>(
    context: context,
    anchorContext: anchorContext,
    builder: (_) => _BodyProfileDialogContent(
      appState: appState,
      dialogBg: dialogBg,
      cardBg: cardBg,
      textColor: textColor,
      subTextColor: subTextColor,
      accent: accent,
      onAccent: onAccent,
    ),
  );
}

class _BodyProfileDialogContent extends StatefulWidget {
  final WorkoutState appState;
  final Color dialogBg;
  final Color cardBg;
  final Color textColor;
  final Color subTextColor;
  final Color accent;
  final Color onAccent;

  const _BodyProfileDialogContent({
    required this.appState,
    required this.dialogBg,
    required this.cardBg,
    required this.textColor,
    required this.subTextColor,
    required this.accent,
    required this.onAccent,
  });

  @override
  State<_BodyProfileDialogContent> createState() => _BodyProfileDialogContentState();
}

class _BodyProfileDialogContentState extends State<_BodyProfileDialogContent> {
  static final RegExp _decimalRe = RegExp(r'^\d*\.?\d*');
  late bool _useLbs;
  late String _selectedSex;
  late final TextEditingController _weightController;
  late final TextEditingController _heightController;
  late final TextEditingController _ageController;

  @override
  void initState() {
    super.initState();
    _useLbs = !widget.appState.isKg;
    _selectedSex = widget.appState.profileSex;
    final double initialWeight = _useLbs
        ? widget.appState.effectiveWeightKg * 2.20462
        : widget.appState.effectiveWeightKg;
    _weightController = TextEditingController(
      text: widget.appState.profileWeightKg != null ? initialWeight.toStringAsFixed(1) : '',
    );
    _heightController = TextEditingController(
      text: widget.appState.profileHeightCm != null ? widget.appState.profileHeightCm!.round().toString() : '',
    );
    _ageController = TextEditingController(
      text: widget.appState.profileAge != null ? widget.appState.profileAge!.toString() : '',
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: PopupStaggerItem(
        index: 0,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: widget.accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.monitor_weight_outlined, color: widget.accent, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Calorie Body Profile',
                style: TextStyle(color: widget.textColor, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PopupStaggerItem(
              index: 1,
              child: Text(
                'Used to calculate accurate calorie burn from your pace and distance when GPS is active.',
                style: TextStyle(color: widget.subTextColor, fontSize: 12, height: 1.35),
              ),
            ),
            const SizedBox(height: 14),
            PopupStaggerItem(
              index: 2,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _weightController,
                      style: TextStyle(color: widget.textColor, fontSize: 16, fontWeight: FontWeight.w600),
                      cursorColor: widget.accent,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.allow(_decimalRe)],
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: widget.cardBg,
                        labelText: 'Weight',
                        labelStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                        suffixText: _useLbs ? 'lbs' : 'kg',
                        suffixStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    children: ['kg', 'lbs'].map((unit) {
                      final bool isSel = (unit == 'lbs') == _useLbs;
                      return BouncingWidget(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          final double? cur = double.tryParse(_weightController.text.trim());
                          setState(() {
                            final bool nextLbs = unit == 'lbs';
                            if (nextLbs != _useLbs && cur != null && cur > 0) {
                              final converted = nextLbs ? cur * 2.20462 : cur / 2.20462;
                              _weightController.text = converted.toStringAsFixed(1);
                            }
                            _useLbs = nextLbs;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isSel ? widget.accent : widget.cardBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            unit,
                            style: TextStyle(
                              color: isSel ? widget.onAccent : widget.textColor,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PopupStaggerItem(
              index: 3,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _heightController,
                      style: TextStyle(color: widget.textColor, fontSize: 16, fontWeight: FontWeight.w600),
                      cursorColor: widget.accent,
                      keyboardType: TextInputType.number,
                      maxLength: 3,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: widget.cardBg,
                        labelText: 'Height',
                        labelStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                        suffixText: 'cm',
                        suffixStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _ageController,
                      style: TextStyle(color: widget.textColor, fontSize: 16, fontWeight: FontWeight.w600),
                      cursorColor: widget.accent,
                      keyboardType: TextInputType.number,
                      maxLength: 3,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: widget.cardBg,
                        labelText: 'Age',
                        labelStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                        suffixText: 'yrs',
                        suffixStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PopupStaggerItem(
              index: 4,
              child: Wrap(
                spacing: 8,
                children: [
                  ('male', 'Male'),
                  ('female', 'Female'),
                  ('unspecified', 'Skip'),
                ].map((pair) {
                  final bool isSel = _selectedSex == pair.$1;
                  return BouncingWidget(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedSex = pair.$1);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSel ? widget.accent : widget.cardBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        pair.$2,
                        style: TextStyle(
                          color: isSel ? widget.onAccent : widget.textColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        BouncingWidget(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text('Cancel', style: TextStyle(color: widget.subTextColor)),
          ),
        ),
        BouncingWidget(
          onTap: () {
            final double? rawW = double.tryParse(_weightController.text.trim());
            final double? weightKg = (rawW != null && rawW.isFinite && rawW > 0)
                ? (_useLbs ? rawW / 2.20462 : rawW).clamp(25.0, 250.0).toDouble()
                : null;
            final double? rawH = double.tryParse(_heightController.text.trim());
            final double? heightCm = (rawH != null && rawH.isFinite && rawH > 0)
                ? rawH.clamp(100.0, 250.0).toDouble()
                : null;
            final int? rawAge = int.tryParse(_ageController.text.trim());
            final int? age = (rawAge != null && rawAge > 0)
                ? rawAge.clamp(10, 100)
                : null;
            widget.appState.setBodyProfile(
              weightKg: weightKg,
              heightCm: heightCm,
              age: age,
              sex: _selectedSex,
            );
            Navigator.pop(context);
          },
          child: Container(
            decoration: BoxDecoration(
              color: widget.accent,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Text(
              'Save',
              style: TextStyle(color: widget.onAccent, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}
