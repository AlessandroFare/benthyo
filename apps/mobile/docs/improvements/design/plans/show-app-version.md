# Fix: Settings shows a hardcoded version

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/show-app-version
- **Needs new dependency**: `package_info_plus` (read version and build number at runtime)

## Why

When a diver reports a bug, the first useful question is which build they are on, and Settings answers with a literal `1.0.0` that will be wrong on the next release. The real version and build number should come from the installed package and be visible at the bottom of Settings.

## Where

```dart
// lib/features/profile/settings_screen.dart:502-513 — current
          _ChartRow(
            icon: Icons.info_outline,
            title: 'About Benthyo',
            subtitle: 'Version 1.0.0',
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'Benthyo',
              applicationVersion: '1.0.0',
```

and the list ends at `settings_screen.dart:544-545`:

```dart
// current
            onTap: () => _confirmDeleteAccount(context, ref),
          ),
        ],
```

`grep -r "PackageInfo\|package_info_plus" lib` finds nothing.

## The fix

New file `lib/core/app_info/app_version.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../theme/app_theme.dart';

/// The installed package's version and build, read once per process.
final appVersionProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

/// A dim line with the version and build, for the bottom of Settings.
class VersionIndicator extends ConsumerWidget {
  const VersionIndicator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(appVersionProvider).valueOrNull;
    if (info == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Text(
        '${info.appName} ${info.version} (${info.buildNumber})',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context)
              .colorScheme
              .onSurfaceVariant
              .withValues(alpha: 0.6),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
```

In `settings_screen.dart`, make the About row read the same source and put the dim line at the end of the list:

```dart
// lib/features/profile/settings_screen.dart — target for the About row
          _ChartRow(
            icon: Icons.info_outline,
            title: 'About Benthyo',
            subtitle: ref.watch(appVersionProvider).when(
                  data: (info) =>
                      'Version ${info.version} (${info.buildNumber})',
                  loading: () => 'Version',
                  error: (_, __) => 'Version',
                ),
            onTap: () async {
              final info = await ref.read(appVersionProvider.future);
              if (!context.mounted) return;
              showAboutDialog(
                context: context,
                applicationName: 'Benthyo',
                applicationVersion: '${info.version} (${info.buildNumber})',
                applicationLegalese:
                    'B2B-anchored citizen-science platform for scuba diving.\n'
                    'MIT license.',
                children: const [
                  SizedBox(height: 12),
                  Text(
                    'Benthyo lets you log dives, discover sites, and record '
                    'marine species sightings — data that feeds a GBIF-exportable '
                    'observation layer with contributor attribution.',
                  ),
                ],
              );
            },
          ),
```

```dart
// lib/features/profile/settings_screen.dart — end of the ListView
            onTap: () => _confirmDeleteAccount(context, ref),
          ),
          const VersionIndicator(),
        ],
```

Add `import '../../core/app_info/app_version.dart';` to the screen.

## Steps

1. Add `package_info_plus` to `pubspec.yaml` dependencies (`flutter pub add package_info_plus`).
2. Create `lib/core/app_info/app_version.dart` exactly as above.
3. Replace the About row with the target version, keeping every other argument of the dialog.
4. Add `const VersionIndicator(),` as the last child of the Settings `ListView`.
5. Do not touch the privacy, terms, data-download or delete rows.

## Check it

- `dart analyze` exits clean.
- `grep -c "VersionIndicator" lib/features/profile/settings_screen.dart` → 1.
- `grep -c "Version 1.0.0" lib/features/profile/settings_screen.dart` → 0.
- `grep -c "PackageInfo" lib/core/app_info/app_version.dart` → 1.
- Manual: open Settings; the About row and the dim line at the bottom show the pubspec's version and build (e.g. `1.0.0 (1)`), and the About dialog repeats it.

## Don't touch

- The version in `pubspec.yaml`: this plan reads it, it does not change it.
- Shorebird: the app does not use it, so no patch number is needed.
- The dashboard's own version display (different app).

## STOP if

- `showAboutDialog` in Settings no longer matches the quote.
- `pubspec.yaml` already has `package_info_plus` (skip the dependency step).
- A check fails twice.

## When you're done

Settings shows the real version and build number. Open Settings and look at About.
