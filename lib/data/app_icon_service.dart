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
    name: 'Onyx',
    subtitle: 'A white mark on matte black.',
    assetPath: 'assets/app_icon_dark.png',
  ),
  AppIconOption(
    id: 'light',
    name: 'Whiteout',
    subtitle: 'A black mark on crisp white.',
    assetPath: 'assets/app_icon_light.png',
  ),
  AppIconOption(
    id: 'wireframe',
    name: 'Wireframe',
    subtitle: 'The mark in crisp white line.',
    assetPath: 'assets/app_icon_wireframe.png',
  ),
  AppIconOption(
    id: 'neon',
    name: 'Neon',
    subtitle: 'Electric lime mark on dark.',
    assetPath: 'assets/app_icon_neon.png',
  ),
  AppIconOption(
    id: 'volt',
    name: 'Volt',
    subtitle: 'A black mark on electric lime.',
    assetPath: 'assets/app_icon_volt.png',
  ),
  AppIconOption(
    id: 'midnight',
    name: 'Midnight',
    subtitle: 'The blueprint, after dark.',
    assetPath: 'assets/app_icon_midnight.png',
  ),
  AppIconOption(
    id: 'ember',
    name: 'Ember',
    subtitle: 'Forged in molten heat.',
    assetPath: 'assets/app_icon_ember.png',
  ),
  AppIconOption(
    id: 'legacy',
    name: 'Legacy',
    subtitle: 'Classic chrome metallic.',
    assetPath: 'assets/app_icon.webp',
  ),
];

/// Manages switching the Android launcher icon across all `<activity-alias>`
/// variants via PackageManager.
class AppIconService {
  static const MethodChannel _method =
      MethodChannel('com.chathushka.workouts/app_icon');

  static const Set<String> _validIds = {
    'dark',
    'light',
    'wireframe',
    'neon',
    'volt',
    'midnight',
    'ember',
    'legacy',
  };

  static String normalizeIconId(String? id) {
    if (id != null && _validIds.contains(id)) return id;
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
