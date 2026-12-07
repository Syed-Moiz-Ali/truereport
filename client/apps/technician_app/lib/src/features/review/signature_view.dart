import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Presentational Pit Lane signature screen.
class SignatureView extends StatelessWidget {
  const SignatureView({
    required this.topBarTitle,
    required this.backTooltip,
    required this.onBack,
    required this.vehicle,
    required this.plate,
    required this.readOnly,
    required this.cardTitle,
    required this.cardHint,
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
    required this.requiredHelper,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.signedTitle,
    required this.readOnlyBody,
    this.existingSignerName,
    this.submitting = false,
    this.error,
    super.key,
  });

  static const double maxWidth = 620;

  final String topBarTitle;
  final String backTooltip;
  final VoidCallback onBack;
  final String vehicle;
  final String plate;
  final bool readOnly;

  final String cardTitle;
  final String cardHint;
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
  final String requiredHelper;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String secondaryLabel;
  final VoidCallback? onSecondary;

  final String signedTitle;
  final String readOnlyBody;
  final String? existingSignerName;

  final bool submitting;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final subtitleParts = <String>[
      if (vehicle.trim().isNotEmpty) vehicle.trim(),
      if (plate.trim().isNotEmpty) plate.trim(),
    ];

    final topBar = PitTopBar(
      title: topBarTitle,
      subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' · '),
      leading: PitIconButton(
        key: const Key('signature-back'),
        icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
        tooltip: backTooltip,
        onPressed: onBack,
      ),
    );

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            topBar,
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  pit.space.s16,
                  pit.space.s20,
                  pit.space.s16,
                  pit.space.s24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxWidth),
                    child: readOnly
                        ? _ReadOnlyCard(
                            signedTitle: signedTitle,
                            existingSignerName: existingSignerName,
                            body: readOnlyBody,
                            primaryLabel: secondaryLabel,
                            onPrimary: onBack,
                          )
                        : _SigningCard(
                            cardTitle: cardTitle,
                            cardHint: cardHint,
                            nameController: nameController,
                            nameFocus: nameFocus,
                            nameLabel: nameLabel,
                            nameHint: nameHint,
                            nameHelper: nameHelper,
                            nameError: nameError,
                            onNameChanged: onNameChanged,
                            onNameSubmitted: onNameSubmitted,
                            pad: pad,
                            ready: ready,
                            requiredHelper: requiredHelper,
                            primaryLabel: primaryLabel,
                            onPrimary: onPrimary,
                            secondaryLabel: secondaryLabel,
                            onSecondary: onSecondary,
                            submitting: submitting,
                            error: error,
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
}

class _SigningCard extends StatelessWidget {
  const _SigningCard({
    required this.cardTitle,
    required this.cardHint,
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
    required this.requiredHelper,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.submitting,
    required this.error,
  });

  final String cardTitle;
  final String cardHint;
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
  final String requiredHelper;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final bool submitting;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitCard(
      key: const Key('signature-card'),
      padding: EdgeInsetsDirectional.all(pit.space.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            cardTitle,
            style: const TextStyle(
              fontSize: 22,
              height: 28 / 22,
              fontWeight: FontWeight.w800,
            ).copyWith(color: pit.colors.ink),
          ),
          if (cardHint.trim().isNotEmpty) ...[
            SizedBox(height: pit.space.s4),
            Text(
              cardHint,
              style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
            ),
          ],
          SizedBox(height: pit.space.s16),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: nameController,
            builder: (context, value, _) {
              return PitField(
                key: const Key('signature-name'),
                label: nameLabel,
                controller: nameController,
                focusNode: nameFocus,
                hint: nameHint,
                helper: nameHelper,
                error: nameError,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.done,
                maxLength: 80,
                enabled: !submitting,
                onSubmitted: onNameSubmitted,
              );
            },
          ),
          SizedBox(height: pit.space.s16),
          pad,
          if (!ready && !submitting) ...[
            SizedBox(height: pit.space.s8),
            Text(
              requiredHelper,
              key: const Key('signature-required-helper'),
              style: pit.type.meta.copyWith(color: pit.colors.ink2),
            ),
          ],
          if (error != null) ...[
            SizedBox(height: pit.space.s16),
            PitNote(
              key: const Key('signature-error-note'),
              tone: PitTone.danger,
              icon: Icons.error_outline,
              message: error!,
            ),
          ],
          SizedBox(height: pit.space.s20),
          PitButton(
            key: const Key('signature-save'),
            label: primaryLabel,
            expand: true,
            loading: submitting,
            onPressed: submitting ? null : onPrimary,
          ),
          SizedBox(height: pit.space.s8),
          PitButton(
            key: const Key('signature-back-summary'),
            label: secondaryLabel,
            variant: PitButtonVariant.text,
            expand: true,
            onPressed: submitting ? null : onSecondary,
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyCard extends StatelessWidget {
  const _ReadOnlyCard({
    required this.signedTitle,
    required this.existingSignerName,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
  });

  final String signedTitle;
  final String? existingSignerName;
  final String body;
  final String primaryLabel;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (successFg, successBg) = pit.tones.pair(PitTone.success);
    final signer = existingSignerName?.trim() ?? '';

    return PitCard(
      key: const Key('signature-readonly-card'),
      padding: EdgeInsetsDirectional.all(pit.space.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: successBg,
                  borderRadius: BorderRadius.circular(pit.radius.control),
                ),
                child: Icon(
                  Icons.check_circle_outline,
                  size: 24,
                  color: successFg,
                ),
              ),
              SizedBox(width: pit.space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      signedTitle,
                      style: pit.type.section.copyWith(color: pit.colors.ink),
                    ),
                    if (signer.isNotEmpty) ...[
                      SizedBox(height: pit.space.s4),
                      Text(
                        signer,
                        style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: pit.space.s12),
          Text(
            body,
            style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
          ),
          SizedBox(height: pit.space.s20),
          PitButton(
            key: const Key('signature-back-summary'),
            label: primaryLabel,
            expand: true,
            onPressed: onPrimary,
          ),
        ],
      ),
    );
  }
}
