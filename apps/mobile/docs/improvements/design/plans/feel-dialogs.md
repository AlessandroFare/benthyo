# Fix: Confirmations are stock dialogs in a custom app

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: `feel` skill — move 2 (sheets/dialogs), from the audit
- **Needs new dependency**: none

## Why

Sheets got their spring; dialogs did not. Fifteen `AlertDialog`s still pop with the stock enter/exit, stock button order and stock padding, in an app whose every other surface comes from the chart language. One shared dialog makes confirmations feel like the app and reads the same everywhere.

## Where

```dart
// lib/features/dive_logs/dive_log_create_screen.dart:1130 — current shape
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this dive?'),
```

All `showDialog` sites (18): booking code, trip album delete, dive-log skill name, dive-log GPS values, dive-log discard, dive-log viewer, suggest-site withdraw, gear form, profile leave-group, settings type-to-confirm, correction message, photo viewer, moderation reason/confirm, dead-letter details, trip invite, trip delete.

## The fix

New file `lib/core/widgets/app_dialog.dart` — one chart-styled dialog used by all sites. It keeps the existing return types:

```dart
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Chart-styled confirmation/input dialog. Same futures as the call sites had:
/// confirm resolves true, cancel resolves false/null.
Future<bool?> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}
```

Migrate confirm sites to it (discard dive, withdraw suggestion, delete trip/photo, leave group, moderation confirm, booking cancel). Input dialogs (skill name, GPS values, invite username, moderation reason, type-to-confirm, booking code) keep their fields: restyle only the shell (background, radius, button order Cancel → primary) in place, one at a time. Viewer/Qr/dead-letter detail dialogs keep their content, shell only.

## Steps

1. Create `app_dialog.dart`.
2. Migrate the boolean confirms first.
3. Restyle the input/detail shells in place; keep every controller and validator.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "showAppConfirmDialog" lib/features/dive_logs/dive_log_create_screen.dart` → 1.
- Manual: discard a started dive; delete a trip photo; invite by username — all three dialogs share the chart surface and button order; Escape/back cancels safely.

## Don't touch

- Dialog contents, validation, and return values.
- The spring sheet (separate plan) and the `showDatePicker` platform picker.
- No new dependency.

## STOP if

- A dialog's result type changes under the helper (keep `bool?` semantics: barrier dismiss = null ≈ cancel at every existing call site — verify each).
- A check fails twice.

## When you're done

Confirmations look and behave like the rest of the app. Discard a dive halfway through logging to see it.
