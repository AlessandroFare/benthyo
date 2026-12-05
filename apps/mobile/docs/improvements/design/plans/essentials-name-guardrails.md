# Fix: Register accepts any full name

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "Turn autocorrect off" / "Set up a name field"
- **Needs new dependency**: none

## Why

The claim form already refuses digits, leading spaces and double spaces in a name and caps it at 50. Registration — the first impression of every diver — still accepts `"  John123  Smith "` and corrects unusual surnames while typing.

## Where

```dart
// lib/features/auth/register_screen.dart:206-212 — current
                          TextFormField(
                            controller: _nameController,
                            keyboardType: TextInputType.name,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(Icons.person_outline),
```

## The fix

Mirror the claim form exactly:

```dart
TextFormField(
  controller: _nameController,
  maxLength: 50,
  inputFormatters: [
    FilteringTextInputFormatter.deny(RegExp('[0-9]')),
    FilteringTextInputFormatter.deny(RegExp(r'^\s')),
    FilteringTextInputFormatter.deny(
      RegExp(r'\s\s'),
      replacementString: ' ',
    ),
  ],
  textCapitalization: TextCapitalization.words,
  keyboardType: TextInputType.name,
  autofillHints: const [AutofillHints.name],
  autocorrect: false,
  textInputAction: TextInputAction.next,
  decoration: const InputDecoration(
    labelText: 'Full name',
    prefixIcon: Icon(Icons.person_outline),
    counterText: '',
  ),
),
```

Add `import 'package:flutter/services.dart';` if the analyzer needs it for `FilteringTextInputFormatter` (this app's `material_ui` may already export it — check with analyze and keep only what compiles).

## Steps

1. Apply the field replacement.
2. Keep the submit trim behaviour as-is.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "FilteringTextInputFormatter" lib/features/auth/register_screen.dart` → 3.
- Manual: type digits and double spaces in Full name; they never land. `O'Brien` and `de Jong` type correctly.

## Don't touch

- The username field (its validator already restricts characters), email/password.
- Place names (suggest-a-site): they may legitimately contain digits.

## STOP if

- The field already has formatters (append, do not replace).
- A check fails twice.

## When you're done

Registration names are clean on entry, like claim names. Try typing digits in Full name.
