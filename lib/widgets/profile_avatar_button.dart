import 'dart:io';
import 'package:flutter/material.dart';
import '../screens/settings_page.dart';
import '../state/workout_state.dart';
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
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 300),
            reverseTransitionDuration: const Duration(milliseconds: 220),
            pageBuilder: (context, animation, secondaryAnimation) =>
                SettingsPage(appState: appState),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic,
              );
              return FadeTransition(
                opacity: curved,
                child: ScaleTransition(
                  alignment: const Alignment(0.85, -0.85),
                  scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
                  child: RepaintBoundary(child: child),
                ),
              );
            },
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
