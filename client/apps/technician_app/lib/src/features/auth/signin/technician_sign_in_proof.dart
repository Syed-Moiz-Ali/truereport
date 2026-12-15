import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Proof points for the technician sign-in (extracted from the layout
/// to keep it within the 400-line hygiene cap; M0-08).
class TechnicianProofPoint extends StatelessWidget {
  const TechnicianProofPoint({required this.label, super.key});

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
class TechnicianProofStrip extends StatelessWidget {
  const TechnicianProofStrip({required this.labels, super.key});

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
