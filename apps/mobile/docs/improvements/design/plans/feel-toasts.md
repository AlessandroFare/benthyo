# Fix: Results still print raw errors in a bare snackbar

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: `feel` skill — move 3 (toasts), from the audit
- **Needs new dependency**: none

## Why

There are ~70 `showSnackBar` calls. Many print the raw exception (`'$e'`), durations are the default, and destructive results (photo removed, booking cancelled) offer no undo. The theme already floats the bar and the haptic/sound moments already fire at most sites — what is missing is one friendly messenger.

## Where

```dart
// lib/core/theme/app_theme.dart — snackBarTheme already exists (floating, ink)
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
```

```dart
// lib/features/operators/operator_claim_screen.dart — current pattern
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
```

Sites printing a raw error include the claim catch, `site_review_sheet.dart` catch, `slot_browser_screen.dart` catches, `settings_screen.dart` link errors and `verify_dive_screen.dart` catch. Destructive undo candidates: photo remove (`trip_album_screen.dart`), booking cancel (`booking_list_screen.dart`).

## The fix

New file `lib/core/widgets/app_messenger.dart`:

```dart
import 'package:material_ui/material_ui.dart';

import '../sound/app_sound.dart';
import '../theme/app_theme.dart';

/// The app's one result toast: friendly copy, sound+haptic pair, optional undo.
class AppMessenger {
  AppMessenger._();

  static void success(BuildContext context, String message) {
    AppSound.play(SoundMoment.success);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  static void error(BuildContext context, String message) {
    AppSound.play(SoundMoment.error);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  static void withUndo(
    BuildContext context, {
    required String message,
    required String undoLabel,
    required VoidCallback onUndo,
  }) {
    AppSound.play(SoundMoment.success);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(label: undoLabel, onPressed: onUndo),
      ),
    );
  }
}
```

Migrate sites in this order, keeping the existing `AppSound.play` calls removed where the helper now plays them (never double):

1. Every raw `Text('$e')` / `Text('$error')` catch → `AppMessenger.error(context, friendlyCopy)`.
2. Success confirmations already playing sound → `AppMessenger.success`.
3. Photo remove and booking cancel → `AppMessenger.withUndo` wired to the existing restore/re-book calls if they exist; if no restore call exists, keep `success` and report (do not invent an undo backend call).

Friendly copy rule: name what failed and what to do next ("Booking didn't go through — check your connection and try again."), never the exception text. Reuse `friendlyAuthMessage` where auth errors already map.

## Steps

1. Create `app_messenger.dart`.
2. Migrate the raw-error sites first, then successes, then the two undo candidates.
3. Delete now-duplicate `AppSound.play` lines at migrated sites.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "AppMessenger" lib/features/bookings/trip_album_screen.dart` → 1.
- `grep -rn "Text('\$e')" lib/features/operators/operator_claim_screen.dart` → 0.
- Manual: force a failed claim (airplane mode): friendly message, error tap, no exception text. Remove a photo: toast offers Undo within 5 s where restore exists.

## Don't touch

- The `SnackBarThemeData` values (floating ink bar is the style).
- Sites already friendly with their own sound call — migrate the call, keep the words.
- No new dependency, no backend changes.

## STOP if

- An undo target has no restore call (leave as success+sound, report).
- A catch's raw error is load-bearing debug info for support (keep it in a comment, not on screen).
- A check fails twice.

## When you're done

Every result reads the same friendly way, and mistakes can be undone. Fail a claim in airplane mode to see it.
