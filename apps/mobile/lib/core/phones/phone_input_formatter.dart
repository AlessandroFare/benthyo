import 'package:flutter/services.dart';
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