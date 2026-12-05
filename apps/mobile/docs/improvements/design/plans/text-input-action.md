# Fix: Sign-in cannot be finished from the keyboard

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/text-input-action
- **Needs new dependency**: none

## Why

users should be able to fill a form and submit it with the keyboard's action key alone: it moves them to the next field, and on the last one, submits. No tapping each field by hand. Every multi-field form does this now except sign-in.

## Where

```dart
// lib/features/auth/login_screen.dart:206-214 — current
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
```

```dart
// lib/features/auth/login_screen.dart:221-224 — current
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          autofillHints: const [AutofillHints.password],
```

The submit method is `_submit()` (same method the Sign in button calls).

## The fix

```dart
// email field — add
textInputAction: TextInputAction.next,

// password field — add
textInputAction: TextInputAction.done,
onFieldSubmitted: (_) => _submit(),
```

Note: this app's `material_ui` `TextField` spells the callback `onSubmitted`. `TextFormField` in this package accepts `onFieldSubmitted`; if the analyzer rejects it, use `onSubmitted` like `add_sighting_screen.dart` does. Do not add `onEditingComplete`.

## Steps

1. Add the two lines.
2. Change nothing else.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "textInputAction" lib/features/auth/login_screen.dart` → 2.
- Manual: focus Email, press next: focus moves to Password. Press the action key: sign-in submits without tapping the button.

## Don't touch

- Register (already correct), the social buttons, validators, the `AutofillGroup`.

## STOP if

- Either field no longer matches.
- `_submit` was renamed (use the button's method name).
- A check fails twice.

## When you're done

Sign-in can be completed from the keyboard alone. Try it once.
