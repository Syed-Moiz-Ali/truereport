import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/onboarding/signup_wizard_frame.dart';
import 'package:workshop_admin_app/src/features/onboarding/signup_wizard_steps.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Builds the captcha widget for the signup email step (M7-02 seam).
///
/// No captcha widget exists in the client repo yet, and M7-02 keeps captcha
/// off by default (Q95), so this resolves to null and the wizard renders no
/// slot. When a Turnstile/hCaptcha widget lands, override this provider with
/// a builder; the wizard renders it in step 1 and sends the token with the
/// request. TODO(M7-03): wire the real widget when one is added.
final signupCaptchaBuilderProvider = Provider<SignupCaptchaBuilder?>(
  (ref) => null,
);

/// The failure buckets the wizard renders. Server codes are mapped once in
/// [_mapFailure] so the copy stays a closed set.
enum SignupErrorKind {
  captcha,
  tooManyAttempts,
  network,
  tokenInvalid,
  tokenUsed,
  emailExists,
  passwordPolicy,
  unavailable,
  generic,
}

/// Self-signup onboarding wizard (M7-03, M7-go-to-market Â§C/Â§F/Â§I).
///
/// Three steps on one route: email -> verification token -> account details.
/// The emailed link `{PUBLIC_BASE_URL}/signup/verify?token=...` lands on
/// [initialToken]; mobile clients have no deep-link handler (F-41), so pasting
/// the token is the supported path there.
///
/// Signup requires the network: nothing is queued offline, a transport failure
/// shows the network error and the entered data stays on screen.
class SignupWizardPage extends ConsumerStatefulWidget {
  const SignupWizardPage({this.initialToken, super.key});

  final String? initialToken;

  @override
  ConsumerState<SignupWizardPage> createState() => _SignupWizardPageState();
}

class _SignupWizardPageState extends ConsumerState<SignupWizardPage> {
  final _emailFormKey = GlobalKey<FormState>();
  final _verifyFormKey = GlobalKey<FormState>();
  final _completeFormKey = GlobalKey<FormState>();

  final _email = TextEditingController();
  final _token = TextEditingController();
  final _orgName = TextEditingController();
  final _branchName = TextEditingController();
  final _ownerName = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  int _step = 0;
  bool _busy = false;
  bool _terms = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String _captchaToken = '';
  String _completionToken = '';
  String _provenEmail = '';
  SignupErrorKind? _error;
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    final token = widget.initialToken?.trim() ?? '';
    if (token.isNotEmpty) {
      _token.text = token;
      _step = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _verify();
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _orgName.dispose();
    _branchName.dispose();
    _ownerName.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  AuthController get _auth => ref.read(authControllerProvider.notifier);

  SignupErrorKind _mapFailure(AppFailure failure) {
    final code = failure.code;
    if (code == 'SIGNUP_TOKEN_INVALID') return SignupErrorKind.tokenInvalid;
    if (code == 'SIGNUP_TOKEN_USED') return SignupErrorKind.tokenUsed;
    if (code == 'USER_EMAIL_EXISTS') return SignupErrorKind.emailExists;
    if (code == 'PASSWORD_POLICY_VIOLATION') {
      return SignupErrorKind.passwordPolicy;
    }
    if (code == 'SIGNUP_CAPTCHA_INVALID') return SignupErrorKind.captcha;
    if (code == 'SIGNUP_CAPTCHA_UNAVAILABLE') {
      return SignupErrorKind.unavailable;
    }
    if (code == 'RATE_LIMITED' || failure.statusCode == 429) {
      return SignupErrorKind.tooManyAttempts;
    }
    if (failure.statusCode == 404) return SignupErrorKind.unavailable;
    if (code == 'NETWORK' ||
        code.contains('CONNECTION') ||
        code.contains('TIMEOUT')) {
      return SignupErrorKind.network;
    }
    return SignupErrorKind.generic;
  }

  void _applyFailure(AppFailure failure, {bool resendable = false}) {
    if (!mounted) return;
    setState(() {
      _error = _mapFailure(failure);
      _canResend = resendable;
    });
  }

  Future<void> _requestEmail() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
      _canResend = false;
    });
    try {
      await _auth.requestSignupVerification(
        _email.text.trim(),
        captchaToken: _captchaToken.isEmpty ? null : _captchaToken,
      );
      if (!mounted) return;
      // Neutral 202: the same next step whether the mail was sent, the account
      // already exists or the address is blocked (Â§G.2 - never enumerate).
      setState(() {
        _provenEmail = _email.text.trim();
        _step = 1;
        _error = null;
      });
    } on AppFailure catch (failure) {
      _applyFailure(failure);
    } catch (_) {
      if (mounted) setState(() => _error = SignupErrorKind.generic);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (!(_verifyFormKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _canResend = false;
    });
    try {
      final result = await _auth.verifySignup(_token.text.trim());
      if (!mounted) return;
      setState(() {
        _completionToken = result.completionToken;
        _step = 2;
      });
    } on AppFailure catch (failure) {
      _applyFailure(failure, resendable: true);
    } catch (_) {
      if (mounted) setState(() => _error = SignupErrorKind.generic);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete() async {
    final valid = _completeFormKey.currentState?.validate() ?? false;
    if (!_terms) {
      setState(() => _error = null);
      final t = UiStrings.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.termsRequired))),
      );
    }
    if (!valid || !_terms) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.completeSignup(
        completionToken: _completionToken,
        orgName: _orgName.text,
        branchName: _branchName.text,
        ownerName: _ownerName.text,
        password: _password.text,
      );
      if (!mounted) return;
      // The auth state now carries the session; the guard resolves the rest
      // (branch selection for ORG scope, overview for a bound workshop).
      context.go('/workshop');
    } on AppFailure catch (failure) {
      _applyFailure(failure);
    } catch (_) {
      if (mounted) setState(() => _error = SignupErrorKind.generic);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _restart() {
    setState(() {
      _step = 0;
      _error = null;
      _canResend = false;
      _completionToken = '';
      _token.clear();
    });
  }

  String? _errorText(UiStrings t) {
    return switch (_error) {
      null => null,
      SignupErrorKind.captcha => t(WorkshopAdminKeys.genericError),
      SignupErrorKind.tooManyAttempts => t(CommonKeys.authTooManyAttempts),
      SignupErrorKind.network => t(WorkshopAdminKeys.networkError),
      SignupErrorKind.tokenInvalid ||
      SignupErrorKind.tokenUsed => t(WorkshopAdminKeys.couldNotVerify),
      SignupErrorKind.emailExists => t(WorkshopAdminKeys.emailAlreadyInUse),
      SignupErrorKind.passwordPolicy => t(WorkshopAdminKeys.passwordPolicy),
      SignupErrorKind.unavailable => t(WorkshopAdminKeys.notAvailable),
      SignupErrorKind.generic => t(WorkshopAdminKeys.genericError),
    };
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) {
      return UiStrings.of(context)(WorkshopAdminKeys.requiredField);
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final required = _required(value);
    if (required != null) return required;
    return Validators.email(value) == null
        ? null
        : UiStrings.of(context)(WorkshopAdminKeys.invalidEmail);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final steps = <SignupStep>[
      SignupStep(
        label: t(WorkshopAdminKeys.emailLabel),
        icon: Icons.mail_outline,
      ),
      SignupStep(
        label: t(WorkshopAdminKeys.verifyButton),
        icon: Icons.task_alt,
      ),
      SignupStep(
        label: t(WorkshopAdminKeys.createAccount),
        icon: Icons.storefront_outlined,
      ),
    ];
    final (title, subtitle) = switch (_step) {
      0 => (t(WorkshopAdminKeys.signUp), t(WorkshopAdminKeys.signUpSubtitle)),
      1 => (
        t(WorkshopAdminKeys.verifyButton),
        t(WorkshopAdminKeys.deliverySent),
      ),
      _ => (t(WorkshopAdminKeys.createAccount), null),
    };

    return SignupWizardFrame(
      step: _step,
      steps: steps,
      title: title,
      subtitle: subtitle,
      onBack: _step == 0 || _busy
          ? null
          : () => setState(() {
              _step -= 1;
              _error = null;
              _canResend = false;
            }),
      backLabel: t(CommonKeys.buttonBack),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            Semantics(
              liveRegion: true,
              child: WsBanner(
                message: _errorText(t) ?? '',
                tone: WsTone.danger,
                actionLabel: _canResend ? t(WorkshopAdminKeys.retry) : null,
                onAction: _canResend ? _restart : null,
              ),
            ),
            const SizedBox(height: 16),
          ],
          switch (_step) {
            0 => SignupEmailStep(
              formKey: _emailFormKey,
              email: _email,
              captchaBuilder: ref.watch(signupCaptchaBuilderProvider),
              onCaptchaToken: (token) => setState(() => _captchaToken = token),
              busy: _busy,
              onSubmit: _requestEmail,
              validateEmail: _validateEmail,
            ),
            1 => SignupVerifyStep(
              formKey: _verifyFormKey,
              token: _token,
              provenEmail: _provenEmail,
              busy: _busy,
              onSubmit: _verify,
              validateRequired: _required,
            ),
            _ => SignupCompleteStep(
              formKey: _completeFormKey,
              orgName: _orgName,
              branchName: _branchName,
              ownerName: _ownerName,
              password: _password,
              confirmPassword: _confirmPassword,
              obscurePassword: _obscurePassword,
              obscureConfirm: _obscureConfirm,
              onTogglePassword: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              onToggleConfirm: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
              terms: _terms,
              onTermsChanged: (value) => setState(() => _terms = value),
              busy: _busy,
              onSubmit: _complete,
              validateRequired: _required,
            ),
          },
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  t(WorkshopAdminKeys.alreadyHaveAccount),
                  style: context.wsType.meta.copyWith(color: WsPalette.muted),
                ),
              ),
              TextButton(
                key: const Key('signup-switch-mode'),
                onPressed: _busy ? null : () => context.go('/signin'),
                child: Text(t(WorkshopAdminKeys.signInButton)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
