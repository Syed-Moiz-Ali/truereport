import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/pit.dart';

class PitSignInForm extends StatelessWidget {
  const PitSignInForm({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.emailFocus,
    required this.passwordFocus,
    required this.onValidateEmail,
    required this.onValidateRequired,
    required this.onSubmit,
    required this.obscurePassword,
    required this.onToggleObscure,
    required this.submitting,
    this.errorText,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final FocusNode emailFocus;
  final FocusNode passwordFocus;
  final FormFieldValidator<String> onValidateEmail;
  final FormFieldValidator<String> onValidateRequired;
  final VoidCallback onSubmit;
  final bool obscurePassword;
  final VoidCallback onToggleObscure;
  final bool submitting;
  final String? errorText;

  static const double _headingSize = 22;
  static const double _headingHeight = 28;
  static const double _lockSize = 14;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return PitCard(
      padding: EdgeInsetsDirectional.all(pit.space.s20),
      child: AutofillGroup(
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(TechnicianKeys.technicianSignInSheetTitle),
                style: pit.type.section.copyWith(
                  fontSize: _headingSize,
                  height: _headingHeight / _headingSize,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: pit.space.s20),
              PitField(
                key: const Key('signin_email_field'),
                label: t(TechnicianKeys.emailLabel),
                controller: emailController,
                focusNode: emailFocus,
                hint: highScale ? null : t(TechnicianKeys.technicianEmailHint),
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.username, AutofillHints.email],
                textInputAction: TextInputAction.next,
                enabled: !submitting,
                validator: onValidateEmail,
                onSubmitted: (_) => passwordFocus.requestFocus(),
              ),
              SizedBox(height: pit.space.s16),
              PitField(
                key: const Key('signin_password_field'),
                label: t(TechnicianKeys.passwordLabel),
                controller: passwordController,
                focusNode: passwordFocus,
                hint: highScale ? null : t(TechnicianKeys.technicianPasswordHint),
                obscure: obscurePassword,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                enabled: !submitting,
                validator: onValidateRequired,
                onSubmitted: (_) => onSubmit(),
                trailing: PitIconButton(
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
              if (errorText != null && errorText!.isNotEmpty) ...[
                SizedBox(height: pit.space.s16),
                PitNote(
                  key: const Key('signin_error_note'),
                  message: errorText!,
                  tone: PitTone.danger,
                ),
              ],
              SizedBox(height: pit.space.s20),
              PitButton(
                key: const Key('signin_primary_button'),
                label: submitting
                    ? t(TechnicianKeys.signingIn)
                    : t(TechnicianKeys.signInButton),
                loading: submitting,
                expand: true,
                onPressed: submitting ? null : onSubmit,
              ),
              SizedBox(height: pit.space.s16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.lock_outline,
                      size: _lockSize,
                      color: pit.colors.ink2,
                    ),
                  ),
                  SizedBox(width: pit.space.s8),
                  Expanded(
                    child: Text(
                      t(TechnicianKeys.technicianSignInAccessLine),
                      style: pit.type.meta.copyWith(color: pit.colors.ink2),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
