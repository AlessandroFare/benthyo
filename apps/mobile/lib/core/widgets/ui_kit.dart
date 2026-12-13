import 'dart:ui' show ImageFilter;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart' as skel;

import '../theme/app_theme.dart';
import 'count_up.dart';
import 'press_scale.dart';

/// The premium design system taken from `benthyo-premium.html`.
///
/// Every screen composes these primitives instead of hand-rolling containers:
/// cards are flat white with a measured border (REDESIGN/03), controls are
/// 54 px with an 8 px radius, chips are pills with a ≥48 px hit area, the one
/// coral action is [AppCta] with dark ink on it. Text styles come from the
/// theme roles (Plus Jakarta Sans), never from literal families.
///
/// Motion comes from `flutter_animate` and always honours the platform
/// reduce-motion flag: when animations are disabled every entrance is skipped
/// and widgets appear at their resting state.
///
/// Loading states come from `skeletonizer` through [AppSkeleton].

/// The mockup's card shadow: a 2 px contact shadow plus a wide soft one.
List<BoxShadow> softShadow(
  BuildContext context, {
  double y = 10,
  double blur = 26,
}) {
  final shade = AppColors.ink.withValues(alpha: 0.08);
  return [
    BoxShadow(
      color: AppColors.ink.withValues(alpha: 0.05),
      blurRadius: 2,
      offset: const Offset(0, 1),
    ),
    BoxShadow(color: shade, blurRadius: blur, offset: Offset(0, y)),
  ];
}

/// Shrinks its child when animations are disabled (accessibility).
bool animationsEnabled(BuildContext context) =>
    !MediaQuery.disableAnimationsOf(context);

/// A fade + small rise, staggered by [order]. No-op with reduce motion.
extension Entrance on Widget {
  Widget enter(BuildContext context, {int order = 0, double from = 0.06}) {
    if (!animationsEnabled(context)) return this;
    // Cap the stagger: a long list must settle, not queue a second-long delay.
    final delay = (order.clamp(0, 8) * 45).ms;
    return animate()
        .fadeIn(duration: 280.ms, delay: delay, curve: Curves.easeOutCubic)
        .slideY(
          begin: from,
          end: 0,
          duration: 280.ms,
          delay: delay,
          curve: Curves.easeOutCubic,
        );
  }

  /// A steady, slow pulse for live markers (map pins, "scanning" states).
  Widget pulse(BuildContext context) {
    if (!animationsEnabled(context)) return this;
    return animate(onPlay: (c) => c.repeat()).scaleXY(
      begin: 1,
      end: 1.06,
      duration: 1200.ms,
      curve: Curves.easeInOut,
    );
  }

  /// A slow idle bob (the mascot on auth headers): rises and settles on a
  /// two-second loop, gone with reduced motion.
  Widget bob(BuildContext context) {
    if (!animationsEnabled(context)) return this;
    return animate(onPlay: (controller) => controller.repeat(reverse: true))
        .slideY(
      begin: 0,
      end: -0.055,
      duration: 1900.ms,
      curve: Curves.easeInOut,
    );
  }
}

/// Loading placeholder: greys out [child] while [enabled].
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({super.key, required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => skel.Skeletonizer(
        enabled: enabled,
        effect: const skel.ShimmerEffect(
          baseColor: AppColors.water,
          highlightColor: Color(0xFFFFFFFF),
        ),
        child: child,
      );
}

/// The `.k` label: uppercase theme micro-label, wide tracking, deep ink.
class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key, this.color, this.fontSize = 10.5});

  final String text;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium!.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.4,
              height: 1.3,
              color: color ?? kickerOn(context),
            ),
      );
}

/// `.c` — the white card.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = AppRadius.lg,
    this.onTap,
    this.color,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? cardOn(context),
        borderRadius: BorderRadius.circular(radius),
        // Flat card (03 §3): no shadow on listing/data cards. On the white
        // canvas a white card is only separated by its measured border
        // (ruleOn resolves to the interactive outline token).
        border: border ?? Border.all(color: ruleOn(context)),
      ),
      child: child,
    );
    if (onTap == null) return card;
    // Press feedback comes from the Listener in PressScale, so the tap still
    // reaches the detector below it.
    return PressScale(
      scale: 0.92,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// `.ib` — the header control: circle (03 icon button), white, soft shadow.
/// The visual stays [size] but the hit area is at least 48 px (03 §3).
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.dark = false,
    this.size = 48,
    this.iconSize = 21,
    this.radius = AppRadius.full,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;

  /// On a dark hero: translucent glass with a light stroke.
  final bool dark;
  final double size;
  final double iconSize;
  final double radius;

  /// The one back button shape, everywhere: a 48dp circle. Use for every
  /// arrow_back so navigation reads the same on all pages (photo heroes
  /// included — pass [dark] there).
  static Widget back(
    BuildContext context, {
    required VoidCallback onTap,
    bool dark = false,
  }) =>
      AppIconButton(
        icon: Icons.arrow_back,
        tooltip: 'Back',
        dark: dark,
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: dark ? AppColors.abyss.withValues(alpha: 0.28) : cardOn(context),
        borderRadius: BorderRadius.circular(radius),
        border: dark
            ? Border.all(color: Colors.white.withValues(alpha: 0.38))
            : null,
        boxShadow: dark ? null : softShadow(context, y: 6, blur: 18),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: dark ? Colors.white : inkOn(context),
      ),
    );
    if (onTap == null) return button;
    // A 40dp circle still gets the 48dp target; anything bigger keeps its size.
    final target = size < 48 ? 48.0 : size;
    final tappable = Align(
      alignment: Alignment.centerLeft,
      // The Align takes the full width a ListView hands down and parks the
      // target at its start; in a Row widthFactor/heightFactor keep it at the
      // button's own size. The SizedBox is what keeps the target from
      // stretching (a bare ConstrainedBox + Center fills the row and lands the
      // back button in the middle of the screen).
      widthFactor: 1,
      heightFactor: 1,
      child: PressScale(
        scale: 0.92,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: target,
            height: target,
            child: Center(child: button),
          ),
        ),
      ),
    );
    return tooltip == null
        ? tappable
        : Tooltip(message: tooltip!, child: tappable);
  }
}

/// `.cta` — the one action of a screen. Coral by default, teal when [deep].
class AppCta extends StatelessWidget {
  const AppCta({
    super.key,
    this.label,
    this.child,
    this.icon,
    this.onTap,
    this.deep = false,
    this.enabled = true,
    this.expand = true,
  }) : assert(label != null || child != null);

  final String? label;
  final Widget? child;
  final IconData? icon;
  final VoidCallback? onTap;

  /// Teal (`.cta.t`) instead of coral: confirmations that are not the money
  /// action.
  final bool deep;
  final bool enabled;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final fg = deep ? Colors.white : AppColors.onSignal;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 8),
        ],
        if (child != null)
          child!
        else if (expand)
          Flexible(
            child: Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  Theme.of(context).textTheme.labelLarge!.copyWith(color: fg),
            ),
          )
        else
          Text(
            label!,
            style: Theme.of(context).textTheme.labelLarge!.copyWith(color: fg),
          ),
      ],
    );

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: PressScale(
          scale: 0.92,
          enabled: enabled,
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              gradient:
                  deep ? AppColors.deepCtaGradient : AppColors.coralGradient,
              borderRadius: BorderRadius.circular(AppRadius.cta),
              // Flat (03 §3): the single typed shadow is for floating
              // surfaces, not for the primary action.
            ),
            alignment: Alignment.center,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// `.gh` — the secondary control: white, 1.5 px rule, 54 px. [glass] is the
/// translucent variant for dark heroes (welcome, chart headers).
class AppGhostButton extends StatelessWidget {
  const AppGhostButton({
    super.key,
    this.label,
    this.child,
    this.icon,
    this.onTap,
    this.expand = true,
    this.glass = false,
  });

  final String? label;
  final Widget? child;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool expand;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final fg = glass ? Colors.white : inkOn(context);
    final body = Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: glass ? Colors.white.withValues(alpha: 0.16) : cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.cta),
        border: Border.all(
          color: glass
              ? Colors.white.withValues(alpha: 0.42)
              : fieldRuleOn(context),
          width: glass ? 1.2 : 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 19, color: fg),
            const SizedBox(width: 8),
          ],
          // Gate-finale: with expand (bounded width) Flexible so a long
          // label ellipsizes instead of overflowing at textScale 2.0.
          // Without expand the button may sit in an unbounded Row, where
          // a flex child would throw instead -- keep the plain child.
          if (child != null)
            if (expand) Flexible(child: child!) else child!
          else if (expand)
            Flexible(
              child: Text(
                label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge!
                    .copyWith(color: fg),
              ),
            )
          else
            Text(
              label!,
              style:
                  Theme.of(context).textTheme.labelLarge!.copyWith(color: fg),
            ),
        ],
      ),
    );

    return PressScale(
      scale: 0.92,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: glass
            ? ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.cta),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: body,
                ),
              )
            : body,
      ),
    );
  }
}

/// `.chip` — 34 px pill. [selected] = the deep `.on` state, [coral] the signal.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.onTap,
    this.selected = false,
    this.coral = false,
    this.leading,
    this.trailing,
    this.trailingText,
    this.height = 34,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final bool coral;
  final Widget? leading;
  final Widget? trailing;
  final String? trailingText;
  final double height;

  @override
  Widget build(BuildContext context) {
    final selectedColor = coral ? AppColors.signal : AppColors.deep;
    final onSelected = coral ? AppColors.onSignal : Colors.white;
    final chip = AnimatedContainer(
      duration: AppDurations.fast,
      curve: AppCurves.standard,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: selected ? selectedColor : cardOn(context),
        // Unselected chips are interactive controls: their boundary is the
        // measured interactive outline, not a decorative hairline (03 §1/§3).
        border: selected ? null : Border.all(color: fieldRuleOn(context)),
        borderRadius: BorderRadius.circular(height / 2),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: selectedColor.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : softShadow(context, y: 5, blur: 14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  fontSize: 14,
                  color: selected ? onSelected : ink2On(context),
                ),
          ),
          if (trailingText != null) ...[
            const SizedBox(width: 6),
            Text(
              trailingText!,
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    fontSize: 12.5,
                    color: (selected ? onSelected : ink2On(context))
                        .withValues(alpha: 0.8),
                  ),
            ),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing!,
          ],
        ],
      ),
    );
    if (onTap == null) return chip;
    return PressScale(
      scale: 0.92,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Visual pill stays [height]; the hit area grows to 48 px (03 §3).
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(child: chip),
        ),
      ),
    );
  }
}

/// `.bd` — the status pill: ok / wa / er / nv.
enum BadgeTone { ok, warn, error, neutral }

class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The light pills are unreadable as dark-theme chips: on dark the tone
    // becomes a translucent wash of the same hue with a light foreground.
    final (bg, fg) = dark
        ? switch (tone) {
            BadgeTone.ok => (
                AppColors.ok.withValues(alpha: 0.24),
                const Color(0xFF7FD4AC),
              ),
            BadgeTone.warn => (
                AppColors.amber.withValues(alpha: 0.18),
                const Color(0xFFF2C566),
              ),
            BadgeTone.error => (
                AppColors.err.withValues(alpha: 0.26),
                const Color(0xFFFFB4A2),
              ),
            BadgeTone.neutral => (AppColors.darkWater, AppColors.darkInk2),
          }
        : switch (tone) {
            BadgeTone.ok => (AppColors.okBg, AppColors.ok),
            BadgeTone.warn => (AppColors.warnBg, AppColors.warn),
            BadgeTone.error => (AppColors.errBg, AppColors.err),
            BadgeTone.neutral => (AppColors.water, AppColors.ink2),
          };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall!.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
          ),
        ],
      ),
    );
  }
}

/// `.seg` — the segmented pill.
class AppSegmented extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.items,
    required this.index,
    this.onChanged,
    this.expand = false,
    this.icons,
  });

  final List<String> items;
  final int index;
  final ValueChanged<int>? onChanged;
  final bool expand;

  /// An optional leading glyph per item, as the mockups' entity tabs carry.
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) {
    final n = items.length;
    final selected = n == 0 ? 0 : index.clamp(0, n - 1);
    final reduce = MediaQuery.disableAnimationsOf(context);

    Widget label(int i, {required bool onPill}) {
      final text = Text(
        items[i],
        textAlign: expand ? TextAlign.center : TextAlign.start,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: onPill ? Colors.white : ink2On(context),
            ),
      );
      final icon = icons == null || i >= icons!.length ? null : icons![i];
      if (icon == null) return text;
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment:
            expand ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: onPill ? Colors.white : ink2On(context)),
          const SizedBox(width: 6),
          Flexible(child: text),
        ],
      );
    }

    if (expand) {
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: cardOn(context),
          borderRadius: BorderRadius.circular(AppRadius.full),
          boxShadow: softShadow(context, y: 8, blur: 20),
        ),
        child: SizedBox(
          // Gate-finale: was 42, below the 48dp minimum hit target.
          height: 48,
          child: Stack(
            children: [
              // One pill that glides between cells instead of a per-cell snap.
              AnimatedAlign(
                alignment: Alignment(
                  n <= 1 ? 0 : -1 + 2 * selected / (n - 1),
                  0,
                ),
                duration: reduce ? Duration.zero : AppDurations.base,
                curve: AppCurves.standard,
                child: FractionallySizedBox(
                  widthFactor: n == 0 ? 1 : 1 / n,
                  heightFactor: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.deep,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.deep.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < n; i++)
                    Expanded(
                      child: PressScale(
                        scale: 0.92,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onChanged == null ? null : () => onChanged!(i),
                          child: Center(
                            child: label(i, onPill: i == selected),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < n; i++)
          PressScale(
            scale: 0.92,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onChanged == null ? null : () => onChanged!(i),
              child: AnimatedContainer(
                duration: reduce ? Duration.zero : AppDurations.base,
                curve: AppCurves.standard,
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: i == selected ? AppColors.deep : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  boxShadow: i == selected
                      ? [
                          BoxShadow(
                            color: AppColors.deep.withValues(alpha: 0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ]
                      : null,
                ),
                child: label(i, onPill: i == selected),
              ),
            ),
          ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.full),
        boxShadow: softShadow(context, y: 8, blur: 20),
      ),
      child: row,
    );
  }
}

/// `.fld` — the 54 px field: white, 1.5 px rule, leading icon, chevron.
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    this.label,
    this.value,
    this.placeholder,
    this.icon,
    this.onTap,
    this.chevron = true,
    this.trailing,
    this.controller,
    this.onChanged,
  });

  final String? label;
  final String? value;
  final String? placeholder;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool chevron;
  final Widget? trailing;

  /// When a controller is given the field is editable instead of a display
  /// value: the same shell, a live [TextField] inside.
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final field = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Kicker(label!, color: ink2On(context)),
          const SizedBox(height: 7),
        ],
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: cardOn(context),
            borderRadius: BorderRadius.circular(AppRadius.field),
            border: Border.all(color: fieldRuleOn(context), width: 1.5),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 20,
                  color: Theme.of(context).colorScheme.secondary,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: controller != null
                    ? TextField(
                        controller: controller,
                        onChanged: onChanged,
                        textInputAction: TextInputAction.search,
                        style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                              fontSize: 16,
                              color: inkOn(context),
                            ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: placeholder,
                          hintStyle:
                              Theme.of(context).textTheme.bodyLarge!.copyWith(
                                    fontSize: 16,
                                    color: ink3On(context),
                                  ),
                        ),
                      )
                    : Text(
                        value ?? placeholder ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                              fontSize: 16,
                              color: value == null
                                  ? ink3On(context)
                                  : inkOn(context),
                            ),
                      ),
              ),
              if (trailing != null) trailing!,
              if (chevron)
                Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
            ],
          ),
        ),
      ],
    );
    if (onTap == null) return field;
    return PressScale(
      scale: 0.92,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: field,
      ),
    );
  }
}

/// The brand lockup of the auth screens: the app icon mark beside the
/// Benthyo wordmark and its kicker. One widget so welcome, sign-in and
/// splash can never drift apart again (the welcome once shipped a generic
/// waves glyph instead). [heroTag] flies the mark between screens.
class BenthyoLockup extends StatelessWidget {
  const BenthyoLockup({
    super.key,
    this.iconSize = 44,
    this.heroTag,
    this.alignment = CrossAxisAlignment.start,
  });

  final double iconSize;
  final String? heroTag;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final mark = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Image.asset(
        'assets/brand/icon-1024.png',
        width: iconSize,
        height: iconSize,
        fit: BoxFit.cover,
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (heroTag == null) mark else Hero(tag: heroTag!, child: mark),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: alignment,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Benthyo',
              style: Theme.of(context).textTheme.displayLarge!.copyWith(
                    fontSize: iconSize * 0.62,
                    height: 1,
                    color: Colors.white,
                  ),
            ),
            Text(
              'DIVE LOG · SITES · SPECIES',
              style: Theme.of(context).textTheme.labelSmall!.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: AppColors.mint,
                  ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The standard page header of the mockups: `.k` kicker over the display
/// title ([titleSize] override on the display role), with optional controls
/// on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.kicker,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.titleSize = 34,
    this.onBack,
  });

  final String kicker;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final double titleSize;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    // The one header pattern: action row on top (back left, actions right),
    // then kicker over the title below it. Every inner page uses this, so
    // navigation reads the same everywhere; photo heroes keep their own
    // overlay buttons (site/species/dive detail), tab roots keep theirs.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onBack != null || actions.isNotEmpty)
          Row(
            children: [
              if (onBack != null)
                AppIconButton(icon: Icons.arrow_back, onTap: onBack),
              const Spacer(),
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                actions[i],
              ],
            ],
          ),
        if (onBack != null || actions.isNotEmpty) const SizedBox(height: 14),
        Kicker(kicker, color: kickerOn(context)),
        const SizedBox(height: 7),
        Text(
          title,
          style: Theme.of(context).textTheme.displayLarge!.copyWith(
                fontSize: titleSize,
                color: inkOn(context),
              ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  fontSize: 13.5,
                  color: ink2On(context),
                ),
          ),
        ],
      ],
    );
  }
}

/// A `.k` section label with an optional trailing widget (link, button).
class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    super.key,
    this.trailing,
    this.color,
    this.kicker,
  });

  final String title;
  final Widget? trailing;
  final Color? color;

  /// A small line above the title, as the mockups lead each section with a
  /// context word ("Within 50 km") over a condensed headline.
  final String? kicker;

  @override
  Widget build(BuildContext context) {
    if (kicker == null) {
      return Row(
        children: [
          Expanded(child: Kicker(title, color: color)),
          if (trailing != null) trailing!,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(kicker!, color: color ?? ink3On(context)),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium!.copyWith(
                      fontSize: 24,
                      color: inkOn(context),
                    ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// A big display number over its `.k` label — the stat blocks of the
/// hero headers and profile cards.
class AppStat extends StatelessWidget {
  const AppStat({
    super.key,
    required this.value,
    required this.label,
    this.size = 46,
    this.color,
    this.labelColor,
    this.align = CrossAxisAlignment.start,
  });

  final String value;
  final String label;
  final double size;
  final Color? color;
  final Color? labelColor;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.displayLarge!.copyWith(
          fontSize: size,
          height: 0.9,
          color: color ?? inkOn(context),
        );
    // A plain number counts up like a gauge; anything with units or decimals
    // is already a finished reading and stays put.
    final parsed = int.tryParse(value.replaceAll(',', ''));
    return Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: [
        parsed == null
            ? Text(value, style: style)
            : CountUp(value: parsed, style: style),
        const SizedBox(height: 6),
        Kicker(label, color: labelColor ?? ink2On(context)),
      ],
    );
  }
}
