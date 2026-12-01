import 'dart:io';
import 'package:flutter/services.dart';

class AppIconOption {
  final String id;
  final String name;
  final String subtitle;
  final String assetPath;

  const AppIconOption({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.assetPath,
  });
}

const List<AppIconOption> appIconOptions = [
  AppIconOption(
    id: 'dark',
    name: 'Dark',
    subtitle: 'Default minimal matte black',
    assetPath: 'assets/app_icon_dark.png',
  ),
  AppIconOption(
    id: 'light',
    name: 'Light',
    subtitle: 'Minimal crisp white',
    assetPath: 'assets/app_icon_light.png',
  ),
  AppIconOption(
    id: 'legacy',
    name: 'Legacy',
    subtitle: 'Classic chrome metallic',
    assetPath: 'assets/app_icon.webp',
  ),
];

/// Manages switching the Android launcher icon across Dark (default), Light,
/// and Legacy `<activity-alias>` components via PackageManager.
class AppIconService {
  static const MethodChannel _method =
      MethodChannel('com.chathushka.workouts/app_icon');

  static String normalizeIconId(String? id) {
    if (id == 'light' || id == 'legacy') return id!;
    return 'dark';
  }

  static AppIconOption optionForId(String id) {
    final normalized = normalizeIconId(id);
    return appIconOptions.firstWhere(
      (o) => o.id == normalized,
      orElse: () => appIconOptions.first,
    );
  }

  static Future<String> getAppIcon() async {
    if (!Platform.isAndroid) return 'dark';
    try {
      final res = await _method.invokeMethod<String>('getAppIcon');
      return normalizeIconId(res);
    } catch (_) {
      return 'dark';
    }
  }

  static Future<bool> setAppIcon(String iconId) async {
    if (!Platform.isAndroid) return true;
    try {
      return (await _method.invokeMethod<bool>('setAppIcon', {
            'iconId': normalizeIconId(iconId),
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
