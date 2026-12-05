# Fix: Phone numbers are one long run of digits

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/format-phone-numbers
- **Needs new dependency**: `phone_numbers_parser` (country-aware formatting for international numbers; the app has no country picker, so a fixed mask would be wrong)

## Why

A centre's number is shown as `+393456789012` and typed the same way, which is hard to check and easy to mistype. International numbers can be grouped by the library that knows each country's plan; local numbers stay exactly as typed because the app is global.

## Where

```dart
// lib/features/operators/operator_detail_screen.dart:106-110 — current
              if (op.phone.isUsable)
                _ContactRow(
                  icon: Icons.phone_outlined,
                  text: op.phone!,
                  path: op.phone!.replaceAll(RegExp(r'[^+0-9]'), ''),
```

```dart
// lib/features/operators/operator_claim_screen.dart:128-132 — current
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
```

```dart
// lib/features/bookings/booking_create_screen.dart:557-561 — current
                  keyboardType: TextInputType.phone,
                  controller: phoneController,
```

## The fix

New file `lib/core/utils/phone_x.dart`:

```dart
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Groups an international number the way its country writes it.
/// Anything the parser cannot read (a local number without a prefix, an
/// extension, a free-text note) comes back unchanged: the rule is to format
/// what we understand, never to damage what we do not.
String? formatPhoneForDisplay(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty || !value.startsWith('+')) return raw;
  try {
    return PhoneNumber.parse(value).international;
  } catch (_) {
    return raw;
  }
}
```

New file `lib/core/phones/phone_input_formatter.dart`:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Re-groups a fully-typed international number while the field is edited.
/// Only `+`-prefixed values are touched; local input and partial numbers
/// pass through untouched, so typing is never fought.
class PhoneInputFormatter extends TextInputFormatter {
  const PhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.trim();
    if (!text.startsWith('+')) return newValue;
    try {
      final parsed = PhoneNumber.parse(text);
      if (!parsed.isValid()) return newValue;
      final formatted = parsed.international;
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    } catch (_) {
      return newValue;
    }
  }
}
```

Wire it:

```dart
// operator_claim_screen.dart — target
TextFormField(
  controller: _phone,
  keyboardType: TextInputType.phone,
  inputFormatters: const [PhoneInputFormatter()],
  decoration: const InputDecoration(labelText: 'Phone'),
),
```

```dart
// booking_create_screen.dart — target
inputFormatters: const [PhoneInputFormatter()],
```

```dart
// operator_detail_screen.dart — target
                  text: formatPhoneForDisplay(op.phone!) ?? op.phone!,
```

Add the imports in each file (`../../core/utils/phone_x.dart`, `../../core/phones/phone_input_formatter.dart`).

## Steps

1. Add `phone_numbers_parser` to `pubspec.yaml` (`flutter pub add phone_numbers_parser`).
2. Create the two files exactly as above.
3. Add the formatter to both phone fields.
4. Format the centre's phone for display.
5. Keep the `tel:` path's digit cleanup (`replaceAll`) unchanged.

## Check it

- `dart analyze` exits clean.
- `grep -c "PhoneInputFormatter" lib/features/operators/operator_claim_screen.dart` → 1.
- `grep -c "PhoneInputFormatter" lib/features/bookings/booking_create_screen.dart` → 1.
- `grep -c "formatPhoneForDisplay" lib/features/operators/operator_detail_screen.dart` → 1.
- Manual: type `+393456789012` in the claim form; when it is valid it becomes `+39 345 678 9012`. Open a centre with that number; it is grouped the same way. Type `345 678 9012` (no prefix) and it stays as typed.

## Don't touch

- Numbers that come from OSM without a country code: they stay raw on purpose.
- The `tel:` URI construction.
- No new dependency beyond `phone_numbers_parser`.

## STOP if

- A field already has an `inputFormatters` list (append, do not replace).
- The parser rejects a number that is clearly valid (report the example instead of loosening the helper blindly).
- A check fails twice.

## When you're done

International numbers are grouped in forms and on centre pages; local ones stay as typed.
