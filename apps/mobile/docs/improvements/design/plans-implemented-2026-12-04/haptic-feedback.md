# Fix: Saving, claiming and cancelling happen in silence

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/haptic-feedback
- **Needs new dependency**: none (the app's `AppSound` already maps success/error to haptics)

## Why

The app already buzzes on tabs, toggles, sheets and dives, but several completed writes and failures only show a snackbar. The hand gets no confirmation at the moment that matters: a claim sent, a review submitted, a booking cancelled, a save that failed. The same `AppSound` moments used elsewhere cover these with no new package.

## Where

`lib/core/sound/app_sound.dart:130-134` already maps moments to haptics:

```dart
// lib/core/sound/app_sound.dart:130-134 — current
      SoundMoment.tap || SoundMoment.notify => HapticFeedback.lightImpact(),
      HapticFeedback.selectionClick(),
      SoundMoment.send || SoundMoment.success => HapticFeedback.mediumImpact(),
      SoundMoment.error => HapticFeedback.heavyImpact(),
```

These flows show a result snackbar and never call `AppSound.play`:

```dart
// lib/features/operators/operator_claim_screen.dart:62-72 — current
      ref.invalidate(myOperatorClaimProvider(widget.operatorId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Claim sent for review.')),
        );
        context.pop();
      }
    } catch (e) {
      setState(() => _sending = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
```

```dart
// lib/features/discovery/widgets/site_review_sheet.dart:147-157 — current
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Review submitted')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
```

```dart
// lib/features/medical/medical_form_screen.dart:74-84 — current
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Medical form signed')),
        );
...
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("The form didn't go through. ..."),
```

```dart
// lib/features/operators/waiver_sign_screen.dart:91-93 — current
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Waiver signed successfully')),
        );
```

```dart
// lib/features/bookings/booking_list_screen.dart:97-105 — current
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Booking cancelled')),
          );
...
        ScaffoldMessenger.of(context).showSnackBar(
```

```dart
// lib/features/trips/trip_detail_screen.dart:257-268 — current
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invited @${username.replaceFirst('@', '')}')),
        );
...
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not invite: $error')),
        );
```

```dart
// lib/features/trips/trip_list_screen.dart:219 — current
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create the trip: $error')),
```

```dart
// lib/features/gear/gear_list_screen.dart:228 and :371 — current
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update gear: $error')),
```

```dart
// lib/features/profile/public_profile_screen.dart:263 — current
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update follow: $error')),
```

```dart
// lib/features/profile/settings_screen.dart:121 — current
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not save preference')),
```

```dart
// lib/features/bookings/trip_album_screen.dart:69 — current
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove the photo: $error')),
```

## The fix

Before each success snackbar add:

```dart
AppSound.play(SoundMoment.success);
```

Before each error snackbar add:

```dart
AppSound.play(SoundMoment.error);
```

Example at the claim flow:

```dart
// operator_claim_screen.dart — target
      ref.invalidate(myOperatorClaimProvider(widget.operatorId));
      if (mounted) {
        AppSound.play(SoundMoment.success);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Claim sent for review.')),
        );
        context.pop();
      }
    } catch (e) {
      setState(() => _sending = false);
      if (mounted) {
        AppSound.play(SoundMoment.error);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
```

Add the import `import '../../core/sound/app_sound.dart';` (adjust depth) to each file that does not already import it. `booking_create_screen.dart` and `dive_log_create_screen.dart` already call `AppSound`, and are not in this list.

## Steps

1. For each file under "Where", add the import if missing.
2. Insert `AppSound.play(SoundMoment.success);` immediately before each success snackbar listed.
3. Insert `AppSound.play(SoundMoment.error);` immediately before each error snackbar listed.
4. Insert nothing else; do not wrap the snackbar in a helper.

## Check it

- `dart analyze` exits clean.
- `grep -c "AppSound.play" lib/features/operators/operator_claim_screen.dart` → 2.
- `grep -c "AppSound.play" lib/features/discovery/widgets/site_review_sheet.dart` → 2.
- `grep -c "AppSound.play" lib/features/medical/medical_form_screen.dart` → 2.
- Manual: with haptics on, send a claim; the phone gives a medium tap exactly when the confirmation appears. Fail a save (airplane mode) and the heavier error tap fires.

## Don't touch

- Tabs, toggles, sheets, cards and dive saves: they already call `AppSound` (verified above).
- Validation snackbars like "Enter your name before confirming." (`verify_dive_screen.dart:335`): they are not a completed action or a failed request, and the app has no warning moment.
- The mixed `_snack(message)` helpers in `suggest_site_screen.dart` and `training_verification_flow.dart`: same call serves validation and success, so a blanket haptic would be wrong; leave them.
- No new dependency, no change to `AppSound`.

## STOP if

- A snackbar in "Where" no longer matches its quote or its success/error meaning.
- A file already calls `AppSound.play` for that same snackbar (do not double).
- A check fails twice.

## When you're done

Claim, review, save and cancel answer with a tap. Send a claim with haptics on.
