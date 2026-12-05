# Fix: The new tab controllers break the iOS status-bar tap

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "When a page gives its list its own ScrollController, wrap the Scaffold in PrimaryScrollController"
- **Needs new dependency**: none
- **Prerequisite**: the `bottom-nav-reselect` plan (or an equivalent) attached a controller per tab

## Why

`Scaffold` scrolls to the top when the iOS status bar is tapped, but only while the page's list has no controller of its own. As soon as the tab controllers are attached, the gesture silently stops on My Dives, Trips, Sea life and Profile. Handing the same controller to a `PrimaryScrollController` above the `Scaffold` restores it.

## Where

The tab pages return an `AppScaffold` (which builds the `Scaffold`) with the controller from `TabScrollRegistry` on their list:

- `lib/features/profile/profile_screen.dart:119` — `/profile`
- `lib/features/trips/trip_list_screen.dart:21` — `/trips`
- `lib/features/dive_logs/dive_log_list_screen.dart:101` — `/dive-logs`
- `lib/features/species/marine_life_screen.dart:29` — `/species` (owns both the species and sightings lists)

## The fix

If `lib/core/navigation/tab_scroll_registry.dart` does not exist yet, create it:

```dart
import 'package:flutter/widgets.dart';

class TabScrollRegistry {
  TabScrollRegistry._();

  static final Map<String, ScrollController> _controllers = {};

  static ScrollController controllerFor(String route) =>
      _controllers.putIfAbsent(route, ScrollController.new);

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

Wrap each tab page's scaffold with the same controller the list uses:

```dart
// profile_screen.dart:119 — target
return PrimaryScrollController(
  controller: TabScrollRegistry.controllerFor('/profile'),
  child: AppScaffold(
    // ...unchanged...
  ),
);
```

```dart
// trip_list_screen.dart:21
return PrimaryScrollController(
  controller: TabScrollRegistry.controllerFor('/trips'),
  child: AppScaffold(...),
);

// dive_log_list_screen.dart:101
return PrimaryScrollController(
  controller: TabScrollRegistry.controllerFor('/dive-logs'),
  child: AppScaffold(...),
);

// marine_life_screen.dart:29
return PrimaryScrollController(
  controller: TabScrollRegistry.controllerFor('/species'),
  child: AppScaffold(...),
);
```

The list inside each page must use the same controller:

```dart
// profile_screen.dart ListView at :149
ListView(controller: TabScrollRegistry.controllerFor('/profile'), ...)

// trip_list_screen.dart ListView at :38
ListView(controller: TabScrollRegistry.controllerFor('/trips'), ...)

// dive_log_list_screen.dart StaggeredListAnimation at :192
StaggeredListAnimation(
  controller: TabScrollRegistry.controllerFor('/dive-logs'), ...)

// species_browser_screen.dart StaggeredListAnimation at :183
StaggeredListAnimation(
  controller: TabScrollRegistry.controllerFor('/species'), ...)

// sightings_feed_screen.dart ListView.builder at :157
ListView.builder(
  controller: TabScrollRegistry.controllerFor('/species'), ...)
```

## Steps

1. Create the registry if missing.
2. Wrap the four `AppScaffold` returns in `PrimaryScrollController` with their route's controller.
3. Ensure each tab list uses the same controller (attach it if the reselect plan did not).
4. Close one extra parenthesis per scaffold.

## Check it

- `dart analyze` exits clean.
- `grep -c "PrimaryScrollController" lib/features/profile/profile_screen.dart` → 1.
- `grep -c "TabScrollRegistry.controllerFor" lib/features/species/marine_life_screen.dart` → 1.
- Manual on iOS: scroll My Dives, tap the status bar, the list returns to the top. Repeat on Trips, Sea life and Profile.

## Don't touch

- The map tab: no scrollable.
- Chat's own `PrimaryScrollController` (covered by `statusbar-tap-scroll`).
- The nav bar's reselect branch.

## STOP if

- A tab list does not use the same controller as its wrapper (the gesture still fails).
- The app is running on Android only: report that the manual iOS check could not be done.
- A check fails twice.

## When you're done

Tapping the status bar on iOS works again on all four scrollable tabs, even though each list now has its own controller. Try it on My Dives after scrolling.