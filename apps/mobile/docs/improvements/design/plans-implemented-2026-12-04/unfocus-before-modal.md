# Fix: The keyboard comes back when a picker closes

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/unfocus-before-modal
- **Needs new dependency**: none

## Why

A form field is still focused when the diver taps a date, a site or a photo picker. The modal opens over the keyboard, and when it closes the keyboard slides back up on the old field even though the diver had moved on. Unfocusing before the modal opens keeps it away.

## Where

`grep -r "FocusManager" lib` finds nothing. These modal openers live in screens that also have text fields:

- `lib/features/dive_logs/dive_log_create_screen.dart:513` — `showDatePicker(` inside `_pickDate`
- `lib/features/dive_logs/dive_log_create_screen.dart:528` — `showOptionSheet<String>(` inside `_pickSite`
- `lib/features/dive_logs/dive_log_create_screen.dart:640` — the certification picker call
- `lib/features/bookings/booking_create_screen.dart:154` — `showDialog` (booking confirmation) from a form with phone/seats fields
- `lib/features/gear/gear_list_screen.dart:245` and `:403` — the add/edit gear dialogs, from a page with a search field
- `lib/features/profile/settings_screen.dart:608` — the settings dialog opener
- `lib/features/social/social_feed_screen.dart:364`, `:401`, `:725` — sheets opened while the composer can be focused
- `lib/features/dive_sites/suggest_site_screen.dart:456` — the map picker sheet from the suggestion form
- `lib/features/sightings/add_sighting_screen.dart:337` — the species picker from the sighting form

## The fix

At the start of each handler that opens the modal, before the call:

```dart
FocusManager.instance.primaryFocus?.unfocus();
```

Example:

```dart
// dive_log_create_screen.dart — target
  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _diveDate,
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
    );
```

Use `FocusManager.instance.primaryFocus`, not `FocusScope.of(context)`: the article explains the difference.

## Steps

1. Open each file under "Where" and find the function or closure that contains the listed call.
2. Add the unfocus line as its first statement.
3. If two calls share one handler (for example two dialogs behind one button), one unfocus at the top of the handler is enough.
4. Change nothing else.

## Check it

- `dart analyze` exits clean.
- `grep -c "FocusManager.instance.primaryFocus" lib/features/dive_logs/dive_log_create_screen.dart` → 3.
- `grep -c "FocusManager.instance.primaryFocus" lib/features/social/social_feed_screen.dart` → 3.
- Manual: in the dive log form, focus "Site" text, then tap the date row; the keyboard closes, the date picker is full height, and after picking the keyboard does not return.

## Don't touch

- Chat's message composer: its modal actions are long-press driven, no field is focused.
- Dialogs that exist only to collect the text (they own the field, nothing above it).
- The bottom sheets that contain their own search field.
- No new dependency.

## STOP if

- A listed line is no longer a modal opener.
- The handler already unfocuses.
- A check fails twice.

## When you're done

Pickers no longer bring the keyboard back. Focus a field, open the date picker, then close it.
