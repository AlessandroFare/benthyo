# Fix: After an update nothing says what changed

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/in-app-changelog
- **Needs new dependency**: `package_info_plus` (read the running version) and `pub_semver` (compare versions)

## Why

The app ships updates and the diver never learns what changed, so a fixed bug or a requested feature goes unnoticed. A one-time "what's new" sheet on the first open after an update closes that loop; it must not appear on a fresh install.

## Where

`lib/main.dart:105-112` — the app builds its router and never asks whether this is a new version:

```dart
// lib/main.dart:105-112 — current
      // One place for the tap sound: every button, InkWell and nav item.
      builder: (context, child) =>
          TapSoundRegion(child: child ?? const SizedBox.shrink()),
    );
```

`lib/features/profile/settings_screen.dart:506` — the version is a hardcoded string, so nothing knows the real version either:

```dart
// lib/features/profile/settings_screen.dart:506 — current
          subtitle: 'Version 1.0.0',
```

There is no changelog file anywhere (`grep -r "changelog\|whats_new\|last_seen_version" lib` finds nothing).

## The fix

Persist the last version the diver saw, compare it with the running version, and show the unseen lines in one sheet after the first frame. Use `lib/core/sound/app_sound.dart:44-45` as the exemplar for reading a persisted preference with `SharedPreferences`.

New file `lib/core/changelog/changelog.dart`:

```dart
import 'package:pub_semver/pub_semver.dart';

/// One line per shipped change. Keys are the app's own version name, so a
/// diver who jumps two releases sees both. Newest first.
class ChangelogEntry {
  const ChangelogEntry({required this.version, required this.changes});

  final String version;
  final List<String> changes;
}

const List<ChangelogEntry> kChangelog = [
  ChangelogEntry(
    version: '1.0.0',
    changes: [
      'Explore dive sites on the chart, offline after the first open.',
      'Log dives with depth, gas and the marine life you met.',
      'Follow the sea life catalogue and see what other divers spotted.',
    ],
  ),
];

/// Everything shipped after [lastSeen] up to [current], in release order.
List<String> unseenChanges({
  required String lastSeen,
  required String current,
}) {
  final seen = Version.parse(lastSeen);
  final now = Version.parse(current);
  final result = <String>[];
  for (final entry in kChangelog) {
    final version = Version.parse(entry.version);
    if (version > seen && version <= now) result.addAll(entry.changes);
  }
  return result;
}
```

New file `lib/core/changelog/changelog_gate.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import 'changelog.dart';

const _lastSeenKey = 'last_seen_version';

/// Resolves what to show once per process. Null means "nothing to show".
final changelogProvider = FutureProvider<List<String>?>((ref) async {
  final current = (await PackageInfo.fromPlatform()).version;
  final prefs = await SharedPreferences.getInstance();
  final lastSeen = prefs.getString(_lastSeenKey);

  // First install: nothing to catch up on. Save and never show.
  if (lastSeen == null) {
    await prefs.setString(_lastSeenKey, current);
    return null;
  }
  if (lastSeen == current) return null;

  final changes = unseenChanges(lastSeen: lastSeen, current: current);
  if (changes.isEmpty) {
    await prefs.setString(_lastSeenKey, current);
    return null;
  }
  return changes;
});

/// Shows the unseen changelog once, after the first frame, above the router.
class ChangelogGate extends ConsumerStatefulWidget {
  const ChangelogGate({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<ChangelogGate> createState() => _ChangelogGateState();
}

class _ChangelogGateState extends ConsumerState<ChangelogGate> {
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
  }

  Future<void> _maybeShow() async {
    final changes = await ref.read(changelogProvider.future);
    if (!mounted || changes == null || changes.isEmpty) return;
    final current = (await PackageInfo.fromPlatform()).version;
    final prefs = await SharedPreferences.getInstance();
    // Mark seen as soon as it is on screen; a killed app still saw it.
    await prefs.setString(_lastSeenKey, current);
    if (!mounted) return;
    final context = widget.navigatorKey.currentContext;
    if (context == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("What's new", style: textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.md),
                for (final change in changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('—  '),
                        Expanded(
                          child: Text(change, style: textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

In `BenthyoApp` (`lib/main.dart`), hold the router's navigator key so the gate can open a sheet above it:

```dart
// lib/main.dart — add a top-level key next to _sentryDsn
final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
```

and change the `MaterialApp.router` call:

```dart
// lib/main.dart — target
    return MaterialApp.router(
      navigatorKey: _rootNavigatorKey,
      title: 'Benthyo',
      debugShowCheckedModeBanner: false,
      // ...existing theme lines unchanged...
      builder: (context, child) => ChangelogGate(
        navigatorKey: _rootNavigatorKey,
        child: TapSoundRegion(child: child ?? const SizedBox.shrink()),
      ),
    );
```

## Steps

1. Create `lib/core/changelog/changelog.dart` exactly as above.
2. Create `lib/core/changelog/changelog_gate.dart` exactly as above.
3. In `lib/main.dart`, add the `import 'core/changelog/changelog_gate.dart';` near the other core imports, add `_rootNavigatorKey`, pass `navigatorKey: _rootNavigatorKey` to `MaterialApp.router`, and wrap the builder exactly as shown. Leave the two theme blocks and the rest of the method untouched.
4. In `lib/features/profile/settings_screen.dart`, leave the hardcoded subtitle alone: finding 15 replaces it with the real version and build in a separate plan.

## Check it

- `dart analyze` exits clean.
- `grep -c "ChangelogGate" lib/main.dart` → 1.
- `grep -c "unseenChanges" lib/core/changelog/changelog.dart` → 1.
- `grep -c "last_seen_version" lib/core/changelog/changelog_gate.dart` → 2 (the key constant is used twice: read and write). If the count differs, check the constant was not duplicated with a different name.
- Manual: run the app once (first install path), confirm no sheet; bump `version` in `pubspec.yaml` to `1.0.1`, add a `1.0.1` entry, run again, confirm the sheet lists the new line once and not the second time.

## Don't touch

- Do not add localization: the app is English-only today (no `localizationsDelegates` in `MaterialApp`), so one list is correct.
- Do not remote-fetch the changelog; the article's remote option needs a backend the app does not have, and the map is enough for launch.
- No refactors in `settings_screen.dart`, no version display work (that is plan 15).

## STOP if

- The `builder:` block in `lib/main.dart` no longer matches the excerpt.
- `MaterialApp.router` already has a `navigatorKey` (then wire the gate to the existing key instead of adding a second).
- A check fails twice.

## When you're done

Opening a new version now shows a one-time "What's new" sheet. Bump the pubspec version and open Settings to see it.
