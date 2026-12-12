import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Signature content width (the form column never stretches wider).
const double signatureContentMaxWidth = 620;

/// Pinned signature footer (T5): the muted required line while the
/// name/signature pair is incomplete (the confirm button is disabled
/// in exactly that state), the danger error note, and the 56px
/// "Confirm signature" primary in the thumb zone.
class SignatureFooter extends StatelessWidget {
  const SignatureFooter({
    required this.ready,
    required this.submitting,
    required this.requiredHelper,
    required this.primaryLabel,
    required this.onPrimary,
    this.error,
    super.key,
  });

  final bool ready;
  final bool submitting;
  final String requiredHelper;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(top: BorderSide(color: TorquePalette.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s8,
        TorqueTokens.s16,
        TorqueTokens.s8,
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: signatureContentMaxWidth,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error != null) ...[
                  TorqueBanner(
                    key: const Key('signature-error-note'),
                    message: error!,
                    tone: TorqueBannerTone.danger,
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                ],
                if (!ready && !submitting) ...[
                  Text(
                    requiredHelper,
                    key: const Key('signature-required-helper'),
                    style: type.meta.copyWith(color: TorquePalette.muted),
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                ],
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: TorqueButton(
                      key: const Key('signature-save'),
                      label: primaryLabel,
                      expand: true,
                      loading: submitting,
                      onPressed: submitting ? null : onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
