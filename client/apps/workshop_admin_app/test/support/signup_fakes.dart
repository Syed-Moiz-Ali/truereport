import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';

import 'overrides.dart';

/// Records every signup call the wizard makes and can fail any step.
class FakeSignupAuthController extends AuthController {
  final List<Map<String, Object?>> requests = <Map<String, Object?>>[];

  Object? requestError;
  Object? verifyError;
  Object? completeError;
  SignupVerification verification = const SignupVerification(
    completionToken: 'completion-1',
    expiresInSeconds: 900,
  );

  @override
  Future<Session?> build() async => null;

  @override
  Future<void> requestSignupVerification(
    String email, {
    String? captchaToken,
  }) async {
    requests.add(<String, Object?>{
      'step': 'request',
      'email': email,
      'captchaToken': captchaToken,
    });
    final error = requestError;
    if (error != null) throw error;
  }

  @override
  Future<SignupVerification> verifySignup(String token) async {
    requests.add(<String, Object?>{'step': 'verify', 'token': token});
    final error = verifyError;
    if (error != null) throw error;
    return verification;
  }

  @override
  Future<AuthResult> completeSignup({
    required String completionToken,
    required String orgName,
    required String branchName,
    required String ownerName,
    required String password,
  }) async {
    requests.add(<String, Object?>{
      'step': 'complete',
      'completionToken': completionToken,
      'orgName': orgName,
      'branchName': branchName,
      'ownerName': ownerName,
      'password': password,
    });
    final error = completeError;
    if (error != null) throw error;
    return const AuthSuccess(fixtureSession);
  }
}

/// The wizard's provider overrides: the recording fake and the bundled
/// locale (real ARB strings, no hand-written message map).
List<Override> signupOverrides(
  FakeSignupAuthController fake, {
  String lang = 'en',
}) {
  return <Override>[
    authControllerProvider.overrideWith(() => fake),
    bundledLocaleProvider(adminUiMessageClient).overrideWith(
      () => BundledLocaleController(adminUiMessageClient, initialCode: lang),
    ),
  ];
}
