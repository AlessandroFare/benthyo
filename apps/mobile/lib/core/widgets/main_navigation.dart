import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../supabase/supabase_client.dart';
import '../theme/app_theme.dart';
import 'press_scale.dart';

class MainNavigationBar extends ConsumerWidget {
  const MainNavigationBar({super.key, required this.currentRoute});

  /// The tab screen this bar sits on, e.g. `/map`. Selecting by route (not
  /// index) keeps the highlight right when the signed-out bar is shorter.
  final String currentRoute;

  static const _signedInTabs = <_NavTab>[
    _NavTab(
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore,
      label: 'Explore',
      tooltip: 'Explore dive sites on the map',
      route: '/map',
    ),
    _NavTab(
      icon: Icons.book_outlined,
      selectedIcon: Icons.book,
      label: 'My Dives',
      tooltip: 'Your dive logbook',
      route: '/dive-logs',
    ),
    _NavTab(
      icon: Icons.photo_camera_outlined,
      selectedIcon: Icons.photo_camera,
      label: 'Sightings',
      tooltip: 'Marine life you have logged',
      route: '/sightings',
    ),
    _NavTab(
      icon: Icons.biotech_outlined,
      selectedIcon: Icons.biotech,
      label: 'Species',
      tooltip: 'Species catalogue and life list',
      route: '/species',
    ),
    _NavTab(
      icon: Icons.emoji_events_outlined,
      selectedIcon: Icons.emoji_events,
      label: 'Challenges',
      tooltip: 'Monthly leaderboards and challenges',
      route: '/challenges',
    ),
    _NavTab(
      icon: Icons.account_circle_outlined,
      selectedIcon: Icons.account_circle,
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
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore,
      label: 'Explore',
      tooltip: 'Explore dive sites on the map',
      route: '/map',
    ),
    _NavTab(
      icon: Icons.photo_camera_outlined,
      selectedIcon: Icons.photo_camera,
      label: 'Sightings',
      tooltip: 'Marine life seen by divers',
      route: '/sightings',
    ),
    _NavTab(
      icon: Icons.biotech_outlined,
      selectedIcon: Icons.biotech,
      label: 'Species',
      tooltip: 'Species catalogue',
      route: '/species',
    ),
    _NavTab(
      icon: Icons.login_outlined,
      label: 'Sign in',
      tooltip: 'Sign in to log dives',
      route: '/login',
    ),
  ];

  void _go(BuildContext context, _NavTab tab) {
    HapticFeedback.selectionClick();
    if (tab.route == '/login') {
      // Push, so the chart stays behind and back returns to it.
      context.push('/login?next=${Uri.encodeComponent(currentRoute)}');
      return;
    }
    context.go(tab.route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(currentUserProvider) != null;
    final tabs = signedIn ? _signedInTabs : _guestTabs;
    final currentIndex = tabs.indexWhere((tab) => tab.route == currentRoute);
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      fontSize: 11,
      letterSpacing: 0,
      fontWeight: FontWeight.w600,
      color: AppColors.chartInk3,
    );

    // A floating instrument panel, not a bar pinned to the screen edge. It is
    // the same dark chart material as the map chrome and the diver card, so
    // the light pages get one deliberate dark object instead of a second
    // white surface.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.chartPanel,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0x3367E0D2), width: 0.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 18,
                offset: Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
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
    final color = selected ? AppColors.chartInk : AppColors.chartInk3;

    return Semantics(
      button: true,
      selected: selected,
      label: tab.tooltip,
      child: Tooltip(
        message: tab.tooltip,
        child: PressScale(
          scale: 0.94,
          child: InkResponse(
            onTap: onTap,
            containedInkWell: true,
            highlightShape: BoxShape.rectangle,
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    selected ? tab.selectedIcon ?? tab.icon : tab.icon,
                    size: 21,
                    color: color,
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tab.label,
                        maxLines: 1,
                        style: labelStyle?.copyWith(
                          color: color,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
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

class _NavTab {
  const _NavTab({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.route,
    this.selectedIcon,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final String tooltip;
  final String route;
}
