import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Press feedback for the app's own touch surfaces — nav items, answer cards,
/// things that are not a Material button.
///
/// A [Listener] is used rather than a gesture detector so the InkWell
/// underneath keeps every tap: this only watches the finger. The surface
/// sinks on the way down and springs back a touch slower, so a quick tap still
/// reads as a press. With reduced motion it dims instead of moving.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;

  /// How far it sinks. Big surfaces move less than small ones.
  final double scale;

  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed && !reduce ? widget.scale : 1,
        duration: _pressed ? AppDurations.fast : AppDurations.base,
        curve: _pressed ? AppCurves.standard : AppCurves.spring,
        child: AnimatedOpacity(
          opacity: _pressed && reduce ? 0.72 : 1,
          duration: AppDurations.fast,
          child: widget.child,
        ),
      ),
    );
  }
}