# Fix: The password manager and autofill cannot fill the forms

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "Set keyboardType and autofillHints" / "AutofillGroup on login"
- **Needs new dependency**: none

## Why

Only login and register name their email/password hints, and none of them sit in an `AutofillGroup`. The phone and name fields in the claim and booking forms carry no hint at all, so the phone cannot offer the saved name, email or number with one tap.

## Where

- `lib/features/auth/login_screen.dart:192-235` — `Form` with email (hint at `:201`) and password (`:215`), no `AutofillGroup`; success path at `:89-94` never calls `TextInput.finishAutofillContext()`.
- `lib/features/auth/register_screen.dart:104-230` — same shape, hints at `:208`/`:221`, no group, no finish.
- `lib/features/operators/operator_claim_screen.dart:105-134` — role, name, email, phone, evidence; only email and phone set `keyboardType`, none set `autofillHints`.
- `lib/features/bookings/booking_create_screen.dart:557-562` — phone field with `keyboardType` but no hint.
- `lib/features/auth/profile_setup_screen.dart:97-102` — username field with no hint.

## The fix

Wrap the sign-in and sign-up form in a group, and finish the context only after a successful sign-in:

```dart
// login_screen.dart — target around the existing Form
AutofillGroup(
  onDisposeAction: AutofillContextAction.cancel,
  child: Form(
    key: _formKey,
    child: Column(...),
  ),
),
```

```dart
// login_screen.dart:89-94 — after the await returns
  await ref.read(authRepositoryProvider).signIn(
    email: _emailController.text.trim(),
    password: _passwordController.text,
  );
  TextInput.finishAutofillContext();
  if (!mounted) return;
  context.go(_target);
```

Do the same `AutofillGroup` wrap in `register_screen.dart`; no `finish` call there (the account is not signed in yet).

Hints on the remaining fields:

```dart
// operator_claim_screen.dart
TextFormField(controller: _name,
  keyboardType: TextInputType.name,
  autofillHints: const [AutofillHints.name], ...)
TextFormField(controller: _email,
  keyboardType: TextInputType.emailAddress,
  autofillHints: const [AutofillHints.email], ...)
TextFormField(controller: _phone,
  keyboardType: TextInputType.phone,
  autofillHints: const [AutofillHints.telephoneNumber], ...)

// booking_create_screen.dart
TextField(controller: _phoneController,
  keyboardType: TextInputType.phone,
  autofillHints: const [AutofillHints.telephoneNumber], ...)

// profile_setup_screen.dart
TextFormField(controller: _usernameController,
  autofillHints: const [AutofillHints.username], ...)
```

Also wrap the claim form's `Form` in the same `AutofillGroup`.

## Steps

1. Wrap the login and register forms and the claim form in `AutofillGroup(onDisposeAction: AutofillContextAction.cancel, child: ...)`.
2. Add `TextInput.finishAutofillContext();` after the successful sign-in and before navigation.
3. Add the hints and keyboard types above.
4. Keep every validator and layout untouched.

## Check it

- `dart analyze` exits clean.
- `grep -c "AutofillGroup" lib/features/auth/login_screen.dart` → 1.
- `grep -c "finishAutofillContext" lib/features/auth/login_screen.dart` → 1.
- `grep -c "autofillHints" lib/features/operators/operator_claim_screen.dart` → 3.
- Manual on a phone: open login, tap email, the keyboard offers the saved account; sign in, the system offers to save the password (it does not when the password is wrong, because `finish` runs only after success). In the claim form, tapping "Your full name" offers the profile name.

## Don't touch

- The auth logic, the error messages, the social sign-in buttons.
- Fields that collect site names, roles, descriptions: they are not personal autofill data.

## STOP if

- A form is not a `Form`/`Column` that can take the group wrapper.
- `TextInput` is not imported (`package:flutter/services.dart`).
- A check fails twice.

## When you're done

The phone's password manager can fill login and register in one tap, and the claim/booking forms offer the saved name, email and phone. Open login on a phone and tap the email field.