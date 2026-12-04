import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_router.dart';

/// A readable tab title per route, so a browser with several Benthyo tabs can
/// tell them apart. Falls back to the app name.
String titleForPath(String path) {
  final segments = Uri.parse(path).pathSegments;
  final page = switch (segments) {
    ['map'] => 'Explore',
    ['dive-logs'] => 'My dives',
    ['dive-logs', _] => 'Dive log',
    ['trips'] => 'Trips',
    ['trips', _] => 'Trip',
    ['species'] => 'Sea life',
    ['species', 'quiz'] => 'Species quiz',
    ['species', 'identify'] => 'Identify',
    ['species', _] => 'Species',
    ['sightings'] => 'Sightings',
    ['sightings', 'add'] => 'Add a sighting',
    ['saved-sites'] => 'Saved sites',
    ['profile'] => 'Profile',
    ['settings'] => 'Settings',
    ['login'] => 'Sign in',
    ['register'] => 'Create account',
    ['dive-sites', _] => 'Dive site',
    ['operators'] => 'Dive centres',
    _ => null,
  };
  return page == null ? 'Benthyo' : '$page · Benthyo';
}

/// Rebuilds the [Title] on every navigation, above the router's page.
class RouteTitle extends ConsumerWidget {
  const RouteTitle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([
        router.routerDelegate,
        router.routeInformationProvider,
      ]),
      builder: (context, _) {
        final path = router.routeInformationProvider.value.uri.path;
        return Title(
          title: titleForPath(path),
          color: Theme.of(context).colorScheme.surface,
          child: child,
        );
      },
    );
  }
}