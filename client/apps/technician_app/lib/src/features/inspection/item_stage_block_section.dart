import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';
import 'item_skip_actions.dart';
import 'item_skip_reason_section.dart';

/// TPL4-02: road-test safety block. Rendered instead of the result options
/// when the item's stage has an incomplete prerequisite stage: the stage is
/// not executable yet, so the only accepted outcome is a recorded block -
/// the reason is stored on the assessment and never shown as a pass. The
/// reason picker offers the item-configured reason codes when the template
/// serves any, the free-text field always stays.
class ItemStageBlockSection extends StatelessWidget {
  const ItemStageBlockSection({
    required this.controller,
    required this.enabled,
    this.onChanged,
    super.key,
  });

  final ItemAssessmentController controller;
  final bool enabled;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final prerequisite = controller.prerequisiteStageName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueBanner(
          key: const Key('item-stage-blocked'),
          tone: TorqueBannerTone.signal,
          icon: Icons.front_hand_outlined,
          message: prerequisite == null
              ? t(TechnicianKeys.blocked)
              : '${t(TechnicianKeys.blocked)} · $prerequisite',
        ),
        const SizedBox(height: TorqueTokens.s12),
        Text(
          t(TechnicianKeys.commonReasonRequired),
          style: type.bodySm.copyWith(color: TorquePalette.ink2),
        ),
        const SizedBox(height: TorqueTokens.s16),
        ItemSkipReasonSection(
          controller: controller,
          enabled: enabled,
          onChanged: onChanged,
        ),
        const SizedBox(height: TorqueTokens.s16),
        TorqueButton(
          key: const Key('item-stage-block-record'),
          label: t(TechnicianKeys.blocked),
          expand: true,
          onPressed: enabled && (controller.skipReason ?? '').isNotEmpty
              ? () {
                  if (controller.markUnableToInspect(
                    controller.skipReason ?? '',
                  )) {
                    onChanged?.call();
                  }
                }
              : null,
        ),
      ],
    );
  }
}
