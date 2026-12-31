import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/app_legal_notices.dart';
import 'state/workout_state.dart';
import 'screens/splash_screen.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'data/theme_helper.dart'; 

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppLegalNotices.registerAppLicenses();
  // Cap decoded image memory cache to keep scrolling smooth without heap growth
  PaintingBinding.instance.imageCache.maximumSizeBytes = 64 << 20;
  PaintingBinding.instance.imageCache.maximumSize = 120;

  // Lock the app to portrait mode for a consistent UI experience
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Make the top status bar transparent so your splash screen is seamless
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light, 
      systemNavigationBarColor: Colors.black,
    ),
  );

  // --- GLOBAL CRASH SCREEN ---
  // Intercepts UI build errors and replaces the red screen of death with our custom UI
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: Colors.black,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 40),
                  SizedBox(width: 15),
                  Text(
                    'Something went wrong',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'An unexpected display error occurred. Please navigate back or restart the app.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 25),
                const Text('Error Message:', style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(12)),
                  width: double.infinity,
                  child: Text(
                    details.exceptionAsString(),
                    style: const TextStyle(color: Colors.redAccent, fontSize: 14, fontFamily: 'monospace'),
                  ),
                ),
                const SizedBox(height: 25),
                const Text('Stack Trace:', style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(12)),
                  width: double.infinity,
                  child: Text(
                    details.stack.toString(),
                    style: const TextStyle(color: Colors.grey, fontSize: 12, fontFamily: 'monospace'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  };

  // Intercepts background async errors
  PlatformDispatcher.instance.onError = (error, stack) {
    if (kDebugMode) {
      debugPrint('Async error caught: ${error.runtimeType}: $error');
    }
    return true;
  };

  runApp(const WorkoutApp());
}

class WorkoutApp extends StatefulWidget {
  const WorkoutApp({super.key});

  @override
  State<WorkoutApp> createState() => _WorkoutAppState();
}

class _WorkoutAppState extends State<WorkoutApp> {
  final WorkoutState appState = WorkoutState();
  final ValueNotifier<int> _themeVersionNotifier = ValueNotifier<int>(0);
  late String _lastThemeSignature;
  String? _cachedSchemeKey;
  ThemeData? _cachedLightTheme;
  ThemeData? _cachedDarkTheme;
  late final Widget _homeWidget = SplashScreen(appState: appState);

  String _computeThemeSignature() {
    return '${appState.isDarkMode}|${appState.useMaterialYou}|${appState.themePresetId}|${appState.customThemeColor.toARGB32()}';
  }

  void _onAppStateChanged() {
    final String sig = _computeThemeSignature();
    if (sig != _lastThemeSignature) {
      _lastThemeSignature = sig;
      _themeVersionNotifier.value++;
    }
  }

  @override
  void initState() {
    super.initState();
    _lastThemeSignature = _computeThemeSignature();
    appState.addListener(_onAppStateChanged);
  }

  @override
  void dispose() {
    appState.removeListener(_onAppStateChanged);
    appState.dispose();
    _themeVersionNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeVersionNotifier,
      builder: (context, child) {
        
        return DynamicColorBuilder(
          builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
            
            final bool useMaterialYou = appState.useMaterialYou;
            final String customPresetId = appState.themePresetId;
            final String schemeKey =
                '$useMaterialYou|$customPresetId|${appState.customThemeColor.toARGB32()}|${lightDynamic?.primary.toARGB32()}|${darkDynamic?.primary.toARGB32()}';

            if (_cachedSchemeKey != schemeKey ||
                _cachedLightTheme == null ||
                _cachedDarkTheme == null) {
              late ColorScheme lightScheme;
              late ColorScheme darkScheme;

              // 1. Generate the base colors based on the user's choice
              if (customPresetId == 'default_black') {
                lightScheme = const ColorScheme.light(primary: Colors.black, surface: Color(0xFFF2F2F7));
                darkScheme = const ColorScheme.dark(primary: Colors.white, surface: Colors.black);
              } else {
                late Color accentBase;
                Color? secondaryColor;
                Color? tertiaryColor;

                if (customPresetId == 'custom_color') {
                  accentBase = appState.customThemeColor;
                } else {
                  final AppThemePreset preset = appThemePresets.firstWhere(
                    (p) => p.id == customPresetId,
                    orElse: () => appThemePresets.first,
                  );
                  accentBase = preset.colors[0];
                  secondaryColor = preset.colors.length > 1 ? preset.colors[1] : accentBase;
                  tertiaryColor = preset.colors.length > 2 ? preset.colors[2] : secondaryColor;
                }

                // Keep chosen accent vivid & readable against pure black / crisp white
                final HSVColor hsv = HSVColor.fromColor(accentBase);
                final Color darkAccent = hsv.value < 0.38
                    ? hsv.withValue(0.68).withSaturation((hsv.saturation * 0.85).clamp(0.0, 1.0)).toColor()
                    : accentBase;
                final Color lightAccent = hsv.value > 0.82 && hsv.saturation < 0.35
                    ? hsv.withValue(0.55).toColor()
                    : (hsv.value > 0.85 ? hsv.withValue(0.68).toColor() : accentBase);

                final Color darkOnAccent = darkAccent.computeLuminance() > 0.45 ? Colors.black : Colors.white;
                final Color lightOnAccent = lightAccent.computeLuminance() > 0.45 ? Colors.black : Colors.white;

                lightScheme = ColorScheme.fromSeed(
                  seedColor: lightAccent,
                  primary: lightAccent,
                  secondary: secondaryColor ?? lightAccent,
                  tertiary: tertiaryColor ?? lightAccent,
                  brightness: Brightness.light,
                ).copyWith(
                  primary: lightAccent,
                  onPrimary: lightOnAccent,
                  primaryContainer: lightAccent.withValues(alpha: 0.16),
                  onPrimaryContainer: lightAccent,
                  surface: const Color(0xFFF2F2F7),
                  surfaceContainerLowest: Colors.white,
                  surfaceContainerLow: Colors.white,
                  surfaceContainer: Colors.white,
                  surfaceContainerHigh: Colors.white,
                  surfaceContainerHighest: const Color(0xFFE5E5EA),
                  onSurface: Colors.black,
                  onSurfaceVariant: const Color(0xFF6E6E73),
                  outline: Colors.black26,
                  outlineVariant: Colors.black12,
                );

                darkScheme = ColorScheme.fromSeed(
                  seedColor: darkAccent,
                  primary: darkAccent,
                  secondary: secondaryColor ?? darkAccent,
                  tertiary: tertiaryColor ?? darkAccent,
                  brightness: Brightness.dark,
                ).copyWith(
                  primary: darkAccent,
                  onPrimary: darkOnAccent,
                  primaryContainer: darkAccent.withValues(alpha: 0.20),
                  onPrimaryContainer: darkAccent,
                  surface: Colors.black,
                  surfaceContainerLowest: Colors.black,
                  surfaceContainerLow: const Color(0xFF101012),
                  surfaceContainer: const Color(0xFF151518),
                  surfaceContainerHigh: const Color(0xFF1E1E22),
                  surfaceContainerHighest: const Color(0xFF2A2A30),
                  onSurface: Colors.white,
                  onSurfaceVariant: const Color(0xFF9E9EA6),
                  outline: Colors.white24,
                  outlineVariant: Colors.white12,
                );
              }

              if (customPresetId == 'default_black') {
                lightScheme = lightScheme.copyWith(
                  surface: const Color(0xFFF2F2F7),
                  surfaceContainerLow: Colors.white,
                  surfaceContainer: Colors.white,
                  surfaceContainerHigh: Colors.white,
                  surfaceContainerHighest: Colors.grey.shade200,
                );
              }

              // 3. Apply Material You ONLY if the user explicitly turned it on
              if (useMaterialYou) {
                lightScheme = normalizeMaterialYouScheme(
                  dynamicScheme: lightDynamic,
                  brightness: Brightness.light,
                );
                darkScheme = normalizeMaterialYouScheme(
                  dynamicScheme: darkDynamic,
                  brightness: Brightness.dark,
                );
              }

              _cachedDarkTheme = ThemeData.dark(useMaterial3: true).copyWith(
                colorScheme: darkScheme,
                scaffoldBackgroundColor: useMaterialYou ? darkScheme.surface : (customPresetId == 'default_black' ? Colors.black : darkScheme.surface),
                primaryColor: useMaterialYou ? darkScheme.primary : (customPresetId == 'default_black' ? Colors.white : darkScheme.primary),
                cardColor: darkScheme.surfaceContainer,
                dialogTheme: DialogThemeData(
                  backgroundColor: darkScheme.surfaceContainerHigh,
                  surfaceTintColor: Colors.transparent,
                ),
                textSelectionTheme: TextSelectionThemeData(
                  cursorColor: darkScheme.primary,
                  selectionColor: darkScheme.primary.withValues(alpha: 0.3),
                  selectionHandleColor: darkScheme.primary,
                ),
              );

              _cachedLightTheme = ThemeData.light(useMaterial3: true).copyWith(
                colorScheme: lightScheme,
                scaffoldBackgroundColor: useMaterialYou ? lightScheme.surface : (customPresetId == 'default_black' ? const Color(0xFFF2F2F7) : lightScheme.surface),
                primaryColor: useMaterialYou ? lightScheme.primary : (customPresetId == 'default_black' ? Colors.black : lightScheme.primary),
                cardColor: lightScheme.surfaceContainer,
                dialogTheme: DialogThemeData(
                  backgroundColor: lightScheme.surfaceContainerHigh,
                  surfaceTintColor: Colors.transparent,
                ),
                textSelectionTheme: TextSelectionThemeData(
                  cursorColor: lightScheme.primary,
                  selectionColor: lightScheme.primary.withValues(alpha: 0.3),
                  selectionHandleColor: lightScheme.primary,
                ),
              );

              _cachedSchemeKey = schemeKey;
            }

            return MaterialApp(
              title: 'Workouts',
              debugShowCheckedModeBanner: false,
              scrollBehavior: const AppSmoothScrollBehavior(),
              themeMode: appState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
              darkTheme: _cachedDarkTheme,
              theme: _cachedLightTheme,
              home: _homeWidget,
            );
          },
        );
      },
    );
  }
}

/// Applies consistent spring bounce physics across all lists, sheets, and
/// dialogs while removing redundant Android stretch overscroll texture passes.
class AppSmoothScrollBehavior extends MaterialScrollBehavior {
  const AppSmoothScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
