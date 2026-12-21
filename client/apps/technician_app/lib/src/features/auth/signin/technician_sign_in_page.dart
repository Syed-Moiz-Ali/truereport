import 'dart:async';

import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/technician_providers.dart';

import 'technician_sign_in_layout.dart';

/// Technician sign-in — email + password only (Torque, T1).
///
/// Preserves AuthController.signIn, AppFailure code mapping,
/// TextInput.finishAutofillContext, focus-first-invalid, _submitting guard,
/// and no PII logging. 2FA is removed; an unexpected AuthChallenge sets a
/// defensive error and stops. The primary action is pinned in the thumb
/// zone; there is no dock on this screen.
class TechnicianSignInPage extends ConsumerStatefulWidget {
  const TechnicianSignInPage({super.key});

  @override
  ConsumerState<TechnicianSignInPage> createState() =>
      _TechnicianSignInPageState();
}

class _TechnicianSignInPageState extends ConsumerState<TechnicianSignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  String? _errorKey;
  bool _submitting = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      _focusFirstInvalid();
      return;
    }

    setState(() {
      _submitting = true;
      _errorKey = null;
    });
    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .signIn(_email.text, _password.text);
      if (!mounted) return;
      if (result is AuthChallenge) {
        setState(() => _errorKey = 'unsupportedStep');
        return;
      }
      TextInput.finishAutofillContext();
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() => _errorKey = _messageFor(failure.code));
      _passwordFocus.requestFocus();
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorKey = 'genericError');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _focusFirstInvalid() {
    if (_validateEmail(_email.text) != null) {
      _emailFocus.requestFocus();
      return;
    }
    if (_validateRequired(_password.text) != null) {
      _passwordFocus.requestFocus();
    }
  }

  String _messageFor(String code) {
    return switch (code) {
      'AUTH_INVALID_CREDENTIALS' => 'invalidCredentials',
      'RATE_LIMITED' => 'tooManyAttempts',
      // DEC-02: management controls the technician's workshop assignment.
      'TECHNICIAN_MANAGED_ASSIGNMENT' => 'assignmentManaged',
      'TECHNICIAN_ASSIGNMENT_MISSING' => 'assignmentMissing',
      'TECHNICIAN_ASSIGNMENT_CONFLICT' => 'assignmentConflict',
      'NETWORK' ||
      'CONNECTIONERROR' ||
      'CONNECTIONTIMEOUT' ||
      'RECEIVETIMEOUT' ||
      'SENDTIMEOUT' => 'networkError',
      _ => 'genericError',
    };
  }

  String? _validateRequired(String? value) {
    if (value == null || value.trim().isEmpty) {
      return UiStrings.of(context)(TechnicianKeys.requiredField);
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final required = _validateRequired(value);
    if (required != null) return required;
    return Validators.email(value) == null
        ? null
        : UiStrings.of(context)(TechnicianKeys.invalidEmail);
  }

  Future<void> _showForgotPassword() async {
    final t = UiStrings.of(context);
    await showForgotPasswordDialog(
      context,
      ref,
      copy: ForgotPasswordCopy(
        title: t(CommonKeys.authForgotPasswordTitle),
        body: t(CommonKeys.authForgotPasswordBody),
        emailLabel: t(TechnicianKeys.emailLabel),
        requiredError: t(TechnicianKeys.requiredField),
        invalidEmailError: t(TechnicianKeys.invalidEmail),
        sendLabel: t(CommonKeys.authForgotPasswordSend),
        cancelLabel: t(CommonKeys.buttonCancel),
        sentMessage: t(CommonKeys.authForgotPasswordSent),
        tooManyMessage: t(CommonKeys.authTooManyAttempts),
        genericError: t(TechnicianKeys.genericError),
        closeLabel: t(CommonKeys.buttonClose),
      ),
      initialEmail: _email.text,
    );
  }

  // Quick en/ar swap on the bundled selection (L2-03); the full bundled
  // list (en/ar/es/fr) lives in the profile language sheet, and a persisted
  // es/fr choice still applies here on restart.
  void _toggleLanguage(String currentCode) {
    final next = currentCode == 'ar' ? 'en' : 'ar';
    unawaited(
      ref.read(technicianBundledLocaleProvider.notifier).setLanguage(next),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final localeCode = ref.watch(technicianBundledLocaleProvider);
    final online = ref.watch(connectivityProvider).value ?? true;
    final nextCode = localeCode == 'ar' ? 'en' : 'ar';
    final languageLabel = bundledLanguages
        .where((language) => language.code == nextCode)
        .first
        .nativeName;

    final errorText = switch (_errorKey) {
      'invalidCredentials' => t(TechnicianKeys.invalidCredentials),
      'networkError' => t(TechnicianKeys.networkError),
      'genericError' => t(TechnicianKeys.genericError),
      'tooManyAttempts' => t(CommonKeys.authTooManyAttempts),
      'unsupportedStep' => t(TechnicianKeys.technicianSignInUnsupportedStep),
      'assignmentManaged' => t(TechnicianKeys.technicianContactAdmin),
      'assignmentMissing' ||
      'assignmentConflict' => t(TechnicianKeys.technicianSignInAccessLine),
      _ => null,
    };

    return TorqueSignInLayout(
      brandName: ref.watch(surfaceBrandProvider)?.brandName,
      formKey: _formKey,
      emailController: _email,
      passwordController: _password,
      emailFocus: _emailFocus,
      passwordFocus: _passwordFocus,
      onValidateEmail: _validateEmail,
      onValidateRequired: _validateRequired,
      obscurePassword: _obscurePassword,
      onToggleObscure: () =>
          setState(() => _obscurePassword = !_obscurePassword),
      submitting: _submitting,
      onSubmit: _submit,
      errorText: errorText,
      offline: !online,
      languageLabel: languageLabel,
      onToggleLanguage: () => _toggleLanguage(localeCode),
      forgotLabel: t(TechnicianKeys.forgotPassword),
      onForgot: _showForgotPassword,
    );
  }
}
