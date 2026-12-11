import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'technician_sign_in_form.dart';

/// Torque sign-in layout (T1): split hero at >=900, stacked form with the
/// primary pinned in the thumb zone below it. No dock on this screen.
class TorqueSignInLayout extends StatelessWidget {
  const TorqueSignInLayout({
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
    required this.errorText,
    required this.offline,
    required this.languageLabel,
    required this.onToggleLanguage,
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
  final String? errorText;
  final bool offline;
  final String languageLabel;
  final VoidCallback onToggleLanguage;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final errorText = this.errorText;

    final form = TorqueSignInForm(
      formKey: formKey,
      emailController: emailController,
      passwordController: passwordController,
      emailFocus: emailFocus,
      passwordFocus: passwordFocus,
      onValidateEmail: onValidateEmail,
      onValidateRequired: onValidateRequired,
      obscurePassword: obscurePassword,
      onToggleObscure: onToggleObscure,
      submitting: submitting,
      onSubmit: onSubmit,
    );

    final primary = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (errorText != null && errorText.isNotEmpty) ...[
          TorqueBanner(
            key: const Key('signin_error_note'),
            message: errorText,
            tone: TorqueBannerTone.danger,
          ),
          const SizedBox(height: TorqueTokens.s12),
        ],
        TorqueButton(
          key: const Key('signin_primary_button'),
          label: submitting
              ? t(TechnicianKeys.signingIn)
              : t(TechnicianKeys.signInButton),
          loading: submitting,
          expand: true,
          onPressed: submitting ? null : onSubmit,
        ),
      ],
    );

    final offlineBanner = offline
        ? Padding(
            padding: const EdgeInsets.only(bottom: TorqueTokens.s16),
            child: TorqueBanner(
              key: const Key('signin_offline_note'),
              message: t(TechnicianKeys.technicianSignInOffline),
              tone: TorqueBannerTone.signal,
            ),
          )
        : const SizedBox.shrink();

    final languageButton = TorqueButton(
      key: const Key('signin_language_button'),
      label: languageLabel,
      variant: TorqueButtonVariant.text,
      onPressed: () => onToggleLanguage,
    );

    final wordmark = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t(TechnicianKeys.appTitle), style: context.torque.type.section),
        Text(t(TechnicianKeys.roleTechnician), style: context.torque.type.meta),
      ],
    );

    final footer = Text(
      '${t(TechnicianKeys.appTitle)} · ${t(TechnicianKeys.roleTechnician)}',
      style: context.torque.type.meta,
      textAlign: TextAlign.center,
    );

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
            final split =
                constraints.maxWidth >= TorqueTokens.bpTablet && !highScale;
            if (split) {
              final cardWidth = constraints.maxWidth >= TorqueTokens.bpLarge
                  ? 420.0
                  : 400.0;
              return Row(
                children: [
                  Expanded(
                    flex: 52,
                    child: Container(
                      color: TorquePalette.surfaceMuted,
                      padding: const EdgeInsetsDirectional.all(
                        TorqueTokens.s40,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          wordmark,
                          const Spacer(),
                          Text(
                            t(TechnicianKeys.technicianSignInHeadline),
                            maxLines: 3,
                            textScaler: MediaQuery.textScalerOf(context)
                                .clamp(maxScaleFactor: 1.2),
                            style: context.torque.type.display.copyWith(
                              fontSize: 44,
                              height: 52 / 44,
                            ),
                          ),
                          const SizedBox(height: TorqueTokens.s12),
                          Text(
                            t(TechnicianKeys.technicianSignInTagline),
                            style: context.torque.type.title.copyWith(
                              fontWeight: FontWeight.w500,
                              color: TorquePalette.ink2,
                            ),
                          ),
                          const SizedBox(height: TorqueTokens.s24),
                          Wrap(
                            spacing: TorqueTokens.s20,
                            runSpacing: TorqueTokens.s8,
                            children: [
                              _ProofPoint(
                                label: t(
                                  TechnicianKeys
                                      .technicianSignInProofInspections,
                                ),
                              ),
                              _ProofPoint(
                                label: t(
                                  TechnicianKeys.technicianSignInProofOffline,
                                ),
                              ),
                              _ProofPoint(
                                label: t(
                                  TechnicianKeys.technicianSignInProofVerified,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 48,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsetsDirectional.all(
                          TorqueTokens.s32,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: cardWidth),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: languageButton,
                              ),
                              const SizedBox(height: TorqueTokens.s12),
                              offlineBanner,
                              form,
                              const SizedBox(height: TorqueTokens.s20),
                              primary,
                              const SizedBox(height: TorqueTokens.s20),
                              footer,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            final isTablet = constraints.maxWidth >= TorqueTokens.bpMedium;
            final contentWidth = isTablet ? 480.0 : 560.0;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    TorqueTokens.s20,
                    TorqueTokens.s12,
                    TorqueTokens.s20,
                    TorqueTokens.s12,
                  ),
                  child: Row(
                    children: [wordmark, const Spacer(), languageButton],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      TorqueTokens.s20,
                      TorqueTokens.s8,
                      TorqueTokens.s20,
                      TorqueTokens.s24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: contentWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              t(TechnicianKeys.technicianSignInHeadline),
                              maxLines: 3,
                              textScaler: MediaQuery.textScalerOf(context)
                                  .clamp(maxScaleFactor: 1.2),
                              style: context.torque.type.display.copyWith(
                                fontSize: 30,
                                height: 36 / 30,
                              ),
                            ),
                            const SizedBox(height: TorqueTokens.s8),
                            Text(
                              t(TechnicianKeys.technicianSignInTagline),
                              style: context.torque.type.body.copyWith(
                                color: TorquePalette.ink2,
                              ),
                            ),
                            const SizedBox(height: TorqueTokens.s20),
                            offlineBanner,
                            form,
                            const SizedBox(height: TorqueTokens.s20),
                            _ProofStrip(
                              labels: [
                                (
                                  Icons.fact_check_outlined,
                                  t(
                                    TechnicianKeys
                                        .technicianSignInProofInspections,
                                  ),
                                ),
                                (
                                  Icons.cloud_off_outlined,
                                  t(
                                    TechnicianKeys.technicianSignInProofOffline,
                                  ),
                                ),
                                (
                                  Icons.verified_outlined,
                                  t(
                                    TechnicianKeys
                                        .technicianSignInProofVerified,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: TorqueTokens.s20),
                            footer,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Pinned thumb-zone footer: hairline top border on canvas.
                Container(
                  decoration: const BoxDecoration(
                    color: TorquePalette.canvas,
                    border: Border(
                      top: BorderSide(color: TorquePalette.border),
                    ),
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    TorqueTokens.s20,
                    TorqueTokens.s12,
                    TorqueTokens.s20,
                    TorqueTokens.s16,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: contentWidth),
                      child: primary,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProofPoint extends StatelessWidget {
  const _ProofPoint({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: TorquePalette.signal,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: TorqueTokens.s8),
        Text(
          label,
          style: context.torque.type.bodySm.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Mobile proof strip under the form card (T2.5): three icon+label points
/// from the existing proof keys, occupying the dead middle gap.
class _ProofStrip extends StatelessWidget {
  const _ProofStrip({required this.labels});

  final List<(IconData, String)> labels;

  @override
  Widget build(BuildContext context) {
    final style = context.torque.type.meta.copyWith(
      color: TorquePalette.ink2,
      fontWeight: FontWeight.w600,
    );
    return Wrap(
      spacing: TorqueTokens.s20,
      runSpacing: TorqueTokens.s8,
      children: [
        for (final (icon, label) in labels)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: TorquePalette.done),
              const SizedBox(width: TorqueTokens.s4),
              Text(label, style: style),
            ],
          ),
      ],
    );
  }
}
