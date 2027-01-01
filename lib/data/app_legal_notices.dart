import 'package:flutter/foundation.dart';

class LegalNoticeSection {
  final String title;
  final String summary;
  final String body;

  const LegalNoticeSection({
    required this.title,
    required this.summary,
    required this.body,
  });
}

/// Centralized copyright notices, third-party attributions, health disclaimers,
/// and Flutter [LicenseRegistry] entries for legal and store compliance.
class AppLegalNotices {
  static bool _registered = false;

  static const String appLicenseText = '''MIT License

Copyright (c) 2027 Chathushka Imasara

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.''';

  static const List<LegalNoticeSection> sections = [
    LegalNoticeSection(
      title: 'Health & Fitness Disclaimer',
      summary: 'Informational workout, nutrition, AI & heart-rate estimates only',
      body:
          'My Workouts is designed for general personal fitness, nutrition, and hydration logging for informational purposes only. It is not a medical device and does not provide medical, nutritional, or clinical advice, diagnosis, or treatment.\n\n'
          '• Calorie burn, TDEE/macro goals, AI food scan calorie/macro estimates, 1-Rep Max (1RM) projections, pace calculations, and wearable/Health Connect summaries are approximations and may vary by sensor accuracy, portion size, and individual physiology.\n'
          '• AI-generated workout routines and meal suggestions are automated recommendations and should be reviewed for suitability before use.\n'
          '• Consult a qualified physician or dietitian before starting any new training, dieting, or vigorous exercise program.\n'
          '• Never rely on GPS routes, maps, or workout data in safety-critical or emergency navigation situations. Always observe real-world surroundings when running outdoors.',
    ),
    LegalNoticeSection(
      title: 'Privacy & Data Handling Policy (2027)',
      summary: 'Local-first storage, opt-in AI keys, Health Connect & Drive backup',
      body:
          'My Workouts is offline-first and stores your workout routines, nutrition/protein/water logs, body measurements, photos, GPS run routes, and preferences locally on your device. No developer servers collect or sell your personal data.\n\n'
          '• Optional AI Features (Disabled by Default): If you opt in and enter your own API key for Google Gemini, OpenAI (ChatGPT), Anthropic (Claude), or DeepSeek, keys remain strictly on your device and are never included in local .json or Google Drive backups. Only when you actively submit a prompt or meal photo is that request sent directly from your device to your chosen AI provider under that provider\'s privacy terms.\n'
          '• Google Health Connect: Activity, workout, nutrition (calories, protein, carbs, fat), hydration, heart rate, step, distance, weight, and height records are read or written on-device strictly after you grant explicit Android OS Health Connect permissions. Health Connect data is never sold, shared with advertisers, or transmitted to developer servers.\n'
          '• Google Sign-In & Google Drive Backup (Optional): If you sign in with Google, your name, email, and avatar are stored locally, and full backups (excluding AI API keys) are uploaded solely as JSON files to your own Google Drive account.\n'
          '• Running Maps & Location: GPS is only active when enabled for run tracking. When map tiles are enabled, map coordinates and a compliant app User-Agent header are sent directly to your chosen map provider (OpenStreetMap, OSM Humanitarian, OpenTopoMap, or CARTO) to load map tiles.\n'
          '• You can disable AI Features, clear API keys, disconnect accounts, revoke OS permissions, export, or delete all local data at any time.',
    ),
    LegalNoticeSection(
      title: 'Map Data & API Attributions',
      summary: 'OpenStreetMap (ODbL), HOT OSM, OpenTopoMap (CC-BY-SA) & CARTO',
      body:
          '• OpenStreetMap Standard: © OpenStreetMap contributors (ODbL 1.0 — openstreetmap.org/copyright).\n'
          '• OSM Humanitarian (HOT): © OpenStreetMap contributors, tiles style by Humanitarian OpenStreetMap Team hosted by OpenStreetMap France (CC0 / ODbL).\n'
          '• OpenTopoMap: Map data © OpenStreetMap contributors, SRTM elevation data; map style © OpenTopoMap (CC-BY-SA 3.0 — opentopomap.org).\n'
          '• CARTO Basemaps: © CARTO, © OpenStreetMap contributors (carto.com/attributions).\n'
          '• Vector map rendering powered by flutter_map and latlong2.',
    ),
    LegalNoticeSection(
      title: 'Trademarks & Non-Affiliation',
      summary: 'Independent open-source software; third-party marks belong to owners',
      body:
          'My Workouts is an independent open-source application and is not affiliated with, endorsed by, sponsored by, or officially connected with Google LLC, OpenAI OpCo LLC, Anthropic PBC, DeepSeek, Samsung Electronics Co., Ltd., Garmin Ltd., Fitbit LLC, Strava Inc., OpenStreetMap Foundation, CARTO, Ko-fi, GitHub Inc., or Telegram FZ-LLC.\n\n'
          'Google, Android, Health Connect, Google Drive, Gmail, Gemini, and Material Icons are trademarks of Google LLC. ChatGPT, Claude, and DeepSeek are trademarks of their respective owners. All other product names, logos, and brands belong to their respective owners.',
    ),
    LegalNoticeSection(
      title: 'Application License (MIT)',
      summary: 'Open-source copyright © 2027 Chathushka Imasara',
      body: appLicenseText,
    ),
  ];

  /// Registers app, bundled font, native library, and map/service notices
  /// once into Flutter's [LicenseRegistry].
  static void registerAppLicenses() {
    if (_registered) return;
    _registered = true;

    LicenseRegistry.addLicense(() async* {
      yield const LicenseEntryWithLineBreaks(
        <String>['My Workout (Application)'],
        appLicenseText,
      );

      yield const LicenseEntryWithLineBreaks(
        <String>['Permanent Marker Font (Font Diner)'],
        'Copyright 2011 The Permanent Marker Project Authors (Font Diner)\n\n'
            'Licensed under the Apache License, Version 2.0 (the "License"); '
            'you may not use this file except in compliance with the License. '
            'You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0',
      );

      yield const LicenseEntryWithLineBreaks(
        <String>['OpenStreetMap / OSM Humanitarian / OpenTopoMap / CARTO'],
        'Map data © OpenStreetMap contributors (ODbL 1.0, https://www.openstreetmap.org/copyright).\n'
            'OSM Humanitarian tiles courtesy of Humanitarian OpenStreetMap Team / OpenStreetMap France.\n'
            'OpenTopoMap map style © OpenTopoMap (CC-BY-SA 3.0) with SRTM elevation data.\n'
            'CARTO Basemaps © CARTO (https://carto.com/attributions).',
      );

      yield const LicenseEntryWithLineBreaks(
        <String>['AndroidX, Health Connect Jetpack & Google Play Services'],
        'Copyright (C) The Android Open Source Project & Google LLC\n\n'
            'Licensed under the Apache License, Version 2.0 (http://www.apache.org/licenses/LICENSE-2.0). '
            'Includes Android Jetpack Health Connect client libraries, Google Play Services Auth / Credential Manager, and Android Material Components.',
      );

      yield const LicenseEntryWithLineBreaks(
        <String>['uCrop (Android Image Cropper)'],
        'Copyright 2017, Yalantis\n\n'
            'Licensed under the Apache License, Version 2.0 (http://www.apache.org/licenses/LICENSE-2.0).',
      );

      yield const LicenseEntryWithLineBreaks(
        <String>['Health Disclaimer & Trademarks Notice'],
        'My Workouts provides fitness tracking for informational purposes only and is not a medical device.\n'
            'Google, Android, Health Connect, and Google Drive are trademarks of Google LLC. '
            'Samsung Galaxy Watch / Samsung Health, Garmin, Fitbit, and Strava belong to their respective trademark holders; '
            'names are used solely to identify compatible Health Connect data sources on your device.',
      );
    });
  }
}
