import 'package:flutter/material.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'signature_footer.dart';

/// Presentational Torque signature screen (T5): header, the signing
/// card (signer name + pad surface), or the signed confirmation card
/// once a signature exists (submitted or read-only — re-signing is
/// never offered). The pinned confirm footer mounts only while
/// signing.
class SignaturePage extends StatelessWidget {
  const SignaturePage({
    required this.title,
    required this.backTooltip,
    required this.onBack,
    required this.vehicle,
    required this.plate,
    required this.signingTitle,
    required this.signingHint,
    required this.nameController,
    required this.nameFocus,
    required this.nameLabel,
    required this.nameHint,
    required this.nameHelper,
    required this.nameError,
    required this.onNameChanged,
    required this.onNameSubmitted,
    required this.pad,
    required this.ready,
    required this.submitting,
    required this.requiredHelper,
    required this.primaryLabel,
    required this.onPrimary,
    required this.error,
    required this.showSignedCard,
    required this.submittedCard,
    required this.signedTitle,
    required this.signedName,
    required this.signedBody,
    required this.backToSummaryLabel,
    this.signedAtLabel,
    super.key,
  });

  static const double maxWidth = signatureContentMaxWidth;

  final String title;
  final String backTooltip;
  final VoidCallback onBack;
  final String vehicle;
  final String plate;

  final String signingTitle;
  final String signingHint;
  final TextEditingController nameController;
  final FocusNode nameFocus;
  final String nameLabel;
  final String nameHint;
  final String nameHelper;
  final String? nameError;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onNameSubmitted;
  final Widget pad;

  final bool ready;
  final bool submitting;
  final String requiredHelper;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? error;

  final bool showSignedCard;

  /// True only for a signature captured in this visit (drives the
  /// card key); false for the read-only already-signed state.
  final bool submittedCard;
  final String signedTitle;
  final String? signedName;
  final String? signedAtLabel;
  final String signedBody;
  final String backToSummaryLabel;

  Widget _header(BuildContext context) {
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final hasMeta = vehicle.trim().isNotEmpty || plate.trim().isNotEmpty;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                TorqueTokens.s16,
                TorqueTokens.s12,
                TorqueTokens.s16,
                TorqueTokens.s12,
              ),
              child: Row(
                children: [
                  TorqueIconButton(
                    key: const Key('signature-back'),
                    icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
                    tooltip: backTooltip,
                    onPressed: onBack,
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: highScale
                              ? type.meta.copyWith(
                                  fontSize: 13,
                                  height: 18 / 13,
                                  fontWeight: FontWeight.w600,
                                  color: TorquePalette.ink,
                                )
                              : type.section.copyWith(
                                  fontSize: 17,
                                  height: 22 / 17,
                                ),
                          maxLines: 2,
                        ),
                        if (hasMeta) ...[
                          const SizedBox(height: TorqueTokens.s4),
                          // At >130% scale the pill + vehicle stack so
                          // the vehicle identity is never clipped.
                          if (highScale)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (plate.trim().isNotEmpty)
                                  BayPlatePill(text: plate.trim()),
                                if (plate.trim().isNotEmpty &&
                                    vehicle.trim().isNotEmpty)
                                  const SizedBox(height: TorqueTokens.s4),
                                if (vehicle.trim().isNotEmpty)
                                  Text(
                                    vehicle.trim(),
                                    style: type.meta.copyWith(
                                      color: TorquePalette.muted,
                                    ),
                                    maxLines: 2,
                                  ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                if (plate.trim().isNotEmpty) ...[
                                  BayPlatePill(text: plate.trim()),
                                  const SizedBox(width: TorqueTokens.s8),
                                ],
                                if (vehicle.trim().isNotEmpty)
                                  Flexible(
                                    child: Text(
                                      vehicle.trim(),
                                      style: type.meta.copyWith(
                                        color: TorquePalette.muted,
                                      ),
                                      maxLines: 2,
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _signingCard(BuildContext context) {
    final type = context.torque.type;
    return TorqueSurface(
      key: const Key('signature-card'),
      padding: const EdgeInsets.all(TorqueTokens.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(signingTitle, style: type.section),
          if (signingHint.trim().isNotEmpty) ...[
            const SizedBox(height: TorqueTokens.s4),
            Text(
              signingHint,
              style: type.body.copyWith(color: TorquePalette.muted),
            ),
          ],
          const SizedBox(height: TorqueTokens.s16),
          TorqueField(
            key: const Key('signature-name'),
            label: nameLabel,
            controller: nameController,
            focusNode: nameFocus,
            hint: nameHint,
            helperText: nameHelper,
            errorText: nameError,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.done,
            enabled: !submitting,
            onChanged: onNameChanged,
            onSubmitted: onNameSubmitted,
          ),
          const SizedBox(height: TorqueTokens.s16),
          pad,
        ],
      ),
    );
  }

  Widget _signedCard(BuildContext context) {
    final type = context.torque.type;
    final signer = (signedName ?? '').trim();
    return TorqueSurface(
      key: Key(
        submittedCard ? 'signature-signed-card' : 'signature-readonly-card',
      ),
      padding: const EdgeInsets.all(TorqueTokens.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: TorquePalette.successSoft,
                  borderRadius: BorderRadius.circular(
                    TorqueTokens.radiusControl,
                  ),
                ),
                child: const Icon(
                  Icons.check_circle_outline,
                  size: 24,
                  color: TorquePalette.success,
                ),
              ),
              const SizedBox(width: TorqueTokens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(signedTitle, style: type.section),
                    if (signer.isNotEmpty) ...[
                      const SizedBox(height: TorqueTokens.s4),
                      Text(
                        signer,
                        style: type.body.copyWith(color: TorquePalette.muted),
                      ),
                    ],
                    if ((signedAtLabel ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: TorqueTokens.s4),
                      Text(
                        signedAtLabel!.trim(),
                        style: type.meta
                            .copyWith(color: TorquePalette.muted)
                            .tabular(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: TorqueTokens.s12),
          Text(
            signedBody,
            style: type.body.copyWith(color: TorquePalette.muted),
          ),
          const SizedBox(height: TorqueTokens.s20),
          TorqueButton(
            key: const Key('signature-back-summary'),
            label: backToSummaryLabel,
            expand: true,
            onPressed: onBack,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: Column(
        children: [
          _header(context),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(
                TorqueTokens.s16,
                TorqueTokens.s20,
                TorqueTokens.s16,
                TorqueTokens.s24,
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxWidth),
                  child: showSignedCard
                      ? _signedCard(context)
                      : _signingCard(context),
                ),
              ),
            ),
          ),
          if (!showSignedCard)
            SignatureFooter(
              ready: ready,
              submitting: submitting,
              requiredHelper: requiredHelper,
              primaryLabel: primaryLabel,
              onPrimary: onPrimary,
              error: error,
            ),
        ],
      ),
    );
  }
}
