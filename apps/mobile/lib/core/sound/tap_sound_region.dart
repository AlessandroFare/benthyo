import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import 'app_sound.dart';

/// Marks a control that plays its own sound, so the root tap region stays
/// quiet for it. Put it on the control with [MetaData].
class SoundToggleMarker {
  const SoundToggleMarker();
}

/// Wraps a control that is not a [Switch] or [Checkbox] but still chooses a
/// value — a Radio row, a [SegmentedButton], a [ChoiceChip] — and plays the
/// toggle moment through the control's own callback. The marker stops the root
/// region from also playing the tap.
class SoundToggleRegion extends StatelessWidget {
  const SoundToggleRegion({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MetaData(
        behavior: HitTestBehavior.opaque,
        metaData: const SoundToggleMarker(),
        child: child,
      );
}

/// Plays the tap sound once per real tap, wherever it lands.
///
/// A root [Listener] cannot tell which widget was hit, so on pointer-down it
/// re-runs the hit test and only arms when the point landed on something that
/// exposes a tap action (every Material button, InkWell, ListTile and nav item
/// does; a [Switch] or [Checkbox] does not — those sound themselves). A finger
/// that then drags, or holds, disarms it, so scrolling and long-presses stay
/// silent. Mounted once, in [MaterialApp.builder].
class TapSoundRegion extends StatefulWidget {
  const TapSoundRegion({super.key, required this.child});

  final Widget child;

  @override
  State<TapSoundRegion> createState() => _TapSoundRegionState();
}

class _TapSoundRegionState extends State<TapSoundRegion> {
  static const _slop = 12.0; // px of travel that means "drag, not tap"
  static const _hold = Duration(milliseconds: 500);

  int? _pointer;
  Offset _origin = Offset.zero;
  Duration _started = Duration.zero;
  bool _armed = false;

  void _onDown(PointerDownEvent event) {
    if (_pointer != null) {
      _armed = false; // a second finger: not a tap
      return;
    }
    _pointer = event.pointer;
    _origin = event.position;
    _started = event.timeStamp;
    _armed = _hitsTapTarget(event);
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    if ((event.position - _origin).distance > _slop) _armed = false;
  }

  void _onUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final quick = event.timeStamp - _started < _hold;
    if (_armed && quick) AppSound.play(SoundMoment.tap);
    _reset();
  }

  void _onCancel(PointerCancelEvent event) {
    if (event.pointer == _pointer) _reset();
  }

  void _reset() {
    _pointer = null;
    _armed = false;
  }

  bool _hitsTapTarget(PointerDownEvent event) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    var tapped = false;
    for (final entry in result.path) {
      final target = entry.target;
      // A marked control (SoundSwitch/Checkbox) plays its own sound, and its
      // row is tappable too: counting the row here would double it.
      if (target is RenderMetaData &&
          target.metaData is SoundToggleMarker) {
        return false;
      }
      // Material buttons and InkWell set onTap on RenderSemanticsAnnotations;
      // a bare GestureDetector sets it on RenderSemanticsGestureHandler.
      if ((target is RenderSemanticsAnnotations &&
              target.properties.onTap != null) ||
          (target is RenderSemanticsGestureHandler && target.onTap != null)) {
        tapped = true;
      }
    }
    return tapped;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onDown,
      onPointerMove: _onMove,
      onPointerUp: _onUp,
      onPointerCancel: _onCancel,
      child: widget.child,
    );
  }
}
