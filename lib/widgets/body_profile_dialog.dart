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
}) async {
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

  bool useLbs = !appState.isKg;
  final double initialWeight = useLbs
      ? appState.effectiveWeightKg * 2.20462
      : appState.effectiveWeightKg;

  final weightController = TextEditingController(
    text: appState.profileWeightKg != null ? initialWeight.toStringAsFixed(1) : '',
  );
  final heightController = TextEditingController(
    text: appState.profileHeightCm != null ? appState.profileHeightCm!.round().toString() : '',
  );
  final ageController = TextEditingController(
    text: appState.profileAge != null ? appState.profileAge!.toString() : '',
  );
  String selectedSex = appState.profileSex;

  await showAnchoredGeneralDialog<void>(
    context: context,
    anchorContext: anchorContext,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: dialogBg,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
            title: PopupStaggerItem(
              index: 0,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.monitor_weight_outlined, color: accent, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Calorie Body Profile',
                      style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold),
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
                      style: TextStyle(color: subTextColor, fontSize: 12, height: 1.35),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PopupStaggerItem(
                    index: 2,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: weightController,
                            style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                            cursorColor: accent,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: cardBg,
                              labelText: 'Weight',
                              labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                              suffixText: useLbs ? 'lbs' : 'kg',
                              suffixStyle: TextStyle(color: subTextColor, fontSize: 13),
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
                            final bool isSel = (unit == 'lbs') == useLbs;
                            return GestureDetector(
                              onTap: () {
                                final double? cur = double.tryParse(weightController.text.trim());
                                setDialogState(() {
                                  final bool nextLbs = unit == 'lbs';
                                  if (nextLbs != useLbs && cur != null && cur > 0) {
                                    final converted = nextLbs ? cur * 2.20462 : cur / 2.20462;
                                    weightController.text = converted.toStringAsFixed(1);
                                  }
                                  useLbs = nextLbs;
                                });
                              },
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isSel ? accent : cardBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  unit,
                                  style: TextStyle(
                                    color: isSel ? onAccent : textColor,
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
                            controller: heightController,
                            style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                            cursorColor: accent,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: cardBg,
                              labelText: 'Height',
                              labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                              suffixText: 'cm',
                              suffixStyle: TextStyle(color: subTextColor, fontSize: 13),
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
                            controller: ageController,
                            style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                            cursorColor: accent,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: cardBg,
                              labelText: 'Age',
                              labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                              suffixText: 'yrs',
                              suffixStyle: TextStyle(color: subTextColor, fontSize: 13),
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
                        final bool isSel = selectedSex == pair.$1;
                        return BouncingWidget(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setDialogState(() => selectedSex = pair.$1);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                            decoration: BoxDecoration(
                              color: isSel ? accent : cardBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              pair.$2,
                              style: TextStyle(
                                color: isSel ? onAccent : textColor,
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
                onTap: () => Navigator.pop(dialogContext),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Text('Cancel', style: TextStyle(color: subTextColor)),
                ),
              ),
              BouncingWidget(
                onTap: () {
                  final double? rawW = double.tryParse(weightController.text.trim());
                  final double? weightKg = rawW != null && rawW > 0
                      ? (useLbs ? rawW / 2.20462 : rawW)
                      : null;
                  final double? heightCm = double.tryParse(heightController.text.trim());
                  final int? age = int.tryParse(ageController.text.trim());
                  appState.setBodyProfile(
                    weightKg: weightKg,
                    heightCm: heightCm,
                    age: age,
                    sex: selectedSex,
                  );
                  Navigator.pop(dialogContext);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Text(
                    'Save',
                    style: TextStyle(color: onAccent, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  Future.delayed(const Duration(milliseconds: 400), () {
    weightController.dispose();
    heightController.dispose();
    ageController.dispose();
  });
}
