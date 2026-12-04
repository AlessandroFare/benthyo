# Fix: Tapping the iOS status bar does not scroll chat to the top

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/statusbar-tap-scroll
- **Needs new dependency**: none

## Why

On iOS, tapping the status bar scrolls the page to the top; `Scaffold` does it for free until a list brings its own `ScrollController`, which chat does for auto-scroll. The gesture silently stops working exactly where a long thread needs it.

## Where

```dart
// lib/features/social/chat_screen.dart:47 — current
  final _scrollController = ScrollController();
```

```dart
// lib/features/social/chat_screen.dart:449-450 — current
                        : ListView.builder(
                        controller: _scrollController,
```

The `Scaffold` that owns this list is not wrapped in a `PrimaryScrollController` (`grep -c "PrimaryScrollController" lib/features/social/chat_screen.dart` → 0).

Other custom controllers: `wheel_picker_sheet.dart:97` lives in a bottom sheet (no status bar gesture there), so it is out of scope.

## The fix

Wrap the chat `Scaffold` with a `PrimaryScrollController` that carries the same controller:

```dart
// lib/features/social/chat_screen.dart — target
    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
        appBar: ...,
        body: Column(
          // ...unchanged, including ListView.builder(controller: _scrollController)
        ),
      ),
    );
```

Only the wrapper is added; the `Scaffold` and everything inside stay identical.

## Steps

1. In `chat_screen.dart`, find the `return Scaffold(` of the chat build method.
2. Wrap it: `return PrimaryScrollController(controller: _scrollController, child: Scaffold(...));` and close the extra parenthesis after the Scaffold.
3. Run `dart format` on nothing: fix indentation by hand to the file's 2-space style.

## Check it

- `dart analyze` exits clean.
- `grep -c "PrimaryScrollController" lib/features/social/chat_screen.dart` → 1.
- `grep -c "controller: _scrollController" lib/features/social/chat_screen.dart` → 2 (one on the wrapper, one on the list).
- Manual on iOS: open a conversation with more than a screen of messages, scroll down, tap the status bar; the thread returns to the top.

## Don't touch

- `_scrollController`'s auto-scroll on new messages and the `dispose`.
- The composer, reactions and bubbles.
- Any page without a custom controller: `Scaffold` already handles the gesture.
- No new dependency.

## STOP if

- The chat `Scaffold` already sits under a `PrimaryScrollController`.
- The list no longer uses `_scrollController` (report; the wrapper would be useless).
- A check fails twice.

## When you're done

Tapping the iOS status bar returns chat to the top.
