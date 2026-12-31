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
    final String? localAvatar = appState.effectiveProfileImagePath;
    final String? remotePhoto = appState.googleAccountPhotoUrl;
    final bool hasLocal = localAvatar != null && localAvatar.isNotEmpty;
    final bool hasRemote = !hasLocal &&
        remotePhoto != null &&
        Uri.tryParse(remotePhoto.trim())?.scheme == 'https';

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
          color: (hasLocal || hasRemote) ? null : Colors.transparent,
        ),
        child: hasLocal
            ? ClipOval(
                child: Image.file(
                  File(localAvatar),
                  fit: BoxFit.cover,
                  cacheWidth: 100,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.person, color: textColor, size: 24),
                ),
              )
            : (hasRemote
                ? ClipOval(
                    child: Image.network(
                      remotePhoto,
                      fit: BoxFit.cover,
                      cacheWidth: 100,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) =>
                          Icon(Icons.person, color: textColor, size: 24),
                    ),
                  )
                : Icon(Icons.person, color: textColor, size: 24)),
      ),
    );
  }
}
