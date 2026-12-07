import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/auth/signin/widgets/pit_signin_backdrop.dart';
import 'package:technician_app/src/features/auth/signin/widgets/pit_signin_form.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Pit Lane technician sign-in view: light warm canvas, generated bay-door
/// slat motif, email + password form, language switcher, and offline notice.
class TechnicianSignInView extends StatefulWidget {
  const TechnicianSignInView({
    required this.emailController,
    required this.passwordController,
    required this.formKey,
    required this.onSubmit,
    required this.onValidateEmail,
    required this.onValidateRequired,
    required this.emailFocus,
    required this.passwordFocus,
    required this.languageLabel,
    required this.onToggleLanguage,
    this.submitting = false,
    this.offline = false,
    this.errorText,
    super.key,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final GlobalKey<FormState> formKey;
  final VoidCallback onSubmit;
  final FormFieldValidator<String> onValidateEmail;
  final FormFieldValidator<String> onValidateRequired;
  final FocusNode emailFocus;
  final FocusNode passwordFocus;
  final String languageLabel;
  final VoidCallback onToggleLanguage;
  final bool submitting;
  final bool offline;
  final String? errorText;

  @override
  State<TechnicianSignInView> createState() => _TechnicianSignInViewState();
}

class _TechnicianSignInViewState extends State<TechnicianSignInView> {
  bool _obscurePassword = true;

  static const double _headlineMobileSize = 30;
  static const double _headlineMobileHeight = 36;
  static const double _headlineDesktopSize = 44;
  static const double _headlineDesktopHeight = 52;
  static const double _footerFontSize = 11.5;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final width = MediaQuery.sizeOf(context).width;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final isSplit = width >= PitTokens.bpExpanded && !highScale;

    final languageButton = PitButton(
      key: const Key('signin_language_button'),
      label: widget.languageLabel,
      variant: PitButtonVariant.text,
      onPressed: widget.onToggleLanguage,
    );

    final formCard = PitSignInForm(
      formKey: widget.formKey,
      emailController: widget.emailController,
      passwordController: widget.passwordController,
      emailFocus: widget.emailFocus,
      passwordFocus: widget.passwordFocus,
      onValidateEmail: widget.onValidateEmail,
      onValidateRequired: widget.onValidateRequired,
      onSubmit: widget.onSubmit,
      obscurePassword: _obscurePassword,
      onToggleObscure: () =>
          setState(() => _obscurePassword = !_obscurePassword),
      submitting: widget.submitting,
      errorText: widget.errorText,
    );

    final offlineBanner = widget.offline
        ? Padding(
            padding: EdgeInsetsDirectional.only(bottom: pit.space.s16),
            child: PitNote(
              key: const Key('signin_offline_note'),
              message: t(TechnicianKeys.technicianSignInOffline),
              tone: PitTone.warning,
            ),
          )
        : const SizedBox.shrink();

    final footer = Text(
      '${t(TechnicianKeys.appTitle)} · ${t(TechnicianKeys.roleTechnician)}',
      style: pit.type.meta.copyWith(fontSize: _footerFontSize),
      textAlign: TextAlign.center,
    );

    if (isSplit) {
      final cardWidth = width >= PitTokens.bpLarge ? 420.0 : 400.0;
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Row(
            children: [
              Expanded(
                flex: 52,
                child: Container(
                  color: pit.colors.surfaceMuted,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const PitSignInBackdrop(),
                      Padding(
                        padding: EdgeInsetsDirectional.all(pit.space.s40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PitWordmark(
                              brand: t(TechnicianKeys.appTitle),
                              role: t(TechnicianKeys.roleTechnician),
                            ),
                            const Spacer(),
                            Text(
                              t(TechnicianKeys.technicianSignInHeadline),
                              maxLines: 3,
                              textScaler: MediaQuery.textScalerOf(context)
                                  .clamp(maxScaleFactor: 1.2),
                              style: pit.type.heroNumeral.copyWith(
                                fontSize: _headlineDesktopSize,
                                height: _headlineDesktopHeight /
                                    _headlineDesktopSize,
                              ),
                            ),
                            SizedBox(height: pit.space.s12),
                            Text(
                              t(TechnicianKeys.technicianSignInTagline),
                              style: pit.type.title.copyWith(
                                fontWeight: FontWeight.w500,
                                color: pit.colors.ink2,
                              ),
                            ),
                            SizedBox(height: pit.space.s24),
                            Wrap(
                              spacing: pit.space.s20,
                              runSpacing: pit.space.s8,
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
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 48,
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsetsDirectional.all(pit.space.s32),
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
                          SizedBox(height: pit.space.s12),
                          offlineBanner,
                          formCard,
                          SizedBox(height: pit.space.s20),
                          footer,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isTablet = width >= PitTokens.bpMedium;
    final headlineScaler =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.only(bottom: pit.space.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  pit.space.s20,
                  pit.space.s12,
                  pit.space.s20,
                  pit.space.s12,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: pit.sizes.topBar),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: pit.space.s8,
                    runSpacing: pit.space.s8,
                    children: [
                      PitWordmark(
                        brand: t(TechnicianKeys.appTitle),
                        role: t(TechnicianKeys.roleTechnician),
                      ),
                      languageButton,
                    ],
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                color: pit.colors.surfaceMuted,
                child: Stack(
                  children: [
                    const Positioned.fill(child: PitSignInBackdrop()),
                    Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        pit.space.s20,
                        pit.space.s20,
                        pit.space.s20,
                        pit.space.s24 + pit.space.s4,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isTablet ? 480.0 : PitTokens.widthForm,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                t(TechnicianKeys.technicianSignInHeadline),
                                maxLines: 3,
                                textScaler: headlineScaler,
                                style: pit.type.display.copyWith(
                                  fontSize: _headlineMobileSize,
                                  height: _headlineMobileHeight /
                                      _headlineMobileSize,
                                ),
                              ),
                              SizedBox(height: pit.space.s8),
                              Text(
                                t(TechnicianKeys.technicianSignInTagline),
                                style: pit.type.body.copyWith(
                                  color: pit.colors.ink2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: pit.space.s20),
              Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: pit.space.s20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isTablet ? 480.0 : PitTokens.widthForm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        offlineBanner,
                        formCard,
                        SizedBox(height: pit.space.s20),
                        footer,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProofPoint extends StatelessWidget {
  const _ProofPoint({required this.label});

  final String label;

  static const double _dotSize = 6;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: _dotSize,
          height: _dotSize,
          decoration: BoxDecoration(
            color: pit.colors.accent,
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: pit.space.s8),
        Text(
          label,
          style: pit.type.bodySm.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
