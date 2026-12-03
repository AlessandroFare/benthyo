import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../mascot/benthyo_mascot.dart';
import '../settings/units.dart';
import '../theme/app_theme.dart';

/// The sounding: saving a dive drops a plumb line to the max depth, the
/// number counts up, and a tick lands with a light haptic.
///
/// Reduced motion shows the final depth behind a 150 ms fade instead.
Future<void> showSounding(
  BuildContext context, {
  required int depthM,
  required Units units,
}) async {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Dive saved',
    barrierColor: Theme.of(context).colorScheme.surface,
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (_, __, ___) => _SoundingScreen(
      depthM: depthM,
      units: units,
      reduceMotion: reduceMotion,
    ),
  );
}

class _SoundingScreen extends StatefulWidget {
  const _SoundingScreen({
    required this.depthM,
    required this.units,
    required this.reduceMotion,
  });

  final int depthM;
  final Units units;
  final bool reduceMotion;

  @override
  State<_SoundingScreen> createState() => _SoundingScreenState();
}

class _SoundingScreenState extends State<_SoundingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void initState() {
    super.initState();
    if (widget.reduceMotion) {
      _controller.value = 1;
      HapticFeedback.lightImpact();
      Future<void>.delayed(const Duration(milliseconds: 700), _close);
    } else {
      _controller.forward().whenComplete(() {
        HapticFeedback.lightImpact();
        Future<void>.delayed(const Duration(milliseconds: 700), _close);
      });
    }
  }

  void _close() {
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final units = widget.units;
    final displayDepth = units.displayDepth(widget.depthM.toDouble());
    // 10 m ticks are readable; feet need a coarser step at depth.
    final step = units.isMetric ? 10 : (displayDepth > 150 ? 50 : 20);
    final scaleMax = ((displayDepth + step - 1) ~/ step) * step;
    const scaleHeight = 220.0;

    return Material(
      color: scheme.surface,
      child: SafeArea(
        child: Semantics(
          container: true,
          liveRegion: true,
          label:
              'Dive logged. Maximum depth $displayDepth ${units.isMetric ? 'metres' : 'feet'}.',
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'BENTHYO · SOUNDING',
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const Spacer(),
                  // Nudi saved it too: the one moment in the app that deserves
                  // a little celebration.
                  const Center(
                    child: BenthyoMascot(
                      mood: MascotMood.celebrate,
                      width: 148,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: SizedBox(
                      width: 170,
                      height: scaleHeight + 8,
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          final t =
                              Curves.easeOutCubic.transform(_controller.value);
                          final travel = scaleHeight *
                              (displayDepth / scaleMax).clamp(0.0, 1.0) *
                              t;
                          final depth = (displayDepth * t).round();
                          final numberTop =
                              (travel - 17).clamp(0.0, scaleHeight);
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              for (var d = 0; d <= scaleMax; d += step)
                                Positioned(
                                  top: scaleHeight * d / scaleMax,
                                  left: 20,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 10,
                                        height: 1,
                                        color: scheme.outline,
                                      ),
                                      const SizedBox(width: 6),
                                      Transform.translate(
                                        offset: const Offset(0, -7),
                                        child: Text(
                                          '$d',
                                          style:
                                              textTheme.labelSmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              Positioned(
                                left: 20,
                                top: 0,
                                child: Container(
                                  width: 2,
                                  height: travel,
                                  color: scheme.primary,
                                ),
                              ),
                              Positioned(
                                left: 14,
                                top: travel - 7,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: scheme.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: scheme.onSurface,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 36,
                                top: numberTop,
                                child: Opacity(
                                  opacity: t.clamp(0.0, 1.0),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        '$depth',
                                        style: textTheme.displayLarge,
                                      ),
                                      Text(
                                        ' ${units.depthUnit}',
                                        style:
                                            textTheme.labelMedium?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text('Dive logged.', style: textTheme.headlineMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${units.depth(widget.depthM.toDouble())} · saved to your logbook',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
