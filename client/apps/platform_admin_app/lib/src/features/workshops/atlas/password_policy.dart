import 'package:l10n/l10n.dart';

/// The server's password policy, mirrored for the platform admin forms.
///
/// Server rule (`PasswordPolicy`): 12â€“128 characters with at least one
/// uppercase letter, one lowercase letter, one digit and one symbol.
String? accountPasswordError(UiStrings strings, String value) {
  if (value.isEmpty) {
    return strings(CommonKeys.validationRequiredField);
  }
  if (value.length < 12) {
    return strings(PlatformAdminKeys.validationPasswordMinLength);
  }
  final hasUpper = RegExp('[A-Z]').hasMatch(value);
  final hasLower = RegExp('[a-z]').hasMatch(value);
  final hasDigit = RegExp('[0-9]').hasMatch(value);
  final hasSymbol = RegExp('[^A-Za-z0-9]').hasMatch(value);
  if (!hasUpper || !hasLower || !hasDigit || !hasSymbol) {
    return strings(PlatformAdminKeys.validationPasswordPolicy);
  }
  return null;
}

String? accountPasswordConfirmError(
  UiStrings strings,
  String password,
  String value,
) {
  if (value.isEmpty) {
    return strings(CommonKeys.validationRequiredField);
  }
  if (value != password) {
    return strings(PlatformAdminKeys.validationPasswordMismatch);
  }
  return null;
}
