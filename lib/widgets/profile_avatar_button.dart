import 'dart:io';
import 'package:flutter/material.dart';
import '../screens/settings_page.dart';
import '../state/workout_state.dart';
import 'anchored_popup.dart';
import 'bouncing_widget.dart';

/// Shared 44x44 top-right profile avatar button that opens [SettingsPage].
class ProfileAvatarButton extends StatelessWidget {
  final WorkoutState appState;
  final Color textColor;
  final Color borderColor;

  const ProfileAvatarButton({
    super.key,
    required this.appState,
    required this.textColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasProfileImage =
        appState.profileImagePath != null && appState.profileImagePath!.isNotEmpty;

    return BouncingWidget(
      onTap: () {
        FocusManager.instance.primaryFocus?.unfocus();
        Navigator.push(
          context,
          buildAnchoredPageRoute(
            anchorContext: context,
            alignment: const Alignment(0.85, -0.85),
            builder: (_) => SettingsPage(appState: appState),
          ),
        );
      },
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: 0.5),
          color: hasProfileImage ? null : Colors.transparent,
        ),
        child: hasProfileImage
            ? ClipOval(
                child: Image.file(
                  File(appState.profileImagePath!),
                  fit: BoxFit.cover,
                  cacheWidth: 100,
                  gaplessPlayback: true,
                ),
              )
            : Icon(Icons.person, color: textColor, size: 24),
      ),
    );
  }
}
