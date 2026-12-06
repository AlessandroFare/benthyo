import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../icons/benthyo_icons.dart';
import '../navigation/tab_scroll_registry.dart';
import '../supabase/supabase_client.dart';
import '../theme/app_theme.dart';

class MainNavigationBar extends ConsumerWidget {
  const MainNavigationBar({super.key, required this.currentRoute});

  /// The tab screen this bar sits on, e.g. `/map`. Selecting by route (not
  /// index) keeps the highlight right when the signed-out bar is shorter.
  final String currentRoute;

  static const _signedInTabs = <_NavTab>[
    _NavTab(
      glyph: BenthyoGlyph.compass,
      label: 'Explore',
      tooltip: 'Explore dive sites on the map',
      route: '/map',
    ),
    _NavTab(
      glyph: BenthyoGlyph.logbook,
      label: 'My Dives',
      tooltip: 'Your dive logbook',
      route: '/dive-logs',
    ),
    _NavTab(
      glyph: BenthyoGlyph.entryBoat,
      label: 'Trips',
      tooltip: 'Your trips and bookings',
      route: '/trips',
    ),
    _NavTab(
      glyph: BenthyoGlyph.shell,
      label: 'Sea life',
      tooltip: 'Species catalogue and sightings',
      route: '/species',
    ),
    _NavTab(
      glyph: BenthyoGlyph.profile,
      label: 'Profile',
      tooltip: 'Your profile and settings',
      route: '/profile',
    ),
  ];

  /// Signed out, the chart, the field guide and the sightings feed are public
  /// reads; logging needs an account, so the last tab opens sign-in and
  /// returns to the screen the visitor was reading.
  static const _guestTabs = <_NavTab>[
    _NavTab(
      glyph: BenthyoGlyph.compass,
      label: 'Explore',
      tooltip: 'Explore dive sites on the map',
      route: '/map',
    ),
    _NavTab(
      glyph: BenthyoGlyph.shell,
      label: 'Sea life',
      tooltip: 'Species catalogue and sightings',
      route: '/species',
    ),
    _NavTab(
      glyph: BenthyoGlyph.profile,
      label: 'Sign in',
      tooltip: 'Sign in to log dives',
      route: '/login',
    ),
  ];

  /// The nav keeps its dark chart colour; glass only adds the refraction and
  /// rim the map chrome already has, so the two dark surfaces read as one
  /// material. Slightly more opaque than the map panels, which sit over a busy
  /// map rather than over readable page content.
  static const _glass = LiquidGlassSettings(
    // Opaque enough that the bar stays the same dark chart material over a
    // white page as it does over the map; thinner glass turned milky there.
    glassColor: Color(0xDB07242F),
    thickness: 20,
    blur: 10,
    frost: 1.5,
    frostOpacity: 0.35,
    blurWeight: 1.0,
    refractiveIndex: 1.16,
    chromaticAberration: 0.004,
    saturation: 1.2,
    lightIntensity: 0.4,
    rimShade: 0.6,
    rimShadeEnds: 0.2,
    rimLight: 0.5,
    bodyShade: 0.15,
    shadowElevation: 1,
  );

  void _go(BuildContext context, _NavTab tab) {
    HapticFeedback.selectionClick();
    if (tab.route == currentRoute) {
      TabScrollRegistry.reselect(tab.route);
      return;
    }
    if (tab.route == '/login') {
      // Push, so the chart stays behind and back returns to it.
      context.push('/login?next=${Uri.encodeComponent(currentRoute)}');
      return;
    }
    context.go(tab.route);
  }

  /// The inner display puts the system column on the right (a wide right
  /// inset). There the tabs belong in a vertical rail beside the column, not
  /// stretched across the bottom of a 951pt screen.
  static bool useRail(BuildContext context) {
    final media = MediaQuery.of(context);
    return media.size.width >= 700 && media.padding.right >= 60;
  }

  /// Width reserved for the rail *and* the system column it sits beside.
  static double railWidth(BuildContext context) =>
      88 + MediaQuery.paddingOf(context).right;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(currentUserProvider) != null;
    final tabs = signedIn ? _signedInTabs : _guestTabs;
    final currentIndex = tabs.indexWhere((tab) => tab.route == currentRoute);
    final labelStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          fontSize: 10.5,
          letterSpacing: 0,
          fontWeight: FontWeight.w600,
        );

    // A floating instrument panel, not a bar pinned to the screen edge: the
    // same dark chart material as the map chrome, so the light pages get one
    // deliberate dark object instead of a second white surface.
    //
    // The current tab is marked the way iOS marks it — a filled icon and one
    // accent colour — instead of a block parked behind it. Five tabs on a phone
    // still leave each item narrow, so a selection block reads as a ball, and
    // the bar stops looking like a tab bar.
    if (useRail(context)) {
      final inset = MediaQuery.paddingOf(context).right;
      return Padding(
        padding: EdgeInsets.fromLTRB(8, 16, inset, 16),
        child: Center(
          child: SizedBox(
            width: 70,
            child: GlassContainer(
              useOwnLayer: true,
              height: tabs.length * 54.0 + 12,
              clipBehavior: Clip.antiAlias,
              shape: const LiquidRoundedSuperellipse(borderRadius: 28),
              settings: _glass,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    SizedBox(
                      height: 54,
                      child: _NavItem(
                        tab: tabs[i],
                        selected: i == currentIndex,
                        labelStyle: labelStyle,
                        onTap: () => _go(context, tabs[i]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: GlassContainer(
          useOwnLayer: true,
          height: 62,
          clipBehavior: Clip.antiAlias,
          shape: const LiquidRoundedSuperellipse(borderRadius: 28),
          settings: _glass,
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: _NavItem(
                    tab: tabs[i],
                    selected: i == currentIndex,
                    labelStyle: labelStyle,
                    onTap: () => _go(context, tabs[i]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.labelStyle,
    required this.onTap,
  });

  final _NavTab tab;
  final bool selected;
  final TextStyle? labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // One pale ink for both surfaces the bar floats over: the map, and a white
    // page where the glass picks up light and the chart grey goes muddy.
    final color = selected ? AppColors.data : const Color(0xFFB6CCCE);

    return Semantics(
      button: true,
      selected: selected,
      label: tab.tooltip,
      child: Tooltip(
        message: tab.tooltip,
        child: InkResponse(
          onTap: onTap,
          containedInkWell: true,
          highlightShape: BoxShape.rectangle,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.06 : 1,
                duration: const Duration(milliseconds: 220),
                // A touch of overshoot: the tab lands rather than glides.
                curve: AppCurves.spring,
                child: BenthyoIcon(
                  glyph: tab.glyph,
                  size: 21,
                  color: color,
                  strokeWidth: selected ? 2.15 : 1.85,
                ),
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    style: (labelStyle ?? const TextStyle()).copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                    child: Text(tab.label, maxLines: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTab {
  const _NavTab({
    required this.glyph,
    required this.label,
    required this.tooltip,
    required this.route,
  });

  final BenthyoGlyph glyph;
  final String label;
  final String tooltip;
  final String route;
}
