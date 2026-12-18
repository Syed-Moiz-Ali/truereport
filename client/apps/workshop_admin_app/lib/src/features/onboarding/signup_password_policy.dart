/// Client mirror of the server password policy (M7-03 / M7-01 §J).
///
/// The server stays authoritative (`PASSWORD_POLICY_VIOLATION`, 422); this
/// only gives inline feedback before the request: 12-128 characters with an
/// uppercase letter, a lowercase letter, a digit and a symbol.
abstract final class SignupPasswordPolicy {
  static const int minLength = 12;
  static const int maxLength = 128;

  static final RegExp _upper = RegExp(r'[A-Z]');
  static final RegExp _lower = RegExp(r'[a-z]');
  static final RegExp _digit = RegExp(r'[0-9]');
  static final RegExp _symbol = RegExp(r'[^A-Za-z0-9]');

  static bool hasMinLength(String value) => value.length >= minLength;

  static bool hasUpper(String value) => _upper.hasMatch(value);

  static bool hasLower(String value) => _lower.hasMatch(value);

  static bool hasDigit(String value) => _digit.hasMatch(value);

  static bool hasSymbol(String value) => _symbol.hasMatch(value);

  static bool isValid(String value) =>
      value.length >= minLength &&
      value.length <= maxLength &&
      hasUpper(value) &&
      hasLower(value) &&
      hasDigit(value) &&
      hasSymbol(value);

  /// Field validator: [required] when empty, [policy] when the rules fail.
  static String? validate(
    String? value, {
    required String required,
    required String policy,
  }) {
    final text = value ?? '';
    if (text.isEmpty) {
      return required;
    }
    return isValid(text) ? null : policy;
  }
}
