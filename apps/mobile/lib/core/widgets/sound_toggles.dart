import 'package:flutter/material.dart';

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
    AppSound.play(SoundMoment.toggle);
    onChanged!(value);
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
    AppSound.play(SoundMoment.toggle);
    onChanged!(value);
  }
}
