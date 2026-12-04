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