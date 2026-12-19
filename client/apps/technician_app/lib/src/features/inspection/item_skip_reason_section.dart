import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_skip_actions.dart';

/// T-01: reason capture for the NOT_APPLICABLE / UNABLE_TO_INSPECT
/// states. The reason is required for UNABLE_TO_INSPECT (the server
/// rejects a missing one) and optional for NOT_APPLICABLE. Only rendered
/// while one of those states is selected.
class ItemSkipReasonSection extends StatefulWidget {
  const ItemSkipReasonSection({
    required this.controller,
    required this.enabled,
    this.onChanged,
    super.key,
  });

  final ItemAssessmentController controller;
  final bool enabled;
  final VoidCallback? onChanged;

  @override
  State<ItemSkipReasonSection> createState() => _ItemSkipReasonSectionState();
}

class _ItemSkipReasonSectionState extends State<ItemSkipReasonSection> {
  late final TextEditingController _reason = TextEditingController(
    text: widget.controller.skipReason ?? '',
  );

  @override
  void initState() {
    super.initState();
    // Persist every keystroke into the controller so the next save
    // carries it (the host refreshes the save bar through onChanged).
    _reason.addListener(() {
      widget.controller.setSkipReason(_reason.text);
      widget.onChanged?.call();
    });
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final required = widget.controller.reasonRequired;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.reason)),
        const SizedBox(height: TorqueTokens.s12),
        TorqueField(
          key: const Key('item-skip-reason'),
          label: required
              ? '${t(TechnicianKeys.reason)} *'
              : t(TechnicianKeys.reason),
          controller: _reason,
          enabled: widget.enabled,
          keyboardType: TextInputType.multiline,
          minLines: 1,
          maxLines: 3,
          helperText: required ? t(TechnicianKeys.commonReasonRequired) : null,
        ),
        if (widget.controller.item.reasonCodes.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s8),
          Wrap(
            spacing: TorqueTokens.s8,
            runSpacing: TorqueTokens.s8,
            children: [
              for (final code in widget.controller.item.reasonCodes)
                InkWell(
                  key: Key('item-reason-$code'),
                  borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
                  onTap: widget.enabled ? () => _reason.text = code : null,
                  child: TorquePill(
                    label: code,
                    tone: _reason.text.trim() == code
                        ? TorquePillTone.signal
                        : TorquePillTone.neutral,
                    showDot: false,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
