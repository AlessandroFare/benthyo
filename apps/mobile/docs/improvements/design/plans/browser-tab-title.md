# Fix: Every browser tab says the same thing

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/browser-tab-title
- **Needs new dependency**: none

## Why

On the web every tab, bookmark and history entry is titled `Benthyo`. With three tabs open (a site, a species, settings) the diver cannot tell them apart. The nearest `Title` widget above the page sets the tab title, and one wrapper in the app builder can keep it in sync with the route.

## Where

```dart
// lib/main.dart:110-113 — current
    return MaterialApp.router(
      title: 'Benthyo',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
```

```dart
// lib/core/router/app_router.dart:70-79 — current
final appRouterProvider = Provider<GoRouter>((ref) {
...
  return GoRouter(
```

`grep -r "Title(" lib` only finds `ListTile(title:)`; no page sets a browser title, and `onGenerateTitle` is not used.

## The fix

New file `lib/core/router/route_title.dart`:

```dart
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
```

Wrap the builder's child in `lib/main.dart`:

```dart
// lib/main.dart — target
      builder: (context, child) => RouteTitle(
        child: TapSoundRegion(child: child ?? const SizedBox.shrink()),
      ),
```

and import `core/router/route_title.dart`.

If the builder already contains other wrappers (changelog, asset prewarm, text scale), put `RouteTitle` directly around `TapSoundRegion` and leave the others outside.

## Steps

1. Create `lib/core/router/route_title.dart` exactly as above.
2. In `lib/main.dart`, import it and wrap the builder child as shown.

## Check it

- `dart analyze` exits clean.
- `grep -c "RouteTitle" lib/main.dart` → 1.
- `grep -c "titleForPath" lib/core/router/route_title.dart` → 2 (definition and use).
- Manual on the web build: open `/map`, then a dive site, then Settings; the browser tab reads `Explore · Benthyo`, `Dive site · Benthyo`, `Settings · Benthyo`. Back returns to the previous title.

## Don't touch

- `MaterialApp.title`: it is the fallback for platforms without a `Title` ancestor and stays `Benthyo`.
- The router's route table: the titles are derived from the paths; no route changes.
- No new dependency.

## STOP if

- `appRouterProvider` no longer returns a `GoRouter`.
- The builder no longer matches the quoted shape.
- A check fails twice.

## When you're done

The browser tab names the current page. Move between Explore, a site and Settings.
