import 'package:design_system/design_system.dart';

/// Every string the shared forgot-password dialog renders (M0-08).
/// Pages resolve these from their own UiStrings (common keys for the
/// shared copy, app keys for email label and validation messages).
class ForgotPasswordCopy {
  const ForgotPasswordCopy({
    required this.title,
    required this.body,
    required this.emailLabel,
    required this.requiredError,
    required this.invalidEmailError,
    required this.sendLabel,
    required this.cancelLabel,
    required this.sentMessage,
    required this.tooManyMessage,
    required this.genericError,
    required this.closeLabel,
  });

  final String title;
  final String body;
  final String emailLabel;
  final String requiredError;
  final String invalidEmailError;
  final String sendLabel;
  final String cancelLabel;
  final String sentMessage;
  final String tooManyMessage;
  final String genericError;
  final String closeLabel;
}

/// Every string the shared sign-in bay renders.
///
/// The workshop page resolves these from the app bundle; the technician
/// page does the same with its own keys; the platform page passes its backend
/// UI strings. The bay itself never hardcodes product copy.
class SignInBayCopy {
  const SignInBayCopy({
    required this.portalLabel,
    required this.title,
    required this.subtitle,
    required this.help,
    required this.emailLabel,
    required this.passwordLabel,
    required this.codeLabel,
    required this.signInLabel,
    required this.verifyLabel,
    required this.loadingLabel,
    this.emailHint,
    this.passwordHint,
    this.appName = platformBrandName,
  });

  final String portalLabel;
  final String title;
  final String subtitle;
  final String help;
  final String emailLabel;
  final String passwordLabel;
  final String codeLabel;
  final String signInLabel;
  final String verifyLabel;
  final String loadingLabel;
  final String? emailHint;
  final String? passwordHint;
  final String appName;
}
