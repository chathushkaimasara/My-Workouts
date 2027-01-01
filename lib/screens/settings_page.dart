import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart'; 
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:url_launcher/url_launcher.dart'; 
import 'package:package_info_plus/package_info_plus.dart'; 
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import '../data/app_icon_service.dart';
import '../data/app_legal_notices.dart';
import '../data/gemini_workout_agent.dart';
import '../state/workout_state.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/health_heart_icon.dart';
import '../widgets/live_pulse_dot.dart';
import '../widgets/service_connected_sheet.dart';
import 'theme_selection_page.dart';
import 'app_icon_picker_page.dart';
import 'google_health_page.dart';
import 'ai_workout_agent_sheet.dart';
import 'settings_subpages.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/high_craft_transitions.dart';

class SettingsPage extends StatefulWidget {
  final WorkoutState appState;

  const SettingsPage({super.key, required this.appState});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ValueNotifier<String> _appVersionNotifier = ValueNotifier<String>('Version 2.6.0');
  bool _isPickingImage = false;
  bool _isFileBackupBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadAppVersion();
    });
  }

  @override
  void dispose() {
    _appVersionNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadAppVersion() async {
    try {
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      if (mounted) {
        _appVersionNotifier.value = 'Version ${packageInfo.version}';
      }
    } catch (_) {
      if (mounted) {
        _appVersionNotifier.value = 'Version 2.6.0';
      }
    }
  }
  
  Future<void> _launchUrl(String urlString) async {
    try {
      final Uri? url = Uri.tryParse(urlString);
      if (url == null ||
          (url.scheme != 'https' && url.scheme != 'http') ||
          !url.hasAuthority) {
        return;
      }
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        if (kDebugMode) debugPrint('Could not launch external URL');
      }
    } catch (_) {
      if (kDebugMode) debugPrint('Failed to launch external URL');
    }
  }

  Future<void> _launchEmail() async {
    try {
      final Uri emailLaunchUri = Uri(
        scheme: 'mailto',
        path: 'chathushkapromaxx@gmail.com',
        query: _encodeQueryParameters(<String, String>{
          'subject': 'My Workout App - Support & Feedback',
        }),
      );
      if (!await launchUrl(emailLaunchUri)) {
        if (kDebugMode) debugPrint('Could not launch email app');
      }
    } catch (_) {
      if (kDebugMode) debugPrint('Failed to launch email app');
    }
  }

  String? _encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map((MapEntry<String, String> e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }

  Future<void> _pickAndCropProfileImage(bool isDark) async {
    if (_isPickingImage) return;
    _isPickingImage = true;
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null && mounted) {
        final croppedFile = await ImageCropper().cropImage(
          sourcePath: image.path,
          aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
          uiSettings: [
            AndroidUiSettings(
              toolbarTitle: 'Profile Picture',
              toolbarColor: isDark ? const Color(0xFF121212) : Colors.white,
              toolbarWidgetColor: isDark ? Colors.white : Colors.black,
              initAspectRatio: CropAspectRatioPreset.square,
              lockAspectRatio: true,
              cropStyle: CropStyle.circle,
            ),
            IOSUiSettings(
              title: 'Profile Picture',
              aspectRatioLockEnabled: true,
              cropStyle: CropStyle.circle,
            ),
          ],
        );

        if (croppedFile != null && mounted) {
          widget.appState.updateProfileImage(croppedFile.path);
        }
      }
    } catch (_) {
      if (kDebugMode) debugPrint('Error picking/cropping profile image');
    } finally {
      _isPickingImage = false;
    }
  }

  Future<bool> _confirmRestoreAction(
    BuildContext context, {
    required String title,
    required String message,
    required Color dialogBg,
    required Color textColor,
    required Color subTextColor,
  }) async {
    final bool? confirmed = await showAnchoredGeneralDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
        content: Text(message, style: TextStyle(color: subTextColor, fontSize: 14)),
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
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Restore', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _showEditNameDialog(
    BuildContext context,
    bool isDark,
    Color dialogBg,
    Color textColor,
    Color hintColor,
    Color underlineColor, {
    BuildContext? anchorContext,
  }) {
    showAnchoredTextPrompt(
      context: context,
      anchorContext: anchorContext,
      title: 'Edit Name',
      hint: 'Your Name',
      initialValue: widget.appState.userName,
      dialogBg: dialogBg,
      textColor: textColor,
      hintColor: hintColor,
      underlineColor: underlineColor,
      onConfirm: (name) => widget.appState.updateUserName(name),
    );
  }

  String _formatBackupAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  void _showGoogleDriveDialog({
    required BuildContext context,
    required bool isDark,
    required bool useMaterialYou,
    required ColorScheme scheme,
    required Color dialogBg,
    required Color cardColor,
    required Color textColor,
    required Color subTextColor,
    BuildContext? anchorContext,
  }) {
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';
    final Color primaryColor =
        isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
    final Color invertedColor =
        isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;

    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) => _GoogleDriveBackupDialog(
        appState: widget.appState,
        dialogBg: dialogBg,
        cardColor: cardColor,
        textColor: textColor,
        subTextColor: subTextColor,
        primaryColor: primaryColor,
        invertedColor: invertedColor,
      ),
    );
  }

  void _showLiveIndicatorColorDialog(
    BuildContext context,
    bool isDark,
    bool isPremiumBlack,
    ColorScheme scheme,
    Color dialogBg,
    Color cardColor,
    Color textColor,
    Color subTextColor, {
    BuildContext? anchorContext,
  }) {
    int selectedVal = widget.appState.liveIndicatorColorValue;
    final Color defaultThemeAccent =
        isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;

    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final Color previewColor =
                selectedVal == 0 ? defaultThemeAccent : Color(selectedVal);

            return AlertDialog(
              backgroundColor: dialogBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: PopupStaggerItem(
                index: 0,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Live Indicator Color',
                        style: TextStyle(color: textColor, fontSize: 19, fontWeight: FontWeight.bold),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: previewColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LivePulseDot(color: previewColor, size: 7.5),
                          const SizedBox(width: 6),
                          Text(
                            'Live',
                            style: TextStyle(
                              color: previewColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PopupStaggerItem(
                    index: 1,
                    child: Text(
                      'Choose the dot color shown during live runs & sessions:',
                      style: TextStyle(color: subTextColor, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PopupStaggerItem(
                    index: 2,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        ...liveIndicatorPresets.map((preset) {
                          final bool isSel = selectedVal == preset.colorValue;
                          final Color swatch = preset.colorValue == 0
                              ? defaultThemeAccent
                              : Color(preset.colorValue);
                          final Color checkColor =
                              swatch.computeLuminance() > 0.55 ? Colors.black : Colors.white;

                          return BouncingWidget(
                            onTap: () {
                              widget.appState.setLiveIndicatorColor(preset.colorValue);
                              setDialogState(() => selectedVal = preset.colorValue);
                            },
                            child: Tooltip(
                              message: preset.name,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: swatch,
                                  shape: BoxShape.circle,
                                  boxShadow: isSel
                                      ? [
                                          BoxShadow(
                                            color: swatch.withValues(alpha: 0.45),
                                            blurRadius: 12,
                                          ),
                                        ]
                                      : [],
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  transitionBuilder: (child, anim) =>
                                      ScaleTransition(scale: anim, child: child),
                                  child: isSel
                                      ? Icon(Icons.check_rounded,
                                          key: ValueKey(preset.colorValue),
                                          color: checkColor,
                                          size: 22)
                                      : (preset.colorValue == 0
                                          ? Icon(Icons.auto_awesome_rounded,
                                              color: checkColor, size: 17)
                                          : const SizedBox.shrink()),
                                ),
                              ),
                            ),
                          );
                        }),
                        Builder(
                          builder: (customBtnCtx) {
                            final bool isCustomColor = selectedVal != 0 &&
                                !liveIndicatorPresets.any((p) => p.colorValue == selectedVal);
                            return BouncingWidget(
                              onTap: () {
                                Color pickerCol =
                                    selectedVal != 0 ? Color(selectedVal) : Colors.green;
                                showAnchoredGeneralDialog(
                                  context: dialogContext,
                                  anchorContext: customBtnCtx,
                                  builder: (pickerCtx) {
                                    return AlertDialog(
                                      backgroundColor: dialogBg,
                                      surfaceTintColor: Colors.transparent,
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(24)),
                                      title: Text('Custom Live Color',
                                          style: TextStyle(
                                              color: textColor, fontWeight: FontWeight.bold)),
                                      content: SingleChildScrollView(
                                        physics: const BouncingScrollPhysics(),
                                        child: ColorPicker(
                                          pickerColor: pickerCol,
                                          onColorChanged: (c) => pickerCol = c,
                                          colorPickerWidth: 260,
                                          pickerAreaHeightPercent: 0.72,
                                          enableAlpha: false,
                                          displayThumbColor: true,
                                          paletteType: PaletteType.hsvWithHue,
                                          labelTypes: const [],
                                        ),
                                      ),
                                      actions: [
                                        BouncingWidget(
                                          onTap: () => Navigator.pop(pickerCtx),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 14, vertical: 8),
                                            child: Text('Cancel',
                                                style: TextStyle(color: subTextColor)),
                                          ),
                                        ),
                                        BouncingWidget(
                                          onTap: () {
                                            final int val = pickerCol.toARGB32();
                                            widget.appState.setLiveIndicatorColor(val);
                                            setDialogState(() => selectedVal = val);
                                            Navigator.pop(pickerCtx);
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 14, vertical: 8),
                                            child: Text('Apply',
                                                style: TextStyle(
                                                    color: textColor,
                                                    fontWeight: FontWeight.bold)),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: isCustomColor
                                      ? Color(selectedVal)
                                      : (isDark
                                          ? const Color(0xFF2C2C2E)
                                          : const Color(0xFFE5E5EA)),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isCustomColor ? Icons.check_rounded : Icons.colorize_rounded,
                                  color: isCustomColor
                                      ? (Color(selectedVal).computeLuminance() > 0.55
                                          ? Colors.black
                                          : Colors.white)
                                      : textColor,
                                  size: 20,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                BouncingWidget(
                  onTap: () => Navigator.pop(dialogContext),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text('Done',
                        style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showFontLicenseDialog(
    BuildContext context,
    Color dialogBg,
    Color textColor,
    Color subTextColor, {
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: PopupStaggerItem(
            index: 0,
            child: Text('Font License', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          ),
          content: PopupStaggerItem(
            index: 1,
            child: SizedBox(
              width: double.maxFinite, 
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Text(
                  _getApacheLicenseText(),
                  style: TextStyle(color: subTextColor, fontSize: 13, height: 1.4),
                ),
              ),
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(dialogContext),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Close', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    );
  }

  String _getApacheLicenseText() {
    return '''FONT NAME: Permanent Marker\nDesigned by Font Diner\n\n'''
           r'''Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION

   1. Definitions.

      "License" shall mean the terms and conditions for use, reproduction,
      and distribution as defined by Sections 1 through 9 of this document.

      "Licensor" shall mean the copyright owner or entity authorized by
      the copyright owner that is granting the License.

      "Legal Entity" shall mean the union of the acting entity and all
      other entities that control, are controlled by, or are under common
      control with that entity. For the purposes of this definition,
      "control" means (i) the power, direct or indirect, to cause the
      direction or management of such entity, whether by contract or
      otherwise, or (ii) ownership of fifty percent (50%) or more of the
      outstanding shares, or (iii) beneficial ownership of such entity.

      "You" (or "Your") shall mean an individual or Legal Entity
      exercising permissions granted by this License.

      "Source" form shall mean the preferred form for making modifications,
      including but not limited to software source code, documentation
      source, and configuration files.

      "Object" form shall mean any form resulting from mechanical
      transformation or translation of a Source form, including but
      not limited to compiled object code, generated documentation,
      and conversions to other media types.

      "Work" shall mean the work of authorship, whether in Source or
      Object form, made available under the License, as indicated by a
      copyright notice that is included in or attached to the work
      (an example is provided in the Appendix below).

      "Derivative Works" shall mean any work, whether in Source or Object
      form, that is based on (or derived from) the Work and for which the
      editorial revisions, annotations, elaborations, or other modifications
      represent, as a whole, an original work of authorship. For the purposes
      of this License, Derivative Works shall not include works that remain
      separable from, or merely link (or bind by name) to the interfaces of,
      the Work and Derivative Works thereof.

      "Contribution" shall mean any work of authorship, including
      the original version of the Work and any modifications or additions
      to that Work or Derivative Works thereof, that is intentionally
      submitted to Licensor for inclusion in the Work by the copyright owner
      or by an individual or Legal Entity authorized to submit on behalf of
      the copyright owner. For the purposes of this definition, "submitted"
      means any form of electronic, verbal, or written communication sent
      to the Licensor or its representatives, including but not limited to
      communication on electronic mailing lists, source code control systems,
      and issue tracking systems that are managed by, or on behalf of, the
      Licensor for the purpose of discussing and improving the Work, but
      excluding communication that is conspicuously marked or otherwise
      designated in writing by the copyright owner as "Not a Contribution."

      "Contributor" shall mean Licensor and any individual or Legal Entity
      on behalf of whom a Contribution has been received by Licensor and
      subsequently incorporated within the Work.

   2. Grant of Copyright License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      copyright license to reproduce, prepare Derivative Works of,
      publicly display, publicly perform, sublicense, and distribute the
      Work and such Derivative Works in Source or Object form.

   3. Grant of Patent License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      (except as stated in this section) patent license to make, have made,
      use, offer to sell, sell, import, and otherwise transfer the Work,
      where such license applies only to those patent claims licensable
      by such Contributor that are necessarily infringed by their
      Contribution(s) alone or by combination of their Contribution(s)
      with the Work to which such Contribution(s) was submitted. If You
      institute patent litigation against any entity (including a
      cross-claim or counterclaim in a lawsuit) alleging that the Work
      or a Contribution incorporated within the Work constitutes direct
      or contributory patent infringement, then any patent licenses
      granted to You under this License for that Work shall terminate
      as of the date such litigation is filed.

   4. Redistribution. You may reproduce and distribute copies of the
      Work or Derivative Works thereof in any medium, with or without
      modifications, and in Source or Object form, provided that You
      meet the following conditions:

      (a) You must give any other recipients of the Work or
          Derivative Works a copy of this License; and

      (b) You must cause any modified files to carry prominent notices
          stating that You changed the files; and

      (c) You must retain, in the Source form of any Derivative Works
          that You distribute, all copyright, patent, trademark, and
          attribution notices from the Source form of the Work,
          excluding those notices that do not pertain to any part of
          the Derivative Works; and

      (d) If the Work includes a "NOTICE" text file as part of its
          distribution, then any Derivative Works that You distribute must
          include a readable copy of the attribution notices contained
          within such NOTICE file, excluding those notices that do not
          pertain to any part of the Derivative Works, in at least one
          of the following places: within a NOTICE text file distributed
          as part of the Derivative Works; within the Source form or
          documentation, if provided along with the Derivative Works; or,
          within a display generated by the Derivative Works, if and
          wherever such third-party notices normally appear. The contents
          of the NOTICE file are for informational purposes only and
          do not modify the License. You may add Your own attribution
          notices within Derivative Works that You distribute, alongside
          or as an addendum to the NOTICE text from the Work, provided
          that such additional attribution notices cannot be construed
          as modifying the License.

      You may add Your own copyright statement to Your modifications and
      may provide additional or different license terms and conditions
      for use, reproduction, or distribution of Your modifications, or
      for any such Derivative Works as a whole, provided Your use,
      reproduction, and distribution of the Work otherwise complies with
      the conditions stated in this License.

   5. Submission of Contributions. Unless You explicitly state otherwise,
      any Contribution intentionally submitted for inclusion in the Work
      by You to the Licensor shall be under the terms and conditions of
      this License, without any additional terms or conditions.
      Notwithstanding the above, nothing herein supersede or modify
      the terms of any separate license agreement you may have executed
      with Licensor regarding such Contributions.

   6. Trademarks. This License does not grant permission to use the trade
      names, trademarks, service marks, or product names of the Licensor,
      except as required for reasonable and customary use in describing the
      origin of the Work and reproducing the content of the NOTICE file.

   7. Disclaimer of Warranty. Unless required by applicable law or
      agreed to in writing, Licensor provides the Work (and each
      Contributor provides its Contributions) on an "AS IS" BASIS,
      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
      implied, including, without limitation, any warranties or conditions
      of TITLE, NON-INFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A
      PARTICULAR PURPOSE. You are solely responsible for determining the
      appropriateness of using or redistributing the Work and assume any
      risks associated with Your exercise of permissions under this License.

   8. Limitation of Liability. In no event and under no legal theory,
      whether in tort (including negligence), contract, or otherwise,
      unless required by applicable law (such as deliberate and grossly
      negligent acts) or agreed to in writing, shall any Contributor be
      liable to You for damages, including any direct, indirect, special,
      incidental, or consequential damages of any character arising as a
      result of this License or out of the use or inability to use the
      Work (including but not limited to damages for loss of goodwill,
      work stoppage, computer failure or malfunction, or any and all
      other commercial damages or losses), even if such Contributor
      has been advised of the possibility of such damages.

   9. Accepting Warranty or Additional Liability. While redistributing
      the Work or Derivative Works thereof, You may choose to offer,
      and charge a fee for, acceptance of support, warranty, indemnity,
      or other liability obligations and/or rights consistent with this
      License. However, in accepting such obligations, You may act only
      on Your own behalf and on Your sole responsibility, not on behalf
      of any other Contributor, and only if You agree to indemnify,
      defend, and hold each Contributor harmless for any liability
      incurred by, or claims asserted against, such Contributor by reason
      of your accepting any such warranty or additional liability.

   END OF TERMS AND CONDITIONS

   APPENDIX: How to apply the Apache License to your work.

      To apply the Apache License to your work, attach the following
      boilerplate notice, with the fields enclosed by brackets "[]"
      replaced with your own identifying information. (Don't include
      the brackets!)  The text should be enclosed in the appropriate
      comment syntax for the file format. We also recommend that a
      file or class name and description of purpose be included on the
      same "printed page" as the copyright notice for easier
      identification within third-party archives.

   Copyright 2011 The Permanent Marker Project Authors (Font Diner)

   Licensed under the Apache License, Version 2.0 (the "License");
   you may not use this file except in compliance with the License.
   You may obtain a copy of the License at

       http://www.apache.org/licenses/LICENSE-2.0

   Unless required by applicable law or agreed to in writing, software
   distributed under the License is distributed on an "AS IS" BASIS,
   WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
   See the License for the specific language governing permissions and
   limitations under the License.''';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, child) {
        
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        
        final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
        final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
        final Color subTextColor = isPremiumBlack ? (isDark ? Colors.grey : Colors.grey.shade600) : scheme.onSurfaceVariant;
        final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF141414) : Colors.white) : scheme.surfaceContainer;
        final Color dialogBg = isPremiumBlack ? (isDark ? const Color(0xFF121212) : Colors.white) : scheme.surfaceContainerHigh;
        final Color dividerColor = isPremiumBlack ? (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05)) : scheme.outlineVariant.withValues(alpha: 0.5);

        final Color activeToggleColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
        final Color activeThumbColor = isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;
        final Color inactiveTrackColor = isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade300;

        final String? avatarPath = widget.appState.effectiveProfileImagePath;
        final String? remotePhoto = widget.appState.googleAccountPhotoUrl;
        final bool hasLocalAvatar = avatarPath != null && avatarPath.isNotEmpty;
        final bool hasRemoteAvatar =
            !hasLocalAvatar && remotePhoto != null && remotePhoto.isNotEmpty;
        final String displayName = widget.appState.effectiveDisplayName;
        final String? gmailEmail = widget.appState.googleAccountEmail;
        final double topPadding = MediaQuery.paddingOf(context).top + 80.0;

        return Scaffold(
          backgroundColor: bgColor,
          body: Stack(
            children: [
              Positioned.fill(
                child: ListView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  cacheExtent: 350,
                  padding: EdgeInsets.only(top: topPadding, bottom: 40, left: 20, right: 20),
                  children: [
                    const SizedBox(height: 16),

                    RepaintBoundary(
                      child: CraftGlowBorderCard(
                        key: const Key('settings_profile_glow'),
                        accentColor: (useMaterialYou || !isPremiumBlack)
                            ? scheme.primary
                            : (isDark ? Colors.white : Colors.black),
                        borderRadius: BorderRadius.circular(24),
                        child: BouncingWidget(
                          key: const Key('settings_profile_card'),
                          pressedScale: 0.985,
                          releaseOvershoot: 1.0,
                          onTap: () => Navigator.push(
                            context,
                            buildSlidePageRoute(
                              builder: (_) => ProfileAndBodySettingsPage(
                                appState: widget.appState,
                                onPickAvatar: () => _pickAndCropProfileImage(isDark),
                                onEditName: () => _showEditNameDialog(
                                  context,
                                  isDark,
                                  dialogBg,
                                  textColor,
                                  subTextColor,
                                  dividerColor,
                                ),
                              ),
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: !isDark && isPremiumBlack
                                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                                  : const [],
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 32,
                                  backgroundColor: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.06),
                                  backgroundImage: hasLocalAvatar
                                      ? ResizeImage(FileImage(File(avatarPath)), width: 180)
                                      : (hasRemoteAvatar
                                          ? ResizeImage(NetworkImage(remotePhoto), width: 180)
                                          : null),
                                  child: (!hasLocalAvatar && !hasRemoteAvatar)
                                      ? Icon(Icons.person_rounded, color: subTextColor, size: 32)
                                      : null,
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (gmailEmail != null && gmailEmail.trim().isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          gmailEmail.trim(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: subTextColor, fontSize: 12.5),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    _buildSectionLabel('Appearance', subTextColor),
                    RepaintBoundary(
                      child: Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: !isDark && isPremiumBlack ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                      ),
                      child: Column(
                        children: [
                          BouncingWidget(
                            pressedScale: 0.985,
                            releaseOvershoot: 1.0,
                            onTap: () => widget.appState.toggleTheme(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Icon(
                                          isDark ? Icons.dark_mode : Icons.light_mode_rounded,
                                          color: textColor,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text(
                                            'Dark Mode',
                                            style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  CupertinoSwitch(
                                    value: widget.appState.isDarkMode,
                                    activeTrackColor: activeToggleColor,
                                    thumbColor: activeThumbColor,
                                    inactiveTrackColor: inactiveTrackColor,
                                    onChanged: (value) => widget.appState.toggleTheme(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Divider(height: 1, color: dividerColor, indent: 54),
                          
                          BouncingWidget(
                            pressedScale: 0.985,
                            releaseOvershoot: 1.0,
                            onTap: () => widget.appState.toggleMaterialYou(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Icon(Icons.color_lens, color: textColor, size: 22),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Material You',
                                                style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                'Use system wallpaper colors',
                                                style: TextStyle(color: subTextColor, fontSize: 12),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  CupertinoSwitch(
                                    value: useMaterialYou,
                                    activeTrackColor: activeToggleColor,
                                    thumbColor: activeThumbColor,
                                    inactiveTrackColor: inactiveTrackColor,
                                    onChanged: (value) => widget.appState.toggleMaterialYou(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          
                          AnimatedSize(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            clipBehavior: Clip.hardEdge,
                            child: !useMaterialYou 
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Divider(height: 1, color: dividerColor, indent: 54),
                                    Builder(
                                      builder: (presetRowCtx) {
                                        return BouncingWidget(
                                          onTap: () => Navigator.push(
                                            context,
                                            buildSlidePageRoute(
                                              builder: (context) => ThemeSelectionPage(appState: widget.appState),
                                            ),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                            child: Row(
                                              children: [
                                                Icon(Icons.palette, color: textColor, size: 22),
                                                const SizedBox(width: 14),
                                                Text('Theme Presets', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Row(
                                                    mainAxisAlignment: MainAxisAlignment.end,
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          appThemePresets
                                                              .firstWhere(
                                                                (p) => p.id == widget.appState.themePresetId,
                                                                orElse: () => appThemePresets.first,
                                                              )
                                                              .name, 
                                                          style: TextStyle(color: subTextColor, fontSize: 13.5),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                                    ],
                                                  ),
                                                )
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                          ),
                          Divider(height: 1, color: dividerColor, indent: 54),
                          Builder(
                            builder: (liveRowCtx) {
                              final Color livePreview = widget.appState.resolveLiveIndicatorColor(context);
                              return BouncingWidget(
                                onTap: () => _showLiveIndicatorColorDialog(
                                  context,
                                  isDark,
                                  isPremiumBlack,
                                  scheme,
                                  dialogBg,
                                  cardColor,
                                  textColor,
                                  subTextColor,
                                  anchorContext: liveRowCtx,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: Center(
                                          child: LivePulseDot(
                                            color: livePreview,
                                            size: 10,
                                            isAnimating: false,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Text('Live Indicator', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                      ),
                                      const SizedBox(width: 10),
                                      MicroValueSwitcher(
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          widget.appState.liveIndicatorColorName,
                                          key: ValueKey('live_clr_${widget.appState.liveIndicatorColorName}'),
                                          style: TextStyle(color: subTextColor, fontSize: 13.5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: dividerColor, indent: 54),
                          Builder(
                            builder: (_) {
                              final currentIcon = AppIconService.optionForId(widget.appState.appIconId);
                              return BouncingWidget(
                                onTap: () => Navigator.push(
                                  context,
                                  buildSlidePageRoute(
                                    builder: (_) => AppIconPickerPage(
                                      appState: widget.appState,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  child: Row(
                                    children: [
                                      Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(7),
                                          border: Border.all(
                                            color: isDark
                                                ? Colors.white.withValues(alpha: 0.14)
                                                : Colors.black.withValues(alpha: 0.14),
                                            width: 0.7,
                                          ),
                                        ),
                                        child: MicroValueSwitcher(
                                          alignment: Alignment.center,
                                          child: ClipRRect(
                                            key: ValueKey('app_ico_img_${currentIcon.id}'),
                                            borderRadius: BorderRadius.circular(6),
                                              child: Image.asset(
                                                currentIcon.assetPath,
                                                width: 22,
                                                height: 22,
                                                fit: BoxFit.cover,
                                                cacheWidth: 96,
                                                gaplessPlayback: true,
                                              ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Text('App Icon', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                      ),
                                      const SizedBox(width: 10),
                                      MicroValueSwitcher(
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          currentIcon.name,
                                          key: ValueKey('app_ico_name_${currentIcon.id}'),
                                          style: TextStyle(color: subTextColor, fontSize: 13.5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: dividerColor, indent: 54),
                          Builder(
                            builder: (context) {
                              final bool frostedEnabled = widget.appState.frostedBlurEnabled;
                              final double blurIntensity = widget.appState.blurIntensity;
                              final Color sliderThumbColor =
                                  (isPremiumBlack && activeToggleColor == Colors.white)
                                      ? Colors.white
                                      : activeToggleColor;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BouncingWidget(
                                    pressedScale: 0.985,
                                    releaseOvershoot: 1.0,
                                    onTap: () => widget.appState.toggleFrostedBlur(),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                                      child: Row(
                                        children: [
                                          Icon(Icons.blur_on_rounded, color: textColor, size: 22),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Frosted Glass',
                                                  style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                                                ),
                                                const SizedBox(height: 1),
                                                Text(
                                                  'GPU-light blur for bars & HUD',
                                                  style: TextStyle(color: subTextColor, fontSize: 12),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          CupertinoSwitch(
                                            key: const Key('frosted_blur_switch'),
                                            value: frostedEnabled,
                                            activeTrackColor: activeToggleColor,
                                            thumbColor: activeThumbColor,
                                            inactiveTrackColor: inactiveTrackColor,
                                            onChanged: (_) => widget.appState.toggleFrostedBlur(),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutCubic,
                                    clipBehavior: Clip.hardEdge,
                                    child: frostedEnabled
                                        ? Padding(
                                            padding: const EdgeInsets.only(left: 54, right: 18, bottom: 12),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Text(
                                                      'Blur Intensity',
                                                      style: TextStyle(
                                                        color: subTextColor,
                                                        fontSize: 13.5,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                    Text(
                                                      '${(blurIntensity * 100).round()}%',
                                                      key: const Key('blur_intensity_value'),
                                                      style: TextStyle(
                                                        color: textColor,
                                                        fontSize: 13.5,
                                                        fontWeight: FontWeight.w700,
                                                        fontFeatures: const [FontFeature.tabularFigures()],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                SliderTheme(
                                                  data: SliderTheme.of(context).copyWith(
                                                    trackHeight: 4,
                                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                                                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
                                                    activeTrackColor: activeToggleColor,
                                                    inactiveTrackColor: inactiveTrackColor,
                                                    thumbColor: sliderThumbColor,
                                                    overlayColor: activeToggleColor.withValues(alpha: 0.14),
                                                  ),
                                                  child: Slider(
                                                    key: const Key('frosted_blur_slider'),
                                                    value: blurIntensity.clamp(0.15, 1.0),
                                                    min: 0.15,
                                                    max: 1.0,
                                                    onChanged: (value) => widget.appState.setBlurIntensity(value),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              );
                            },
                          ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // LAYOUT (CONSOLIDATED HOMESCREEN & NAVIGATION PAGES)
                    _buildSectionLabel('Layout', subTextColor),
                    RepaintBoundary(
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: !isDark && isPremiumBlack
                              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                              : [],
                        ),
                        child: Column(
                          children: [
                            BouncingWidget(
                              key: const Key('settings_homescreen_row'),
                              onTap: () => Navigator.push(
                                context,
                                buildSlidePageRoute(
                                  builder: (_) => HomescreenSettingsPage(
                                    appState: widget.appState,
                                    onReorderWidgets: (orderCtx) =>
                                        _showReorderWidgetsDialog(
                                      context: orderCtx,
                                      dialogBg: dialogBg,
                                      textColor: textColor,
                                      subTextColor: subTextColor,
                                      anchorContext: orderCtx,
                                    ),
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 14),
                                child: Row(
                                  children: [
                                    Icon(Icons.dashboard_customize_outlined,
                                        color: textColor, size: 22),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        'Homescreen',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'Widgets & order',
                                      style: TextStyle(
                                          color: subTextColor, fontSize: 13),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_ios,
                                        color: subTextColor, size: 15),
                                  ],
                                ),
                              ),
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            BouncingWidget(
                              key: const Key('settings_navigation_row'),
                              onTap: () => Navigator.push(
                                context,
                                buildSlidePageRoute(
                                  builder: (_) => NavigationSettingsPage(
                                    appState: widget.appState,
                                    onReorderTabs: (orderCtx) =>
                                        _showReorderNavTabsDialog(
                                      context: orderCtx,
                                      dialogBg: dialogBg,
                                      textColor: textColor,
                                      subTextColor: subTextColor,
                                      anchorContext: orderCtx,
                                    ),
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 14),
                                child: Row(
                                  children: [
                                    Icon(Icons.view_carousel_outlined,
                                        color: textColor, size: 22),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        'Navigation Pages',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      () {
                                        int count = 1;
                                        if (widget.appState.showRunningTab) count++;
                                        if (widget.appState.showNutritionTab) count++;
                                        if (widget.appState.showMeasurementsTab) count++;
                                        if (widget.appState.showProgressTab) count++;
                                        return '$count tabs active';
                                      }(),
                                      style: TextStyle(
                                          color: subTextColor, fontSize: 13),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_ios,
                                        color: subTextColor, size: 15),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // AI FEATURES (OFF BY DEFAULT - ONLINE OPT-IN)
                    _buildSectionLabel('AI Features', subTextColor),
                    RepaintBoundary(
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: !isDark && isPremiumBlack
                              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                              : [],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Builder(
                              builder: (aiToggleCtx) {
                                final bool aiOn = widget.appState.aiAgentEnabled;
                                return _buildHomescreenToggleRow(
                                  key: const Key('settings_toggle_ai_agent'),
                                  icon: Icons.auto_awesome_rounded,
                                  title: 'AI Features (Uses Data)',
                                  value: aiOn,
                                  onToggle: () async {
                                    if (aiOn) {
                                      widget.appState.disableAiAgent();
                                    } else {
                                      final bool ok = await showAiEnableWarningDialog(
                                        context: context,
                                        appState: widget.appState,
                                        anchorContext: aiToggleCtx,
                                      );
                                      if (ok && mounted) {
                                        widget.appState.enableAiAgentWithConsent();
                                      }
                                    }
                                  },
                                  textColor: textColor,
                                  activeToggleColor: activeToggleColor,
                                  activeThumbColor: activeThumbColor,
                                  inactiveTrackColor: inactiveTrackColor,
                                );
                              },
                            ),
                            if (widget.appState.aiAgentEnabled) ...[
                              Divider(height: 1, color: dividerColor, indent: 54),
                              Builder(
                                builder: (_) {
                                  final int keyCount = AiProvider.values
                                      .where((p) => GeminiWorkoutAgent
                                          .apiKeyFor(widget.appState, p)
                                          .isNotEmpty)
                                      .length;
                                  final String summary = keyCount > 0
                                      ? '$keyCount ${keyCount == 1 ? "key" : "keys"} · ${GeminiWorkoutAgent.effectiveModelFor(widget.appState).label}'
                                      : 'Add API key';
                                  return BouncingWidget(
                                    key: const Key('settings_manage_ai_btn'),
                                    onTap: () => Navigator.push(
                                      context,
                                      buildSlidePageRoute(
                                        builder: (_) => AiSettingsPage(
                                          appState: widget.appState,
                                        ),
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 18, vertical: 14),
                                      child: Row(
                                        children: [
                                          Icon(Icons.tune_rounded,
                                              color: textColor, size: 22),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Text(
                                              'API Keys & Model',
                                              style: TextStyle(
                                                color: textColor,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Flexible(
                                            child: Text(
                                              summary,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: keyCount > 0
                                                    ? subTextColor
                                                    : const Color(0xFFF59E0B),
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(Icons.arrow_forward_ios,
                                              color: subTextColor, size: 15),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // HEALTH SYNC (Body Measurements, Calorie Profile & Gender live under Profile & Body)
                    _buildSectionLabel('Health', subTextColor),
                    RepaintBoundary(
                      child: Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: !isDark && isPremiumBlack ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                      ),
                      child: Column(
                        children: [
                          Builder(
                            builder: (healthCtx) {
                              final bool hcOn = widget.appState.healthConnectEnabled;
                              final Color liveColor = widget.appState.resolveLiveIndicatorColor(context);
                              return BouncingWidget(
                                onTap: () => Navigator.push(
                                  context,
                                  buildSlidePageRoute(
                                    builder: (context) => GoogleHealthPage(appState: widget.appState),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  child: Row(
                                    children: [
                                      HealthHeartIcon(size: 22, color: textColor),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Text(
                                          'Google Health',
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (hcOn) ...[
                                        LivePulseDot(
                                          color: liveColor,
                                          size: 6.5,
                                          isAnimating: widget.appState.isSyncingHealth,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Connected',
                                          style: TextStyle(
                                            color: liveColor,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ] else
                                        Text(
                                          'Connect',
                                          style: TextStyle(color: subTextColor, fontSize: 13.5),
                                        ),
                                      const SizedBox(width: 8),
                                      Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    _buildSectionLabel('Cloud & Backup', subTextColor),
                    RepaintBoundary(
                      child: Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: !isDark && isPremiumBlack ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                      ),
                      child: Column(
                        children: [
                          Builder(
                            builder: (driveCtx) {
                              final bool isSignedIn = widget.appState.isGoogleSignedIn;
                              final Color liveColor = widget.appState.resolveLiveIndicatorColor(context);
                              final String driveSub = isSignedIn
                                  ? (widget.appState.lastDriveBackupTime != null
                                      ? '${widget.appState.googleAccountEmail} • ${_formatBackupAgo(widget.appState.lastDriveBackupTime!)}'
                                      : widget.appState.googleAccountEmail!)
                                  : 'Cloud backup & Gmail profile sync';
                              return BouncingWidget(
                                onTap: () => _showGoogleDriveDialog(
                                  context: context,
                                  isDark: isDark,
                                  useMaterialYou: useMaterialYou,
                                  scheme: scheme,
                                  dialogBg: dialogBg,
                                  cardColor: cardColor,
                                  textColor: textColor,
                                  subTextColor: subTextColor,
                                  anchorContext: driveCtx,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isSignedIn ? Icons.cloud_done_outlined : Icons.cloud_outlined,
                                        color: isSignedIn ? liveColor : textColor,
                                        size: 22,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('Google Drive Backup', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                            const SizedBox(height: 2),
                                            Text(
                                              driveSub,
                                              style: TextStyle(color: subTextColor, fontSize: 12.5),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: dividerColor, indent: 54),
                          BouncingWidget(
                            onTap: () async {
                              if (_isFileBackupBusy) return;
                              _isFileBackupBusy = true;
                              try {
                                await widget.appState.exportData();
                              } finally {
                                _isFileBackupBusy = false;
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              child: Row(
                                children: [
                                  Icon(Icons.upload, color: textColor, size: 22),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Export Data', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 2),
                                        Text('Full .json backup including gym days & runs', style: TextStyle(color: subTextColor, fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                ],
                              ),
                            ),
                          ),
                          Divider(height: 1, color: dividerColor, indent: 54),
                          BouncingWidget(
                            onTap: () async {
                              if (_isFileBackupBusy) return;
                              final bool confirmed = await _confirmRestoreAction(
                                context,
                                title: 'Import Backup?',
                                message: 'Importing a backup file will replace your current workouts, runs, measurements, and settings.',
                                dialogBg: dialogBg,
                                textColor: textColor,
                                subTextColor: subTextColor,
                              );
                              if (!confirmed || !mounted) return;
                              _isFileBackupBusy = true;
                              try {
                                await widget.appState.importData();
                              } finally {
                                _isFileBackupBusy = false;
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              child: Row(
                                children: [
                                  Icon(Icons.download, color: textColor, size: 22),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Import Data', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 2),
                                        Text('Restore workouts, attendance & settings from .json', style: TextStyle(color: subTextColor, fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                ],
                              ),
                            ),
                          ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    _buildSectionLabel('Support', subTextColor),
                    RepaintBoundary(
                      child: Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: !isDark && isPremiumBlack ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                      ),
                      child: Column(
                        children: [
                          Builder(
                            builder: (guideCtx) {
                              return BouncingWidget(
                                onTap: () => Navigator.push(
                                  context,
                                  buildSlidePageRoute(
                                    builder: (context) => GuidePage(appState: widget.appState),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  child: Row(
                                    children: [
                                      Icon(Icons.menu_book_rounded, color: textColor, size: 22),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('How to use the app', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                            const SizedBox(height: 2),
                                            Text('Features, rest timer & gesture guide', style: TextStyle(color: subTextColor, fontSize: 12.5)),
                                          ],
                                        ),
                                      ),
                                      Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: dividerColor, indent: 54),
                          BouncingWidget(
                            onTap: _launchEmail,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              child: Row(
                                children: [
                                  Icon(Icons.mail_rounded, color: textColor, size: 22),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Contact Developer', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 2),
                                        Text('Report bugs or request features', style: TextStyle(color: subTextColor, fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                ],
                              ),
                            ),
                          ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    _buildSectionLabel('About', subTextColor),
                    RepaintBoundary(
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: !isDark && isPremiumBlack ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(13),
                                        child: Image.asset(
                                          AppIconService.optionForId(widget.appState.appIconId).assetPath,
                                          width: 52,
                                          height: 52,
                                          fit: BoxFit.cover,
                                          cacheWidth: 140,
                                          gaplessPlayback: true,
                                          errorBuilder: (context, error, stackTrace) => Container(
                                            width: 52, height: 52, color: isDark ? Colors.white12 : Colors.black12,
                                            child: Icon(Icons.fitness_center, color: textColor),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('My Workout', style: TextStyle(color: textColor, fontSize: 19, fontWeight: FontWeight.bold)),
                                            const SizedBox(height: 2),
                                            ValueListenableBuilder<String>(
                                              valueListenable: _appVersionNotifier,
                                              builder: (context, version, _) => Text(
                                                '$version · by Chathushka Imasara',
                                                style: TextStyle(color: subTextColor, fontSize: 13),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildAboutActionChip(
                                          icon: Icons.code_rounded,
                                          label: 'GitHub',
                                          isDark: isDark,
                                          textColor: textColor,
                                          onTap: () => _launchUrl('https://github.com/chathushkaimasara/My-Workouts'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildAboutActionChip(
                                          icon: Icons.send_rounded,
                                          label: 'Telegram',
                                          isDark: isDark,
                                          textColor: textColor,
                                          onTap: () => _launchUrl('https://t.me/myworkoutsapp'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildAboutActionChip(
                                          icon: Icons.favorite_border_rounded,
                                          label: 'Ko-fi',
                                          isDark: isDark,
                                          textColor: textColor,
                                          onTap: () => _launchUrl('https://ko-fi.com/chathushkaimasara#payment-widget'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            BouncingWidget(
                              key: const Key('settings_website_shortcut'),
                              onTap: () => _launchUrl('https://chathushkaimasara.github.io/My-Workouts-Site/'),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                child: Row(
                                  children: [
                                    Icon(Icons.public_rounded, color: textColor, size: 22),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Official Website', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                          const SizedBox(height: 2),
                                          Text('chathushkaimasara.github.io/My-Workouts-Site', style: TextStyle(color: subTextColor, fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.open_in_new, color: subTextColor, size: 17),
                                  ],
                                ),
                              ),
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            Builder(
                              builder: (licCtx) {
                                return BouncingWidget(
                                  onTap: () => Navigator.push(
                                    context,
                                    buildSlidePageRoute(
                                      builder: (context) => AppLicensesPage(appState: widget.appState),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                    child: Row(
                                      children: [
                                        Icon(Icons.gavel, color: textColor, size: 22),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text('App Licenses', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                        ),
                                        Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            Builder(
                              builder: (fontLicCtx) {
                                return BouncingWidget(
                                  onTap: () => _showFontLicenseDialog(
                                    context,
                                    dialogBg,
                                    textColor,
                                    subTextColor,
                                    anchorContext: fontLicCtx,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                    child: Row(
                                      children: [
                                        Icon(Icons.font_download, color: textColor, size: 22),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text('Font License', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                        ),
                                        Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            Builder(
                              builder: (legalCtx) {
                                return BouncingWidget(
                                  onTap: () => Navigator.push(
                                    context,
                                    buildSlidePageRoute(
                                      builder: (context) => LegalCompliancePage(appState: widget.appState),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                    child: Row(
                                      children: [
                                        Icon(Icons.policy_outlined, color: textColor, size: 22),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('Privacy, Terms & Legal', style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                                              const SizedBox(height: 2),
                                              Text('Health disclaimer, map & trademark notices', style: TextStyle(color: subTextColor, fontSize: 12.5)),
                                            ],
                                          ),
                                        ),
                                        Icon(Icons.arrow_forward_ios, color: subTextColor, size: 15),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AppFrostedSurface(
                  enabled: widget.appState.frostedBlurEnabled,
                  intensity: widget.appState.blurIntensity,
                  baseColor: bgColor.withValues(alpha: 0.94),
                  isDark: isDark,
                  border: widget.appState.frostedBlurEnabled
                      ? Border(
                          bottom: BorderSide(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
                            width: 0.6,
                          ),
                        )
                      : null,
                  padding: EdgeInsets.only(
                    top: MediaQuery.paddingOf(context).top + 10,
                    left: 20, 
                    right: 20,
                    bottom: 15,
                  ),
                  child: Row(
                    children: [
                      BouncingWidget(
                        onTap: () => Navigator.pop(context),
                        child: CircleAvatar(
                          radius: 20, 
                          backgroundColor: cardColor, 
                          child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18)
                        ),
                      ),
                      const SizedBox(width: 15),
                      Text('Settings', style: TextStyle(color: textColor, fontSize: 32, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),

            ],
          ),
        );
      },
    );
  }
  Widget _buildSectionLabel(String title, Color subTextColor) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: subTextColor,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    );
  }

  Widget _buildAboutActionChip({
    required IconData icon,
    required String label,
    required bool isDark,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return BouncingWidget(
      pressedScale: 0.94,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: textColor.withValues(alpha: isDark ? 0.08 : 0.05),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: textColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showReorderWidgetsDialog({
    required BuildContext context,
    required Color dialogBg,
    required Color textColor,
    required Color subTextColor,
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: PopupStaggerItem(
          index: 0,
          child: Text(
            'Reorder Widgets',
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
        ),
        content: PopupStaggerItem(
          index: 1,
          child: SizedBox(
            width: 300,
            height: 185,
            child: ListenableBuilder(
              listenable: widget.appState,
              builder: (context, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hold and drag handles to change Home widget order.',
                      style: TextStyle(color: subTextColor, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ReorderableListView(
                        proxyDecorator: (child, index, animation) =>
                            Material(color: Colors.transparent, child: child),
                        onReorder: widget.appState.reorderHomeWidgets,
                        children: widget.appState.homeWidgetOrder.map((item) {
                          final String title = item == 'quote'
                              ? 'Motivational Quote'
                              : (item == 'calendar' ? 'Calendar' : 'Rest Timer');
                          final IconData icon = item == 'quote'
                              ? Icons.format_quote
                              : (item == 'calendar' ? Icons.calendar_month : Icons.timer_outlined);
                          return ListTile(
                            key: ValueKey('reorder_dlg_$item'),
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(icon, color: textColor.withValues(alpha: 0.7)),
                            title: Text(
                              title,
                              style: TextStyle(color: textColor, fontWeight: FontWeight.w500),
                            ),
                            trailing: Icon(Icons.drag_indicator, color: subTextColor),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        actions: [
          BouncingWidget(
            onTap: () => Navigator.pop(dialogCtx),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Done', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  void _showReorderNavTabsDialog({
    required BuildContext context,
    required Color dialogBg,
    required Color textColor,
    required Color subTextColor,
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog<void>(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: PopupStaggerItem(
          index: 0,
          child: Text(
            'Reorder Tabs',
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
        ),
        content: PopupStaggerItem(
          index: 1,
          child: SizedBox(
            width: 300,
            height: 295,
            child: ListenableBuilder(
              listenable: widget.appState,
              builder: (context, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hold and drag to rearrange navigation bar pages.',
                      style: TextStyle(color: subTextColor, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ReorderableListView(
                        proxyDecorator: (child, index, animation) =>
                            Material(color: Colors.transparent, child: child),
                        onReorder: widget.appState.reorderNavTabs,
                        children: widget.appState.navTabOrder.map((id) {
                          final (String title, IconData icon) = switch (id) {
                            'running' => ('My Running', Icons.directions_run_rounded),
                            'nutrition' => ('My Nutrition', Icons.restaurant_rounded),
                            'measurements' => ('My Body', Icons.straighten),
                            'progress' => ('My Progress', Icons.show_chart_rounded),
                            _ => ('My Workouts', Icons.fitness_center_rounded),
                          };
                          return ListTile(
                            key: ValueKey('reorder_nav_$id'),
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(icon, color: textColor.withValues(alpha: 0.78)),
                            title: Text(
                              title,
                              style: TextStyle(color: textColor, fontWeight: FontWeight.w500),
                            ),
                            trailing: Icon(Icons.drag_indicator, color: subTextColor),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        actions: [
          BouncingWidget(
            onTap: () => Navigator.pop(dialogCtx),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text('Done', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomescreenToggleRow({
    Key? key,
    required IconData icon,
    required String title,
    required bool value,
    required VoidCallback onToggle,
    required Color textColor,
    required Color activeToggleColor,
    required Color activeThumbColor,
    required Color inactiveTrackColor,
  }) {
    return BouncingWidget(
      key: key,
      pressedScale: 0.985,
      releaseOvershoot: 1.0,
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(icon, color: textColor, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            CupertinoSwitch(
              value: value,
              activeTrackColor: activeToggleColor,
              thumbColor: activeThumbColor,
              inactiveTrackColor: inactiveTrackColor,
              onChanged: (_) => onToggle(),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// CUSTOM GUIDE PAGE WITH FULL RECENT FEATURE MANUAL
// ---------------------------------------------------------
class GuidePage extends StatelessWidget {
  final WorkoutState appState;
  const GuidePage({super.key, required this.appState});

  Widget _buildSectionTitle(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(top: 26.0, bottom: 12.0),
      child: Text(title, style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildGuideItem(IconData icon, String title, String description, Color textColor, Color subTextColor, Color cardColor, bool isDark, bool isPremiumBlack) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: !isDark && isPremiumBlack ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: textColor, size: 26),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text(description, style: TextStyle(color: subTextColor, fontSize: 13.5, height: 1.48)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = appState.isDarkMode;
    final bool useMaterialYou = appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack = !useMaterialYou && appState.themePresetId == 'default_black';

    final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
    final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
    final Color subTextColor = isPremiumBlack ? (isDark ? Colors.grey : Colors.grey.shade600) : scheme.onSurfaceVariant;
    final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF141414) : Colors.white) : scheme.surfaceContainer;

    final double topPadding = MediaQuery.of(context).padding.top + 82.0;

    final List<Widget> guideItems = [
      // 1. WORKOUTS & SCHEDULE
      _buildSectionTitle('Workouts & Schedule', textColor),
      _buildGuideItem(Icons.add_box_rounded, 'Adding a Workout Day', 'Tap the "+" button on the home screen to create a routine day (Push, Pull, Legs, Cardio, etc.) and mark attendance in one tap with Gym Today.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.swipe_rounded, 'Day Card Actions & Weekly Schedule', 'Press and hold any workout day card to rename it, log a quick weight record, set & crop a background photo, pin it to the top, assign Mon-Sun days, or delete it.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.calendar_today_rounded, 'Calendar Day Sorting & Sessions', 'Tap any date in the home calendar to smoothly move workouts scheduled for that day to the top (toggleable in Settings > Homescreen). Inside any day, tap "Start Session" to time your workout and estimate calories burned.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),

      // 2. INSIDE THE GYM
      _buildSectionTitle('Inside the Gym', textColor),
      _buildGuideItem(Icons.fitness_center_rounded, '122-Exercise Database, Animations & Smart Search', 'Tap "+" to browse 122 built-in exercises with Male/Female animated previews. When adding an exercise, typing automatically floats History and typo-tolerant similar-word suggestions above the dialog—staying uncluttered while empty.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.touch_app_rounded, 'Long-Press Menu & Drag Reordering', 'Hold an exercise row to keep open its quick menu with animation preview (for matched database lifts), All-Time High, Weight record, Rename, and Remove. Hold and drag past a short distance to reorder rows cleanly.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.timer_outlined, 'Active Rest Pill & Live Notification', 'Checking off a set launches the floating Active Rest pill with "+15s" and Skip controls, synchronized with Android\'s ongoing Live Notification.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),

      // 3. MY NUTRITION & AI FOOD SCANNER
      _buildSectionTitle('My Nutrition & Hydration', textColor),
      _buildGuideItem(Icons.restaurant_rounded, 'Calories, Macros & Quick Date Jump', 'Track Breakfast, Lunch, Dinner, and Snacks with automatic protein/carb/fat goals for cut, maintain, or bulk. Tap the day pill at the top to jump straight to any date on the calendar.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.water_drop_outlined, 'Protein & Water Trackers', 'Log quick protein boosts (+10g/+25g/+40g/custom) with a weekly goal streak, and track daily hydration with quick buttons plus a customizable Daily Water Target.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.center_focus_strong_rounded, 'Bottom-Right AI Food Scanner', 'With AI Features enabled, tap the square scanner button at the bottom right of My Nutrition to snap or pick a meal photo. Supported vision models auto-count items and estimate calories & macros; text-only models are flagged clearly.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),

      // 4. OPTIONAL AI FEATURES (OFFLINE BY DEFAULT)
      _buildSectionTitle('AI Features (Optional)', textColor),
      _buildGuideItem(Icons.auto_awesome_rounded, 'Adaptive Assistant & Privacy', 'Disabled by default to keep the app offline-first. Enable AI Features in Settings after reading the data-use notice and add your own Gemini, ChatGPT, Claude, or DeepSeek API key. Keys stay strictly on-device and are excluded from all backups.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.tune_rounded, 'Context-Aware Modes & Model Picker', 'The AI assistant adapts to Workouts (build/edit/delete routines), My Running (training advice & pace), and My Nutrition (meal ideas matching macro targets), with a live model picker showing models for every provider key you configure.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),

      // 5. MY RUNNING & MY BODY
      _buildSectionTitle('My Running & My Body', textColor),
      _buildGuideItem(Icons.directions_run_rounded, 'Minimalist Running Header & Multi-Provider Maps', 'Open Run Controls from the top pill to toggle GPS/Map vs Indoor Timer mode, distance goals (km/mi), and map providers (OpenStreetMap, HOT OSM, OpenTopoMap, CARTO).', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.accessibility_new_rounded, 'Global Gender & Interactive Body Atlas', 'Choose Male or Female in Settings > Profile & Body to automatically default My Body, exercise animations, and calorie formulas across the app—while keeping manual Male/Female switchers available anywhere.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),

      // 6. SETTINGS, LAYOUT & BACKUPS
      _buildSectionTitle('Layout, Health & Backups', textColor),
      _buildGuideItem(Icons.dashboard_customize_rounded, 'Profile & Body, Homescreen & Navigation Pages', 'Tap the top Settings profile card to edit your photo, name, gender, Body Measurements, and Calorie Profile. Use Settings > Layout to toggle/reorder Homescreen widgets and hide or reorder bottom Navigation Pages.', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
      _buildGuideItem(Icons.favorite_border_rounded, 'Google Health, Drive & Local Backups', 'Sync workouts, runs, nutrition, hydration, calories, heart rate, steps, weight, and height via Google Health Connect. Back up everything—including protein, water logs, and gym attendance—via Google Drive or local .json export (AI API keys are always excluded).', textColor, subTextColor, cardColor, isDark, isPremiumBlack),
    ];

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(top: topPadding, bottom: 60, left: 20, right: 20),
              itemCount: guideItems.length,
              itemBuilder: (context, index) => guideItems[index],
            ),
          ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppFrostedSurface(
              enabled: appState.frostedBlurEnabled,
              intensity: appState.blurIntensity,
              baseColor: bgColor.withValues(alpha: 0.94),
              isDark: isDark,
              border: appState.frostedBlurEnabled
                  ? Border(
                      bottom: BorderSide(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
                        width: 0.6,
                      ),
                    )
                  : null,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 10,
                left: 20,
                right: 20,
                bottom: 14,
              ),
              child: Row(
                children: [
                  BouncingWidget(
                    onTap: () => Navigator.pop(context),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: cardColor,
                      child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      'How to Use',
                      style: TextStyle(color: textColor, fontSize: 30, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

// ---------------------------------------------------------
// PRIVACY, DISCLAIMERS & LEGAL NOTICES PAGE
// ---------------------------------------------------------
class LegalCompliancePage extends StatelessWidget {
  final WorkoutState appState;
  const LegalCompliancePage({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final bool isDark = appState.isDarkMode;
    final bool useMaterialYou = appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack = !useMaterialYou && appState.themePresetId == 'default_black';

    final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
    final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
    final Color subTextColor = isPremiumBlack ? (isDark ? Colors.grey.shade400 : Colors.grey.shade700) : scheme.onSurfaceVariant;
    final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF141414) : Colors.white) : scheme.surfaceContainer;
    final double topPadding = MediaQuery.of(context).padding.top + 82.0;

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(top: topPadding, bottom: 50, left: 20, right: 20),
              itemCount: AppLegalNotices.sections.length,
              itemBuilder: (context, index) {
                final section = AppLegalNotices.sections[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: !isDark && isPremiumBlack ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(section.title, style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(section.summary, style: TextStyle(color: subTextColor, fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      Text(section.body, style: TextStyle(color: subTextColor, fontSize: 13.5, height: 1.5)),
                    ],
                  ),
                );
              },
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppFrostedSurface(
              enabled: appState.frostedBlurEnabled,
              intensity: appState.blurIntensity,
              baseColor: bgColor.withValues(alpha: 0.94),
              isDark: isDark,
              border: appState.frostedBlurEnabled
                  ? Border(
                      bottom: BorderSide(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
                        width: 0.6,
                      ),
                    )
                  : null,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 10,
                left: 20,
                right: 20,
                bottom: 14,
              ),
              child: Row(
                children: [
                  BouncingWidget(
                    onTap: () => Navigator.pop(context),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: cardColor,
                      child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      'Privacy & Legal',
                      style: TextStyle(color: textColor, fontSize: 28, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

// ---------------------------------------------------------
// CUSTOM APP LICENSES PAGE WITH PRECOMPUTED TEXT & FAST HEADER
// ---------------------------------------------------------
class AppLicensesPage extends StatefulWidget {
  final WorkoutState appState;
  const AppLicensesPage({super.key, required this.appState});

  @override
  State<AppLicensesPage> createState() => _AppLicensesPageState();
}

class _AppLicensesPageState extends State<AppLicensesPage> {
  List<({String packages, String body})> _licenses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    AppLegalNotices.registerAppLicenses();
    _loadLicenses();
  }

  Future<void> _loadLicenses() async {
    try {
      final raw = await LicenseRegistry.licenses.toList();
      final List<({String packages, String body})> formatted = raw
          .map(
            (entry) => (
              packages: entry.packages.join(', '),
              body: entry.paragraphs.map((p) => p.text).join('\n\n'),
            ),
          )
          .toList();
      if (mounted) {
        setState(() {
          _licenses = formatted;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _licenses = const [];
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';

    final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
    final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
    final Color subTextColor = isPremiumBlack ? (isDark ? Colors.grey : Colors.grey.shade600) : scheme.onSurfaceVariant;
    final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF141414) : Colors.white) : scheme.surfaceContainer;
    final Color dividerColor = isPremiumBlack ? (isDark ? Colors.white24 : Colors.black12) : scheme.outlineVariant.withValues(alpha: 0.5);

    final double topPadding = MediaQuery.of(context).padding.top + 82.0;

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: _isLoading
              ? Center(child: CircularProgressIndicator(color: textColor))
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.only(top: topPadding, bottom: 40, left: 20, right: 20),
                  itemCount: _licenses.length,
                  itemBuilder: (context, index) {
                    final entry = _licenses[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.packages,
                            style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            entry.body,
                            style: TextStyle(color: subTextColor, fontSize: 13, height: 1.42),
                          ),
                          const SizedBox(height: 14),
                          Divider(color: dividerColor),
                        ],
                      ),
                    );
                  },
                ),
          ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppFrostedSurface(
              enabled: widget.appState.frostedBlurEnabled,
              intensity: widget.appState.blurIntensity,
              baseColor: bgColor.withValues(alpha: 0.94),
              isDark: isDark,
              border: widget.appState.frostedBlurEnabled
                  ? Border(
                      bottom: BorderSide(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
                        width: 0.6,
                      ),
                    )
                  : null,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 10,
                left: 20,
                right: 20,
                bottom: 14,
              ),
              child: Row(
                children: [
                  BouncingWidget(
                    onTap: () => Navigator.pop(context),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: cardColor,
                      child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      'App Licenses',
                      style: TextStyle(color: textColor, fontSize: 30, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

class _EditNameDialogContent extends StatefulWidget {
  final String initialName;
  final Color dialogBg;
  final Color textColor;
  final Color hintColor;
  final Color underlineColor;
  final ValueChanged<String> onSave;

  const _EditNameDialogContent({
    required this.initialName,
    required this.dialogBg,
    required this.textColor,
    required this.hintColor,
    required this.underlineColor,
    required this.onSave,
  });

  @override
  State<_EditNameDialogContent> createState() => _EditNameDialogContentState();
}

class _EditNameDialogContentState extends State<_EditNameDialogContent> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: PopupStaggerItem(
        index: 0,
        child: Text(
          'Edit Name',
          style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold),
        ),
      ),
      content: PopupStaggerItem(
        index: 1,
        child: TextField(
          controller: _controller,
          style: TextStyle(color: widget.textColor),
          cursorColor: widget.textColor,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Your Name',
            hintStyle: TextStyle(color: widget.hintColor),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.underlineColor)),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.textColor)),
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
            child: Text('Cancel', style: TextStyle(color: widget.hintColor, fontWeight: FontWeight.w600)),
          ),
        ),
        BouncingWidget(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            final String trimmed = _controller.text.trim();
            if (trimmed.isNotEmpty) {
              widget.onSave(trimmed);
            }
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text('Save', style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
}

class _GoogleDriveBackupDialog extends StatefulWidget {
  final WorkoutState appState;
  final Color dialogBg;
  final Color cardColor;
  final Color textColor;
  final Color subTextColor;
  final Color primaryColor;
  final Color invertedColor;

  const _GoogleDriveBackupDialog({
    required this.appState,
    required this.dialogBg,
    required this.cardColor,
    required this.textColor,
    required this.subTextColor,
    required this.primaryColor,
    required this.invertedColor,
  });

  @override
  State<_GoogleDriveBackupDialog> createState() =>
      _GoogleDriveBackupDialogState();
}

class _GoogleDriveBackupDialogState extends State<_GoogleDriveBackupDialog> {
  late final TextEditingController _clientIdCtrl;
  bool _showOAuthSetup = false;

  @override
  void initState() {
    super.initState();
    _clientIdCtrl =
        TextEditingController(text: widget.appState.googleCustomWebClientId);
  }

  @override
  void dispose() {
    _clientIdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (dlgContext, _) {
        final bool signedIn = widget.appState.isGoogleSignedIn;
        final bool busy = widget.appState.isBackingUpToDrive;
        final String? avatarPath = widget.appState.effectiveProfileImagePath;
        final String? photoUrl = widget.appState.googleAccountPhotoUrl;
        final bool hasLocal = avatarPath != null && avatarPath.isNotEmpty;
        final bool hasNet = !hasLocal &&
            photoUrl != null &&
            Uri.tryParse(photoUrl.trim())?.scheme == 'https';

        return AlertDialog(
          backgroundColor: widget.dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Row(
              children: [
                Icon(
                  signedIn ? Icons.cloud_done_outlined : Icons.cloud_outlined,
                  color: widget.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Google Drive Backup',
                    style: TextStyle(
                      color: widget.textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 19,
                    ),
                  ),
                ),
              ],
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PopupStaggerItem(
                    index: 1,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: widget.textColor.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: widget.primaryColor.withValues(alpha: 0.14),
                            backgroundImage: hasLocal
                                ? ResizeImage(FileImage(File(avatarPath)), width: 100)
                                : (hasNet
                                    ? ResizeImage(NetworkImage(photoUrl), width: 100)
                                    : null),
                            child: (!hasLocal && !hasNet)
                                ? Icon(Icons.person_rounded, color: widget.textColor, size: 22)
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  signedIn
                                      ? (widget.appState.googleAccountName ??
                                          widget.appState.effectiveDisplayName)
                                      : 'Not signed in',
                                  style: TextStyle(
                                    color: widget.textColor,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  signedIn
                                      ? widget.appState.googleAccountEmail!
                                      : 'Sign in with Gmail to sync Drive backups & profile',
                                  style: TextStyle(
                                    color: widget.subTextColor,
                                    fontSize: 12,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  PopupStaggerItem(
                    index: 2,
                    child: signedIn
                        ? Row(
                            children: [
                              Expanded(
                                child: BouncingWidget(
                                  pressedScale: 0.95,
                                  onTap: busy
                                      ? null
                                      : () async {
                                          HapticFeedback.mediumImpact();
                                          final res = await widget.appState
                                              .backupToGoogleDrive();
                                          if (res.needsOAuthConfig && mounted) {
                                            setState(() => _showOAuthSetup = true);
                                          }
                                        },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                      color: widget.primaryColor,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Center(
                                      child: Text(
                                        busy ? 'Working...' : 'Back Up',
                                        style: TextStyle(
                                          color: widget.invertedColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: BouncingWidget(
                                  pressedScale: 0.95,
                                  onTap: busy
                                      ? null
                                      : () async {
                                          HapticFeedback.mediumImpact();
                                          final bool? confirmed = await showAnchoredGeneralDialog<bool>(
                                            context: context,
                                            builder: (dlgCtx) => AlertDialog(
                                              backgroundColor: widget.dialogBg,
                                              surfaceTintColor: Colors.transparent,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                                              title: Text(
                                                'Restore from Drive?',
                                                style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold),
                                              ),
                                              content: Text(
                                                'This will replace your current workouts, runs, measurements, and settings with your latest Google Drive backup.',
                                                style: TextStyle(color: widget.subTextColor, fontSize: 14),
                                              ),
                                              actions: [
                                                BouncingWidget(
                                                  onTap: () => Navigator.pop(dlgCtx, false),
                                                  child: Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                                    child: Text('Cancel', style: TextStyle(color: widget.subTextColor)),
                                                  ),
                                                ),
                                                BouncingWidget(
                                                  onTap: () => Navigator.pop(dlgCtx, true),
                                                  child: const Padding(
                                                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                                    child: Text('Restore', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (confirmed != true || !mounted) return;
                                          final res = await widget.appState
                                              .restoreFromGoogleDrive();
                                          if (res.needsOAuthConfig && mounted) {
                                            setState(() => _showOAuthSetup = true);
                                          }
                                        },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                      color: widget.textColor.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'Restore',
                                        style: TextStyle(
                                          color: widget.textColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : BouncingWidget(
                            pressedScale: 0.96,
                            onTap: busy
                                ? null
                                : () async {
                                    HapticFeedback.mediumImpact();
                                    final auth = await widget.appState
                                        .signInWithGoogle();
                                    if (!mounted || !context.mounted) return;
                                    if (auth.needsOAuthConfig) {
                                      setState(() => _showOAuthSetup = true);
                                    } else if (auth.success) {
                                      await showServiceConnectedSheet(
                                        context: context,
                                        service: ConnectedServiceType.googleDrive,
                                        isDark: widget.appState.isDarkMode,
                                        isPremiumBlack:
                                            !widget.appState.useMaterialYou &&
                                                widget.appState.themePresetId ==
                                                    'default_black',
                                        accentColor: widget.primaryColor,
                                        accountEmail:
                                            widget.appState.googleAccountEmail,
                                      );
                                    }
                                  },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: BoxDecoration(
                                color: widget.primaryColor,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Center(
                                child: Text(
                                  busy ? 'Signing in...' : 'Sign in with Google',
                                  style: TextStyle(
                                    color: widget.invertedColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                  if (signedIn) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: BouncingWidget(
                            pressedScale: 0.95,
                            onTap: busy
                                ? null
                                : () async {
                                    final auth = await widget.appState
                                        .signInWithGoogle(
                                      forceAccountChooser: true,
                                    );
                                    if (!mounted || !context.mounted) return;
                                    if (auth.success) {
                                      await showServiceConnectedSheet(
                                        context: context,
                                        service: ConnectedServiceType.googleDrive,
                                        isDark: widget.appState.isDarkMode,
                                        isPremiumBlack:
                                            !widget.appState.useMaterialYou &&
                                                widget.appState.themePresetId ==
                                                    'default_black',
                                        accentColor: widget.primaryColor,
                                        accountEmail:
                                            widget.appState.googleAccountEmail,
                                      );
                                    }
                                  },
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Text(
                                  'Switch Gmail',
                                  style: TextStyle(
                                    color: widget.textColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: BouncingWidget(
                            pressedScale: 0.95,
                            onTap: busy
                                ? null
                                : () => widget.appState.signOutGoogleAccount(),
                            child: const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 6),
                                child: Text(
                                  'Sign Out',
                                  style: TextStyle(
                                    color: Colors.redAccent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (widget.appState.googleDriveStatus.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      widget.appState.googleDriveStatus,
                      style: TextStyle(color: widget.subTextColor, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 8),
                  BouncingWidget(
                    onTap: () =>
                        setState(() => _showOAuthSetup = !_showOAuthSetup),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            _showOAuthSetup
                                ? Icons.expand_less_rounded
                                : Icons.settings_outlined,
                            size: 15,
                            color: widget.subTextColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Google Cloud OAuth Client Setup',
                            style: TextStyle(
                              color: widget.subTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _showOAuthSetup
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 6),
                              Text(
                                'For builds without google-services.json, paste your Google Cloud Web OAuth Client ID:',
                                style: TextStyle(
                                  color: widget.subTextColor,
                                  fontSize: 11.5,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _clientIdCtrl,
                                style: TextStyle(
                                  color: widget.textColor,
                                  fontSize: 12.5,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'xxxx.apps.googleusercontent.com',
                                  hintStyle: TextStyle(
                                    color: widget.subTextColor.withValues(alpha: 0.6),
                                  ),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: BouncingWidget(
                                  onTap: () async {
                                    FocusManager.instance.primaryFocus?.unfocus();
                                    await widget.appState.saveGoogleWebClientId(
                                      _clientIdCtrl.text,
                                    );
                                    if (mounted) {
                                      setState(() => _showOAuthSetup = false);
                                    }
                                  },
                                  child: Text(
                                    'Save Client ID',
                                    style: TextStyle(
                                      color: widget.primaryColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  'Close',
                  style: TextStyle(
                    color: widget.textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
