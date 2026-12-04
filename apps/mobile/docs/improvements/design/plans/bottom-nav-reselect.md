# Fix: Tapping the current tab does nothing

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/bottom-nav-reselect
- **Needs new dependency**: none

## Why

The bottom bar is custom and every tap routes to the tab again, even when it is already open. Native app users tap the current tab to jump back to the top of a long list; here nothing happens, so they scroll by hand.

## Where

`lib/core/widgets/main_navigation.dart:98-105` — the handler routes unconditionally:

```dart
// lib/core/widgets/main_navigation.dart:98-105 — current
  void _go(BuildContext context, _NavTab tab) {
    HapticFeedback.selectionClick();
    if (tab.route == '/login') {
      // Push, so the chart stays behind and back returns to it.
      context.push('/login?next=${Uri.encodeComponent(currentRoute)}');
      return;
    }
    context.go(tab.route);
  }
```

The tab scrollables have no controller to drive:

- `lib/features/dive_logs/dive_log_list_screen.dart:192` — `child: StaggeredListAnimation(`
- `lib/features/trips/trip_list_screen.dart:38` — `return ListView(`
- `lib/features/species/species_browser_screen.dart:183` — `child: StaggeredListAnimation(`
- `lib/features/sightings/sightings_feed_screen.dart:157` — `child: ListView.builder(`
- `lib/features/profile/profile_screen.dart:149` — `return ListView(`

`lib/core/widgets/staggered_list_animation.dart:26-27` builds a `ListView.builder` with no controller parameter.

## The fix

1. New file `lib/core/navigation/tab_scroll_registry.dart`:

```dart
import 'package:flutter/widgets.dart';

/// One scroll controller per bottom-bar tab, app-lifetime. The bar is always
/// mounted, so the controllers are never disposed while a page uses them.
class TabScrollRegistry {
  TabScrollRegistry._();

  static final Map<String, ScrollController> _controllers = {};

  static ScrollController controllerFor(String route) =>
      _controllers.putIfAbsent(route, ScrollController.new);

  /// Tapping the open tab scrolls it back to the top. The map has no
  /// scrollable, so its call is a no-op.
  static void reselect(String route) {
    final controller = _controllers[route];
    if (controller == null || !controller.hasClients) return;
    if (controller.offset <= 0) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }
}
```

2. `StaggeredListAnimation` gains an optional controller:

```dart
// lib/core/widgets/staggered_list_animation.dart — target
  const StaggeredListAnimation({
    super.key,
    required this.children,
    this.maxStaggeredItems = 12,
    this.baseDelayMs = 0,
    this.staggerMs = 50,
    this.durationMs = 360,
    this.spacing,
    this.controller,
  });

  final ScrollController? controller;
...
    return ListView.builder(
      controller: controller,
      itemCount: children.length,
```

3. In `MainNavigationBar._go`, before the login branch:

```dart
// lib/core/widgets/main_navigation.dart — target
  void _go(BuildContext context, _NavTab tab) {
    HapticFeedback.selectionClick();
    if (tab.route == currentRoute) {
      TabScrollRegistry.reselect(tab.route);
      return;
    }
    if (tab.route == '/login') {
      // ...unchanged...
```

4. Attach the controllers:

```dart
// dive_log_list_screen.dart:192
child: StaggeredListAnimation(
  controller: TabScrollRegistry.controllerFor('/dive-logs'),
  children: [

// species_browser_screen.dart:183
child: StaggeredListAnimation(
  controller: TabScrollRegistry.controllerFor('/species'),
  children: [

// sightings_feed_screen.dart:157
child: ListView.builder(
  controller: TabScrollRegistry.controllerFor('/species'),
  ...

// trip_list_screen.dart:38
return ListView(
  controller: TabScrollRegistry.controllerFor('/trips'),

// profile_screen.dart:149
return ListView(
  controller: TabScrollRegistry.controllerFor('/profile'),
```

## Steps

1. Create `lib/core/navigation/tab_scroll_registry.dart` exactly as above.
2. Add `controller` to `StaggeredListAnimation` and pass it to the `ListView.builder`.
3. Add the reselect branch to `_go`.
4. Attach the five controllers, importing the registry in those files and in `main_navigation.dart`.

## Check it

- `dart analyze` exits clean.
- `grep -c "TabScrollRegistry" lib/core/widgets/main_navigation.dart` → 1.
- `grep -c "TabScrollRegistry.controllerFor" lib/features/profile/profile_screen.dart` → 1.
- `grep -c "TabScrollRegistry.controllerFor" lib/features/species/species_browser_screen.dart` → 1.
- Manual: on My Dives, scroll halfway down, tap My Dives again: the list animates to the top. Do the same on Trips, Sea life and Profile.

## Don't touch

- The map tab: the chart has no scrollable; reselect is intentionally a no-op there.
- The `/login` push branch and the guest tab list.
- `RefreshIndicator` and the pull-to-refresh haptic.
- No new dependency.

## STOP if

- `_go` no longer matches the quote.
- A tab screen is wrapped in a `PrimaryScrollController` already (then pass its controller instead of creating a second).
- A check fails twice.

## When you're done

Tapping the tab you are already on returns the list to the top. Scroll My Dives and tap the tab again.
