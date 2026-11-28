import 'dart:ui';
import 'package:flutter/material.dart';
import '../state/workout_state.dart';

class RunningPage extends StatelessWidget {
  final WorkoutState appState;

  const RunningPage({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, child) {
        final bool isDark = appState.isDarkMode;
        final bool useMaterialYou = appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final bool isPremiumBlack = !useMaterialYou && appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack
            ? (isDark ? Colors.black : const Color(0xFFF2F2F7))
            : scheme.surface;
        final Color textColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.onSurface;
        final Color subTextColor = isPremiumBlack
            ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
            : scheme.onSurfaceVariant;
        final Color cardColor = isPremiumBlack
            ? (isDark ? const Color(0xFF1C1C1E) : Colors.white)
            : scheme.surfaceContainerHigh;
        final Color primaryColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.primary;
        final Color invertedColor = isPremiumBlack
            ? (isDark ? Colors.black : Colors.white)
            : scheme.onPrimary;
        final Color frostedBg = isPremiumBlack
            ? (isDark ? Colors.black.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.6))
            : scheme.surface.withValues(alpha: 0.6);

        return Scaffold(
          backgroundColor: bgColor,
          body: Stack(
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                      ),
                      boxShadow: !isDark && isPremiumBlack
                          ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12)]
                          : [],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.directions_run_rounded,
                            color: primaryColor,
                            size: 34,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: primaryColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'COMING SOON',
                            style: TextStyle(
                              color: invertedColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Running Tracker',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Track runs, pace, distance, and cardio sessions. This section will be implemented in the next update.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: subTextColor,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
                    child: Container(
                      color: frostedBg,
                      padding: EdgeInsets.only(
                        top: MediaQuery.of(context).padding.top + 25,
                        left: 20,
                        right: 20,
                        bottom: 18,
                      ),
                      child: SizedBox(
                        height: 44,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Running',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              height: 1.0,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
