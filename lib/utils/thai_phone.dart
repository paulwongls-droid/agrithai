/// Formats a Thai mobile number for Firebase Phone Auth (E.164).
///
/// Accepts local input such as `0812345678`, `812345678`, or `66812345678`.
/// Returns `null` if the digits cannot be interpreted as a valid Thai mobile.
String? formatThaiMobileToE164(String input) {
  final String digitsOnly = input.replaceAll(RegExp(r'\D'), '');
  if (digitsOnly.isEmpty) return null;

  if (digitsOnly.startsWith('66')) {
    if (digitsOnly.length < 11 || digitsOnly.length > 12) return null;
    return '+$digitsOnly';
  }

  String local = digitsOnly;
  if (local.startsWith('0')) {
    local = local.substring(1);
  }
  if (local.length != 9) return null;
  return '+66$local';
}

/// Formats a phone number as E.164 using selected [countryCode].
///
/// - For Thailand (`+66`), uses Thai mobile validation.
/// - For other countries, applies lenient normalization:
///   - strips non-digits
///   - strips one leading `0` in the national number
///   - accepts total national length 6..14 digits
String? formatPhoneToE164({
  required String input,
  required String countryCode,
}) {
  final String normalizedCode = countryCode.trim();
  if (!normalizedCode.startsWith('+')) return null;
  final String codeDigits = normalizedCode.substring(1);
  if (codeDigits.isEmpty) return null;

  if (normalizedCode == '+66') {
    return formatThaiMobileToE164(input);
  }

  String national = input.replaceAll(RegExp(r'\D'), '');
  if (national.isEmpty) return null;

  if (national.startsWith(codeDigits)) {
    national = national.substring(codeDigits.length);
  }
  if (national.startsWith('0')) {
    national = national.substring(1);
  }
  if (national.length < 6 || national.length > 14) return null;
  return '+$codeDigits$national';
}
