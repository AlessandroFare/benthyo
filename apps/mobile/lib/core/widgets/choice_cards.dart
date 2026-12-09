import 'package:material_ui/material_ui.dart';

import '../icons/benthyo_icons.dart';
import '../sound/app_sound.dart';
import '../sound/tap_sound_region.dart';
import '../theme/app_theme.dart';
import 'press_scale.dart';

/// One card in a [ChoiceCards] grid.
class ChoiceCardOption<T> {
  const ChoiceCardOption({
    required this.value,
    required this.label,
    required this.glyph,
  });

  final T value;
  final String label;
  final BenthyoGlyph glyph;
}

/// A grid of tappable icon cards, three to a row.
///
/// The log form asks a dozen questions that each have two to seven answers, and
/// a dropdown hides all of them behind a tap: the diver has to remember what
/// the choices were. The cards show every answer at once, with the icon doing
/// the reading, which is how the paper PADI logbook and its app both work.
///
/// The selected card keeps a filled tint and a heavier border, so the current
/// answer is visible at a glance while scrolling back up.
class ChoiceCards<T> extends StatelessWidget {
  const ChoiceCards({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.help,
    this.noneLabel,
    this.onNone,
    this.columns = 3,
  });

  final String title;

  /// The one line under the title that says what the question means
  /// ("How did you get in the water?").
  final String? help;

  final List<ChoiceCardOption<T>> options;
  final T? selected;
  final ValueChanged<T> onSelected;

  /// When both are set, a "not recorded" card leads the grid and clears the
  /// answer.
  final String? noneLabel;
  final VoidCallback? onNone;

  final int columns;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final hasNone = noneLabel != null && onNone != null;
    final entries = <_Entry<T>>[
      if (hasNone)
        _Entry<T>(
          label: noneLabel!,
          glyph: BenthyoGlyph.notRecorded,
          value: null,
        ),
      for (final o in options)
        _Entry<T>(label: o.label, glyph: o.glyph, value: o.value),
    ];
    final noneSelected =
        hasNone && !options.any((o) => o.value == selected);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleSmall),
          if (help != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                help!,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = AppSpacing.sm;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final entry in entries)
                    SizedBox(
                      width: width,
                      child: _Card(
                        glyph: entry.glyph,
                        label: entry.label,
                        selected: entry.value == null
                            ? noneSelected
                            : entry.value == selected,
                        onTap: () => entry.value == null
                            ? onNone!()
                            : onSelected(entry.value as T),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One measured answer (visibility, pressure, temperature, weight) shown as a
/// card. Tapping opens the picker, so the grid reads as questions and the value
/// stays visible without opening anything.
class ValueCardOption {
  const ValueCardOption({
    required this.label,
    required this.value,
    required this.glyph,
    required this.onTap,
  });

  final String label;
  final String value;
  final BenthyoGlyph glyph;
  final VoidCallback onTap;
}

/// A grid of [ValueCardOption] tiles, sized like [ChoiceCards].
class ValueCards extends StatelessWidget {
  const ValueCards({
    super.key,
    required this.options,
    this.columns = 3,
  });

  final List<ValueCardOption> options;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = AppSpacing.sm;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final option in options)
                SizedBox(
                  width: width,
                  child: _ValueTile(option: option),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ValueTile extends StatelessWidget {
  const _ValueTile({required this.option});

  final ValueCardOption option;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '${option.label}: ${option.value}',
      child: PressScale(
        child: Material(
          color: insetOn(context).withValues(alpha: 0.55),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: ruleOn(context)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: option.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BenthyoIcon(
                    glyph: option.glyph,
                    size: 22,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    option.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    option.label.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 0.5,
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

class _Entry<T> {
  const _Entry({required this.label, required this.glyph, this.value});

  final String label;
  final BenthyoGlyph glyph;
  final T? value;
}

class _Card extends StatelessWidget {
  const _Card({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final BenthyoGlyph glyph;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Dark keeps the teal but on a light-enough ink; light is unchanged.
    final selectedInk = dark ? scheme.secondary : AppColors.deep;
    final ink = selected ? selectedInk : scheme.onSurface;
    final tile = PressScale(
      child: Material(
        color: selected
            ? selectedInk.withValues(alpha: dark ? 0.16 : 0.10)
            : insetOn(context).withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: selected ? selectedInk : ruleOn(context),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () {
            AppSound.play(SoundMoment.toggle);
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BenthyoIcon(glyph: glyph, size: 25, color: ink),
                const SizedBox(height: 6),
                Text(
                  label.toUpperCase(),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    color: ink,
                    letterSpacing: 0.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Answering pops a little, the way a toggle does: it is the reward for
    // choosing. Reduce motion keeps it flat.
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SoundToggleRegion(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: reduce
            ? tile
            : TweenAnimationBuilder<double>(
                key: ValueKey(selected),
                tween: Tween(begin: selected ? 0.94 : 1.0, end: 1.0),
                duration: AppDurations.base,
                curve: AppCurves.spring,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: tile,
              ),
      ),
    );
  }
}