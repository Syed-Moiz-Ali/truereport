import 'dart:async';

import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Test harness for the real [TechnicianSignInPage] (T1): a fake
/// [AuthController] plus the sample string bundles the sign-in tests and
/// shots pump against. The old AuthPreviewScreen (which rendered the
/// deleted TechnicianSignInView directly) is gone — tests now exercise
/// the production page and its real vendored auth path.
enum PreviewAuthState { normal, error, submitting, offline }

class PreviewAuthData {
  const PreviewAuthData({required this.arabic});

  final bool arabic;

  Map<String, String> get messages => arabic ? _ar : _en;

  String get languageLabel => arabic ? 'English' : 'العربية';

  String get errorText => arabic
      ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
      : 'Email or password is incorrect.';
}

/// Controllable [AuthController] fake for sign-in tests.
class FakeSignInController extends AuthController {
  FakeSignInController({
    this.failureCode,
    this.gate,
    this.challenge = false,
    this.role = Role.technician,
    this.forgotFailureCode,
  });

  /// M0-08: when set, forgotPassword throws AppFailure with this code.
  final String? forgotFailureCode;
  final List<String> forgotCalls = <String>[];

  @override
  Future<void> forgotPassword(String email) async {
    forgotCalls.add(email);
    if (forgotFailureCode != null) {
      throw AppFailure(code: forgotFailureCode!, messageKey: 'genericError');
    }
  }

  /// When set, signIn throws `AppFailure(code: failureCode)`.
  final String? failureCode;

  /// When set, signIn suspends until the gate completes.
  final Completer<AuthResult>? gate;

  /// When true, signIn returns an unexpected [AuthChallenge].
  final bool challenge;

  final Role role;

  int signInCalls = 0;
  String? lastEmail;
  String? lastPassword;

  Session get session => Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: const User(
      id: 'tech-17',
      email: 'ahmed@workshop.ae',
      displayName: 'Ahmed Al Mansoori',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'Al Quoz Auto Care',
        role: role,
      ),
    ],
  );

  @override
  Future<Session?> build() async => null;

  @override
  Future<AuthResult> signIn(String email, String password) async {
    signInCalls++;
    lastEmail = email;
    lastPassword = password;
    state = const AsyncLoading();
    if (gate != null) {
      final result = await gate!.future;
      if (result is AuthSuccess) state = AsyncData(result.session);
      return result;
    }
    if (failureCode != null) {
      final failure = AppFailure(
        code: failureCode!,
        messageKey: 'genericError',
      );
      state = AsyncError(failure, StackTrace.current);
      throw failure;
    }
    if (challenge) {
      state = const AsyncData(null);
      return const AuthChallenge('challenge-token');
    }
    state = AsyncData(session);
    return AuthSuccess(session);
  }
}

/// Builds the fake controller matching a [PreviewAuthState]. The returned
/// controller is also the observation point (call counts, last credentials).
FakeSignInController previewAuthController(PreviewAuthState state) {
  return switch (state) {
    PreviewAuthState.normal => FakeSignInController(),
    PreviewAuthState.error => FakeSignInController(
      failureCode: 'AUTH_INVALID_CREDENTIALS',
    ),
    PreviewAuthState.submitting => FakeSignInController(
      gate: Completer<AuthResult>(),
    ),
    PreviewAuthState.offline => FakeSignInController(),
  };
}

const _en = <String, String>{
  'appTitle': 'TrueReport',
  'roleTechnician': 'Technician',
  'technicianSignInHeadline': 'Every inspection starts right.',
  'technicianSignInTagline':
      'Sign in with the workshop account your admin created.',
  'technicianSignInSheetTitle': 'Technician sign in',
  'technicianSignInSheetBody': 'Use the account your workshop admin created.',
  'emailLabel': 'Email',
  'passwordLabel': 'Password',
  'technicianEmailHint': 'name@workshop.com',
  'technicianPasswordHint': 'Enter your password',
  'showPassword': 'Show password',
  'hidePassword': 'Hide password',
  'signInButton': 'Sign in',
  'signingIn': 'Signing in…',
  'invalidCredentials': 'Email or password is incorrect.',
  'networkError': 'Cannot reach the server. Check your connection.',
  'genericError': 'Something went wrong. Try again.',
  'requiredField': 'This field is required.',
  'invalidEmail': 'Enter a valid email address.',
  'forgotPassword': 'Forgot password?',
  'auth.forgotPasswordTitle': 'Reset your password',
  'auth.forgotPasswordBody':
      "Enter your sign-in email and we'll send you a reset link.",
  'auth.forgotPasswordSend': 'Send reset link',
  'auth.forgotPasswordSent':
      "If an account exists for that email, we've sent a reset link.",
  'auth.tooManyAttempts': 'Too many attempts. Try again shortly.',
  'button.cancel': 'Cancel',
  'button.close': 'Close',
  'technicianSignInOffline': "You're offline. Connect to sign in.",
  'technicianSignInAccessLine':
      'Workshop access only. Contact your admin for access.',
  'technicianContactAdmin': 'Contact your workshop admin.',
  'technicianSignInProofInspections': '30-point inspections',
  'technicianSignInProofOffline': 'Works offline',
  'technicianSignInProofVerified': 'Workshop-verified',
};

const _ar = <String, String>{
  'appTitle': 'TrueReport',
  'roleTechnician': 'فني',
  'technicianSignInHeadline': 'كل فحص يبدأ بالشكل الصحيح.',
  'technicianSignInTagline': 'سجّل الدخول بحساب الورشة الذي أنشأه المسؤول.',
  'technicianSignInSheetTitle': 'تسجيل دخول الفني',
  'technicianSignInSheetBody': 'استخدم الحساب الذي أنشأه مسؤول الورشة.',
  'emailLabel': 'البريد الإلكتروني',
  'passwordLabel': 'كلمة المرور',
  'technicianEmailHint': 'tech@workshop.ae',
  'technicianPasswordHint': 'أدخل كلمة المرور',
  'showPassword': 'إظهار كلمة المرور',
  'hidePassword': 'إخفاء كلمة المرور',
  'signInButton': 'تسجيل الدخول',
  'signingIn': 'جارٍ تسجيل الدخول…',
  'invalidCredentials': 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
  'networkError': 'تعذر الاتصال بالخادم. تحقق من الشبكة.',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'requiredField': 'هذا الحقل مطلوب.',
  'invalidEmail': 'أدخل بريدًا إلكترونيًا صحيحًا.',
  'forgotPassword': 'هل نسيت كلمة المرور؟',
  'auth.forgotPasswordTitle': 'إعادة تعيين كلمة المرور',
  'auth.forgotPasswordBody':
      'أدخل بريدك الإلكتروني لتسجيل الدخول وسنرسل لك رابط إعادة تعيين.',
  'auth.forgotPasswordSend': 'إرسال رابط إعادة التعيين',
  'auth.forgotPasswordSent': 'إذا كان هناك حساب مرتبط بهذا البريد الإلكتروني، فقد أرسلنا رابط إعادة تعيين.',
  'auth.tooManyAttempts': 'محاولات كثيرة جدًا. حاول مرة أخرى قريبًا.',
  'button.cancel': 'إلغاء',
  'button.close': 'إغلاق',
  'technicianSignInOffline': 'أنت غير متصل. اتصل بالإنترنت لتسجيل الدخول.',
  'technicianSignInAccessLine':
      'للوصول من الورشة فقط. تواصل مع المسؤول للمساعدة.',
  'technicianSignInProofInspections': 'فحص من 30 نقطة',
  'technicianSignInProofOffline': 'يعمل دون اتصال',
  'technicianSignInProofVerified': 'معتمد من الورشة',
};
