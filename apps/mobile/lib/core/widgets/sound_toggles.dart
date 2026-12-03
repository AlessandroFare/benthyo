import 'package:material_ui/material_ui.dart';

import '../sound/app_sound.dart';
import '../sound/tap_sound_region.dart';

/// Material's [Switch] plays no sound of its own and exposes no tap action, so
/// the root tap region skips it: this plays the toggle moment on change instead.
class SoundSwitch extends StatelessWidget {
  const SoundSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MetaData(
      behavior: HitTestBehavior.opaque,
      metaData: const SoundToggleMarker(),
      child: Switch(
        value: value,
        onChanged: onChanged == null ? null : _changed,
      ),
    );
  }

  void _changed(bool value) {
    // Change first: the Sounds switch sets the enable flag inside onChanged,
    // so the click that confirms turning sound on has to come after it.
    onChanged!(value);
    AppSound.play(SoundMoment.toggle);
  }
}

/// The same for Material's [Checkbox].
class SoundCheckbox extends StatelessWidget {
  const SoundCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.side,
  });

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final BorderSide? side;

  @override
  Widget build(BuildContext context) {
    return MetaData(
      behavior: HitTestBehavior.opaque,
      metaData: const SoundToggleMarker(),
      child: Checkbox(
        value: value,
        onChanged: onChanged == null ? null : _changed,
        side: side,
      ),
    );
  }

  void _changed(bool? value) {
    // Same order as [SoundSwitch]: apply the change, then play.
    onChanged!(value);
    AppSound.play(SoundMoment.toggle);
  }
}
