import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Ready / active / done grouping chips for the bay board. The counts come
/// from the same buckets as the rendered rows, so the groups can never
/// disagree with the list; empty groups render nothing at all.
class BayGroupSummary extends StatelessWidget {
  const BayGroupSummary({
    required this.toStart,
    required this.active,
    required this.done,
    super.key,
  });

  final int toStart;
  final int active;
  final int done;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Wrap(
      key: const Key('bay-group-summary'),
      spacing: TorqueTokens.s8,
      runSpacing: TorqueTokens.s8,
      children: [
        if (active > 0)
          TorqueStatusChip(
            label: t(TechnicianKeys.technicianBayInProgress, {'count': active}),
            tone: TorqueStatusTone.active,
          ),
        if (toStart > 0)
          TorqueStatusChip(
            label: t(TechnicianKeys.technicianBayToStart, {'count': toStart}),
            tone: TorqueStatusTone.pending,
          ),
        if (done > 0)
          TorqueStatusChip(
            label: t(TechnicianKeys.technicianBayDone, {'count': done}),
            tone: TorqueStatusTone.done,
          ),
      ],
    );
  }
}
