# Fix: The keyboard stays over a form while you scroll

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/dismiss-keyboard-on-scroll
- **Needs new dependency**: none

## Why

On a longer form the diver finishes a field and swipes to see the rest, but the keyboard keeps covering the lower half until they dismiss it by hand. Swiping is the signal that typing is done, so the scroll should close the keyboard.

## Where

These scrollables contain text fields and do not set `keyboardDismissBehavior`:

- `lib/features/operators/operator_claim_screen.dart:87` — `child: ListView(` (5 fields)
- `lib/features/bookings/booking_create_screen.dart:254` — `child: SingleChildScrollView(` (2 fields)
- `lib/features/dive_sites/suggest_site_screen.dart:143` — `child: ListView(` (7 fields)
- `lib/features/medical/medical_form_screen.dart:117` — `return ListView(` (1 field, many rows below it)
- `lib/features/operators/waiver_sign_screen.dart:117` — `: ListView(` (1 field)
- `lib/features/auth/register_screen.dart:104` — `child: SingleChildScrollView(` (4 fields)
- `lib/features/auth/profile_setup_screen.dart:85` — `body: SingleChildScrollView(` (2 fields)
- `lib/features/sightings/add_sighting_screen.dart:227` — `body: SingleChildScrollView(` (3 fields)

Already set, out of scope: `login_screen.dart:134`, `quick_log_screen.dart:133`, `dive_log_create_screen.dart:1178`.

## The fix

Add the same line to every scrollable above:

```dart
keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
```

For example:

```dart
// operator_claim_screen.dart — target
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
```

Place it as the first named argument inside the scrollable, before `padding`.

## Steps

1. Add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to each of the eight scrollables.
2. Change nothing else.

## Check it

- `dart analyze` exits clean.
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/operators/operator_claim_screen.dart` → 1.
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/auth/register_screen.dart` → 1.
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/sightings/add_sighting_screen.dart` → 1.
- Manual: open the operator claim form, focus the email field, swipe up; the keyboard slides away and the rest of the form is visible.

## Don't touch

- `lib/features/social/chat_screen.dart:449`: chat is the exception, scrolling up must not close the composer.
- `site_review_sheet.dart` and `suggest_correction_sheet.dart`: their field sits in a non-scrolling dialog/sheet body; there is nothing to scroll.
- Fields inside `showDialog` forms with their own `SingleChildScrollView` are out of this list only if they already set the behaviour; check before editing.
- No new dependency.

## STOP if

- A scrollable in "Where" no longer contains a text field.
- A file already sets the behaviour (login, quick log, dive log create).
- A check fails twice.

## When you're done

Scrolling a form closes the keyboard. Swipe the operator claim form while typing.
