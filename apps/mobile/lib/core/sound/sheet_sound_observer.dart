import 'package:material_ui/material_ui.dart';

import 'app_sound.dart';

/// Plays the "open" moment whenever a modal bottom sheet is pushed. One hook on
/// the navigator covers every sheet, so no call site can forget it.
class SheetSoundObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is ModalBottomSheetRoute) AppSound.play(SoundMoment.open);
  }
}
