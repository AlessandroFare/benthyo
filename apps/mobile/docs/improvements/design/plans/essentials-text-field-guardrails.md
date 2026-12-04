# Fix: The keyboard corrects names, emails and usernames

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "Turn autocorrect off" / "Set up a name field"
- **Needs new dependency**: none

## Why

There is not a single `autocorrect: false` in the app, and no name field limits what can be typed. The keyboard turns an unusual surname into a dictionary word, and a name field accepts digits, a leading space, double spaces and unlimited length, so the saved value is wrong or ugly.

## Where

- `lib/features/operators/operator_claim_screen.dart:116-120` — full name: words capitalisation only
- `lib/features/operators/operator_claim_screen.dart:122-126` — email
- `lib/features/auth/login_screen.dart:197-207` — email
- `lib/features/auth/register_screen.dart:204-210` — email; `:218-224` — confirm password
- `lib/features/auth/profile_setup_screen.dart:97-105` — username
- `lib/features/operators/operator_claim_screen.dart:105-110` — role (job title, free text: keep autocorrect)

`grep -r "autocorrect: false" lib` → 0; `grep -r "inputFormatters" lib` → 0.

## The fix

`autocorrect: false` on names, emails and usernames:

```dart
TextFormField(
  controller: _email,
  keyboardType: TextInputType.emailAddress,
  autocorrect: false,
  ...
```

Name fields get the skill's guardrails (no digits, no leading space, collapse double spaces, 50 chars), with the counter hidden:

```dart
TextFormField(
  controller: _name,
  maxLength: 50,
  inputFormatters: [
    FilteringTextInputFormatter.deny(RegExp('[0-9]')),
    FilteringTextInputFormatter.deny(RegExp(r'^\s')),
    FilteringTextInputFormatter.deny(RegExp(r'\s\s'), replacementString: ' '),
  ],
  textCapitalization: TextCapitalization.words,
  keyboardType: TextInputType.name,
  autofillHints: const [AutofillHints.name],
  autocorrect: false,
  decoration: const InputDecoration(
    labelText: 'Your full name',
    counterText: '',
  ),
),
```

Import `package:flutter/services.dart` where the formatters are used. The claim submit already trims (`_name.text.trim()`); keep that.

## Steps

1. Add `autocorrect: false` to the name, email and username fields listed.
2. Add the three formatters, `maxLength: 50`, `keyboardType.name` and `counterText: ''` to the claim full name.
3. Leave the role, evidence, bio and comment fields alone.

## Check it

- `dart analyze` exits clean.
- `grep -c "autocorrect: false" lib/features/operators/operator_claim_screen.dart` → 2 (name and email).
- `grep -c "FilteringTextInputFormatter" lib/features/operators/operator_claim_screen.dart` → 3.
- Manual: type `12345` in the claim name; nothing appears. Type `  Anna  Maria`; it becomes `Anna Maria` and stops at 50. Type `o'brien` in the email; it stays lowercase and is not corrected.

## Don't touch

- `TextCapitalization.words` on real names: never replace it with a formatter.
- Multiline fields (bio, evidence, notes): autocorrect stays on there.
- No new dependency.

## STOP if

- A field already has an `inputFormatters` list (append, do not replace).
- The name field is used for something other than a person's name.
- A check fails twice.

## When you're done

Names keep the letters the diver typed, emails and usernames stop being auto-corrected, and a name can no longer contain digits or double spaces. Type in the claim form to see it.