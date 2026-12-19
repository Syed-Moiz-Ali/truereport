/// T-09: the widgets that render the shared evidence vocabulary
/// ([evidence_state.dart]) - state badge, requirement count chips and the
/// required placeholder tile. Split from the vocabulary to keep both files
/// under the 400-line hygiene cap.
library;

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'evidence_state.dart';

/// Compact state chip over a tile or row (badge text from [EvidenceState]).
class EvidenceStateBadge extends StatelessWidget {
  const EvidenceStateBadge({
    required this.state,
    this.onTap,
    this.label,
    super.key,
  });

  final EvidenceState state;
  final VoidCallback? onTap;

  /// Overrides the state label (e.g. a video duration).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final key = state.badgeLabelKey;
    final text = label ?? (key == null ? '' : t(key));
    if (text.isEmpty) {
      return const SizedBox.shrink();
    }
    final colors = state.colors;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusPlate),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onTap != null && state.canRetry) ...[
            Icon(Icons.refresh, size: 10, color: colors.foreground),
            const SizedBox(width: 2),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: type.micro.copyWith(
                  color: colors.foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null || !state.canRetry) {
      return chip;
    }
    // Retry chip: >=44px hit area with button semantics.
    return Semantics(
      button: true,
      label: text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(alignment: Alignment.center, child: chip),
        ),
      ),
    );
  }
}

/// "n / m" requirement chip for one type, green when met.
class EvidenceCountChip extends StatelessWidget {
  const EvidenceCountChip({required this.slot, super.key});

  final EvidenceRequirementSlot slot;

  String _label(UiStrings t) {
    final params = <String, String>{
      'count': '${slot.shownCaptured}',
      'required': '${slot.required}',
    };
    if (slot.type == 'VIDEO') {
      return t(TechnicianKeys.technicianEvidenceVideoCount, params);
    }
    if (slot.type == 'DOCUMENT') {
      return t(TechnicianKeys.technicianEvidenceDocumentCount, params);
    }
    return t(TechnicianKeys.technicianEvidencePhotoCount, params);
  }

  @override
  Widget build(BuildContext context) {
    final text = _label(UiStrings.of(context));
    final visual = EvidenceTypeVisual.of(slot.type);
    final color = slot.met ? TorquePalette.done : TorquePalette.warning;
    final background = slot.met
        ? TorquePalette.doneSoft
        : TorquePalette.warningSoft;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: TorqueTokens.s8,
          vertical: TorqueTokens.s4,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(visual.icon, size: 14, color: color),
            const SizedBox(width: TorqueTokens.s4),
            Flexible(
              child: Text(
                text,
                maxLines: 2,
                style: context.torque.type.meta
                    .copyWith(color: color, fontWeight: FontWeight.w600)
                    .tabular(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The requirement chips row for an item's evidence slots (hidden when the
/// config demands nothing).
class EvidenceRequirementChips extends StatelessWidget {
  const EvidenceRequirementChips({required this.slots, super.key});

  final List<EvidenceRequirementSlot> slots;

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: TorqueTokens.s8,
      runSpacing: TorqueTokens.s8,
      children: [
        for (final slot in slots)
          EvidenceCountChip(
            key: ValueKey<String>('evidence-requirement-${slot.type}'),
            slot: slot,
          ),
      ],
    );
  }
}

/// Placeholder tile for a configured requirement with no capture: the same
/// 72px footprint as a captured tile, a warning border, and the shared
/// [EvidenceState.required] badge.
class EvidenceRequiredTile extends StatelessWidget {
  const EvidenceRequiredTile({required this.type, this.onTap, super.key});

  final String type;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final visual = EvidenceTypeVisual.of(type);
    final label = t(visual.labelKey);
    final tile = Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: TorquePalette.warningSoft.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
        border: Border.all(color: TorquePalette.warning, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(visual.icon, size: 22, color: TorquePalette.warning),
          const SizedBox(height: TorqueTokens.s4),
          const EvidenceStateBadge(state: EvidenceState.required),
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      label: '$label, ${t(TechnicianKeys.technicianEvidenceStateRequired)}',
      excludeSemantics: true,
      child: onTap == null
          ? tile
          : Material(
              color: TorquePalette.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
                child: tile,
              ),
            ),
    );
  }
}
