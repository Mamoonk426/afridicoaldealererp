/// Offline structural and MOD-97 validation for Pakistani IBANs.
///
/// SWIFT's ISO 13616 registry defines Pakistan as PK2!n4!a16!c:
/// PK + 2 check digits + 4 alphabetic bank code + 16 alphanumeric characters.
/// This checks the format and checksum only, not whether the bank/account exists.
abstract final class PakistanIbanValidator {
  static final RegExp _format = RegExp(r'^PK[0-9]{2}[A-Z]{4}[A-Z0-9]{16}$');
  static final RegExp _whitespace = RegExp(r'\s');

  /// Accept the electronic and space-grouped paper forms of an IBAN.
  static String normalize(String value) =>
      value.replaceAll(_whitespace, '').toUpperCase();

  static bool isValid(String value) => validate(value) == null;

  /// Null means the IBAN has a valid Pakistani format and check digits.
  static String? validate(String? value) {
    final iban = normalize(value ?? '');
    if (iban.isEmpty) return 'IBAN is required.';
    if (iban.length != 24) {
      return 'A Pakistani IBAN must contain exactly 24 characters.';
    }
    if (!_format.hasMatch(iban)) {
      return 'Use PK, 2 check digits, 4 bank-code letters and 16 letters/digits.';
    }

    // ISO 13616: move the first four characters to the end, convert letters
    // A-Z into 10-35, then verify the resulting number is 1 modulo 97.
    // Calculate incrementally to avoid parsing a potentially huge integer.
    final reordered = '${iban.substring(4)}${iban.substring(0, 4)}';
    var remainder = 0;
    for (final unit in reordered.codeUnits) {
      if (unit >= 48 && unit <= 57) {
        remainder = (remainder * 10 + unit - 48) % 97;
      } else {
        remainder = (remainder * 100 + unit - 55) % 97;
      }
    }
    if (remainder != 1) {
      return 'Invalid IBAN check digits. Copy your IBAN from your bank.';
    }
    return null;
  }
}
