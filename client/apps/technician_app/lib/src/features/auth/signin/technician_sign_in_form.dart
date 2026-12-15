import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Torque sign-in form (T1): email + password fields, reveal toggle and
/// the lock/access line inside one card surface. The primary button lives
/// in the layout's thumb zone, not here.
class TorqueSignInForm extends StatelessWidget {
  const TorqueSignInForm({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.emailFocus,
    required this.passwordFocus,
    required this.onValidateEmail,
    required this.onValidateRequired,
    required this.obscurePassword,
    required this.onToggleObscure,
    required this.submitting,
    required this.onSubmit,
    this.forgotLabel,
    this.onForgot,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final FocusNode emailFocus;
  final FocusNode passwordFocus;
  final FormFieldValidator<String> onValidateEmail;
  final FormFieldValidator<String> onValidateRequired;
  final bool obscurePassword;
  final VoidCallback onToggleObscure;
  final bool submitting;
  final VoidCallback onSubmit;
  final String? forgotLabel;
  final VoidCallback? onForgot;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return TorqueSurface(
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s20),
      child: AutofillGroup(
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(TechnicianKeys.technicianSignInSheetTitle),
                style: context.torque.type.section.copyWith(
                  fontSize: 22,
                  height: 28 / 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: TorqueTokens.s20),
              TorqueField(
                key: const Key('signin_email_field'),
                label: t(TechnicianKeys.emailLabel),
                controller: emailController,
                focusNode: emailFocus,
                hint: highScale ? null : t(TechnicianKeys.technicianEmailHint),
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                autofillHints: const [
                  AutofillHints.username,
                  AutofillHints.email,
                ],
                textInputAction: TextInputAction.next,
                enabled: !submitting,
                validator: onValidateEmail,
                onSubmitted: (_) => passwordFocus.requestFocus(),
              ),
              const SizedBox(height: TorqueTokens.s16),
              TorqueField(
                key: const Key('signin_password_field'),
                label: t(TechnicianKeys.passwordLabel),
                controller: passwordController,
                focusNode: passwordFocus,
                hint: highScale
                    ? null
                    : t(TechnicianKeys.technicianPasswordHint),
                obscure: obscurePassword,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                enabled: !submitting,
                validator: onValidateRequired,
                onSubmitted: (_) => onSubmit(),
                trailing: TorqueIconButton(
                  key: const Key('signin_reveal_toggle'),
                  icon: obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  tooltip: obscurePassword
                      ? t(TechnicianKeys.showPassword)
                      : t(TechnicianKeys.hidePassword),
                  onPressed: submitting ? null : onToggleObscure,
                ),
              ),
              const SizedBox(height: TorqueTokens.s16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.lock_outline,
                      size: 14,
                      color: TorquePalette.ink2,
                    ),
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Expanded(
                    child: Text(
                      t(TechnicianKeys.technicianSignInAccessLine),
                      style: context.torque.type.meta.copyWith(
                        color: TorquePalette.ink2,
                      ),
                    ),
                  ),
                ],
              ),
              if (forgotLabel != null && onForgot != null) ...[
                const SizedBox(height: TorqueTokens.s8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TorqueButton(
                    key: const Key('sign-in-forgot-password'),
                    label: forgotLabel!,
                    variant: TorqueButtonVariant.text,
                    onPressed: submitting ? null : onForgot,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
