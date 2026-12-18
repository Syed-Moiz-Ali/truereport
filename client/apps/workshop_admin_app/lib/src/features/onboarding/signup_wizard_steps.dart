import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/onboarding/signup_password_policy.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Builds the captcha widget for the signup email step (M7-02 seam).
typedef SignupCaptchaBuilder = Widget Function(ValueChanged<String> onToken);

/// Step 1: the email that receives the verification link.
///
/// The captcha slot renders only when [captchaBuilder] is non-null (M7-02
/// keeps captcha off by default; no client captcha widget exists yet).
class SignupEmailStep extends StatelessWidget {
  const SignupEmailStep({
    required this.formKey,
    required this.email,
    required this.captchaBuilder,
    required this.onCaptchaToken,
    required this.busy,
    required this.onSubmit,
    required this.validateEmail,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController email;
  final SignupCaptchaBuilder? captchaBuilder;
  final ValueChanged<String> onCaptchaToken;
  final bool busy;
  final VoidCallback onSubmit;
  final FormFieldValidator<String> validateEmail;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final builder = captchaBuilder;
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WorkshopTextField(
            key: const Key('signup-email'),
            controller: email,
            label: t(WorkshopAdminKeys.emailLabel),
            hint: t(WorkshopAdminKeys.signinEmailHint),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofocus: true,
            autofillHints: const [AutofillHints.email],
            validator: validateEmail,
          ),
          if (builder != null) ...[
            const SizedBox(height: 16),
            KeyedSubtree(
              key: const Key('signup-captcha'),
              child: builder(onCaptchaToken),
            ),
          ],
          const SizedBox(height: 20),
          WsButton(
            key: const Key('signup-submit'),
            label: t(WorkshopAdminKeys.next),
            loading: busy,
            expand: true,
            onPressed: busy ? null : onSubmit,
          ),
        ],
      ),
    );
  }
}

/// Step 2: the token from the email (pasted, or pre-filled from the link).
class SignupVerifyStep extends StatelessWidget {
  const SignupVerifyStep({
    required this.formKey,
    required this.token,
    required this.provenEmail,
    required this.busy,
    required this.onSubmit,
    required this.validateRequired,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController token;
  final String provenEmail;
  final bool busy;
  final VoidCallback onSubmit;
  final FormFieldValidator<String> validateRequired;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (provenEmail.isNotEmpty) ...[
            WsBanner(message: t(WorkshopAdminKeys.deliverySent)),
            const SizedBox(height: 12),
            WsLtrText(
              provenEmail,
              style: context.wsType.bodyStrong.copyWith(color: WsPalette.ink),
            ),
            const SizedBox(height: 16),
          ],
          WorkshopTextField(
            key: const Key('signup-token'),
            controller: token,
            label: t(WorkshopAdminKeys.jobsPublicToken),
            textInputAction: TextInputAction.done,
            validator: validateRequired,
            onFieldSubmitted: (_) {
              if (!busy) onSubmit();
            },
          ),
          const SizedBox(height: 20),
          WsButton(
            key: const Key('signup-submit'),
            label: t(WorkshopAdminKeys.verifyButton),
            loading: busy,
            expand: true,
            onPressed: busy ? null : onSubmit,
          ),
        ],
      ),
    );
  }
}

/// Step 3: organisation, first branch, owner and password.
class SignupCompleteStep extends StatelessWidget {
  const SignupCompleteStep({
    required this.formKey,
    required this.orgName,
    required this.branchName,
    required this.ownerName,
    required this.password,
    required this.confirmPassword,
    required this.obscurePassword,
    required this.obscureConfirm,
    required this.onTogglePassword,
    required this.onToggleConfirm,
    required this.terms,
    required this.onTermsChanged,
    required this.busy,
    required this.onSubmit,
    required this.validateRequired,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController orgName;
  final TextEditingController branchName;
  final TextEditingController ownerName;
  final TextEditingController password;
  final TextEditingController confirmPassword;
  final bool obscurePassword;
  final bool obscureConfirm;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirm;
  final bool terms;
  final ValueChanged<bool> onTermsChanged;
  final bool busy;
  final VoidCallback onSubmit;
  final FormFieldValidator<String> validateRequired;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WorkshopTextField(
            key: const Key('signup-org'),
            controller: orgName,
            label: t(WorkshopAdminKeys.wsName),
            textInputAction: TextInputAction.next,
            validator: validateRequired,
          ),
          const SizedBox(height: 12),
          WorkshopTextField(
            key: const Key('signup-branch'),
            controller: branchName,
            label: t(WorkshopAdminKeys.wsBranch),
            textInputAction: TextInputAction.next,
            validator: validateRequired,
          ),
          const SizedBox(height: 12),
          WorkshopTextField(
            key: const Key('signup-owner'),
            controller: ownerName,
            label: t(WorkshopAdminKeys.fullNameLabel),
            hint: t(WorkshopAdminKeys.fullNameHint),
            textInputAction: TextInputAction.next,
            validator: validateRequired,
          ),
          const SizedBox(height: 12),
          WorkshopTextField(
            key: const Key('signup-password'),
            controller: password,
            label: t(WorkshopAdminKeys.passwordLabel),
            obscureText: obscurePassword,
            textInputAction: TextInputAction.next,
            validator: (value) => SignupPasswordPolicy.validate(
              value,
              required: t(WorkshopAdminKeys.requiredField),
              policy: t(WorkshopAdminKeys.passwordPolicy),
            ),
            suffixIcon: _EyeButton(
              obscure: obscurePassword,
              onPressed: onTogglePassword,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t(WorkshopAdminKeys.passwordPolicy),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 12),
          WorkshopTextField(
            key: const Key('signup-confirm'),
            controller: confirmPassword,
            label: t(WorkshopAdminKeys.confirmPasswordLabel),
            hint: t(WorkshopAdminKeys.confirmPasswordHint),
            obscureText: obscureConfirm,
            textInputAction: TextInputAction.done,
            validator: (value) => value == password.text
                ? null
                : t(WorkshopAdminKeys.passwordMismatch),
            suffixIcon: _EyeButton(
              obscure: obscureConfirm,
              onPressed: onToggleConfirm,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            key: const Key('signup-terms'),
            onTap: () => onTermsChanged(!terms),
            borderRadius: BorderRadius.circular(WsShape.control),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: terms,
                      onChanged: (value) => onTermsChanged(value ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t(WorkshopAdminKeys.termsAgreement),
                      style: type.meta.copyWith(color: WsPalette.ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          WsButton(
            key: const Key('signup-submit'),
            label: t(WorkshopAdminKeys.signUpButton),
            loading: busy,
            expand: true,
            onPressed: busy ? null : onSubmit,
          ),
        ],
      ),
    );
  }
}

class _EyeButton extends StatelessWidget {
  const _EyeButton({required this.obscure, required this.onPressed});

  final bool obscure;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(
        obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 18,
        color: WsPalette.muted,
      ),
    );
  }
}
