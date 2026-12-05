# Fix: Hidden long-press actions are undiscoverable

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/flutter-slidable-controller
- **Needs new dependency**: none — deliberate adaptation, see below

## Why

users who don't have muscle memory to look for actions behind items by swiping left and right, never find out those actions exist. Programmatically open and close those actions for the first time user opens that page to teach them the gesture.

## Where

The app has no swipe actions. Its hidden actions are long-presses, and nothing teaches them:

```dart
// lib/features/bookings/trip_album_screen.dart:157 — current
                          onLongPress: signedIn
```

```dart
// lib/features/social/chat_screen.dart:475 — current
                              onLongPress: () => id.isEmpty
```

```dart
// lib/features/sightings/sightings_feed_screen.dart:197 — current
                          onLongPress: currentUser != null &&
```

The only hint in the app is the empty-chat copy ("Long-press a message to react"), i.e. visible only when there is nothing to react to.

## The fix (adaptation, recorded)

Do not add `flutter_slidable` or invent swipe-delete: on a dive log, an accidental swipe delete is worse than a hidden long-press. Instead, make the existing long-presses discoverable with the app's own language:

1. **First-use peek (photos):** in the trip album and my-photos grids, the first time a signed-in diver opens the screen, briefly highlight the first photo's delete affordance: show a one-line hint under the app bar — "Long-press a photo to remove it" — using the existing `SoundToggleMarker`-style quiet label, persisted with `SharedPreferences` key `hint_longpress_photo_seen`. Dismiss on first long-press or scroll.
2. **Visible affordance (chat):** add a small "…" affordance is wrong for reactions; instead, in the chat empty state keep the existing sentence, and on the first conversation with messages show the same one-line hint above the composer once (`hint_longpress_react_seen`).
3. **Overflow alternative (feed):** wherever a long-press opens a menu on a post, ensure the same actions exist behind the post's existing overflow/options button; if a post card has no such button, add one using the existing icon-button pattern and route both to the same handler.

## Steps

1. Add the two one-time hints with their preference keys.
2. Audit the three long-press sites above for an overflow-button equivalent; add buttons only where missing.
3. Remove the hint widgets once seen; never show them again.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "hint_longpress" lib/features/bookings/trip_album_screen.dart` → at least 1.
- Manual: fresh install state (clear prefs): open a trip album — the hint is there; long-press a photo — hint never returns. Open a chat with messages — the react hint shows once.

## Don't touch

- The long-press handlers themselves, haptics, or any delete confirmation.
- No `flutter_slidable` dependency, no new swipe actions.

## STOP if

- A long-press site has no safe equivalent action to expose (report).
- The hint would cover the primary action on a small screen.
- A check fails twice.

## When you're done

Divers learn the two hidden gestures the first time they matter, and every long-press action also exists as a visible button. Open a trip album fresh to see the hint.
