import 'package:material_ui/material_ui.dart';

import '../sound/app_sound.dart';

/// The app's one result toast: friendly copy, the sound+haptic pair, and an
/// optional undo. Never put a raw exception in front of a diver.
class AppMessenger {
  AppMessenger._();

  static void success(BuildContext context, String message) {
    AppSound.play(SoundMoment.success);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
      ),
    );
  }

  static void error(BuildContext context, String message) {
    AppSound.play(SoundMoment.error);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
      ),
    );
  }

  /// For callers that captured the messenger before an async gap (the
  /// context may be gone by the time the catch runs).
  static void errorWithMessenger(
    ScaffoldMessengerState messenger,
    String message,
  ) {
    AppSound.play(SoundMoment.error);
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
      ),
    );
  }

  static void withUndo(
    BuildContext context, {
    required String message,
    required String undoLabel,
    required VoidCallback onUndo,
  }) {
    AppSound.play(SoundMoment.success);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        action: SnackBarAction(label: undoLabel, onPressed: onUndo),
      ),
    );
  }
}
