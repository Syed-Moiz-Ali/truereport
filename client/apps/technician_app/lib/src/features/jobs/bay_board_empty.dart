import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Designed empty state for the bay board (T2.5): an empty queue offers
/// "create job" (the primary next action) plus a refresh, while a filtered
/// no-match offers clearing the filters. Split from bay_board_body.dart to
/// respect the 400-line cap.
class BayBoardEmpty extends StatelessWidget {
  const BayBoardEmpty({
    required this.emptyQueue,
    required this.onCreateJob,
    required this.onRefresh,
    required this.onClearFilters,
    super.key,
  });

  final bool emptyQueue;
  final VoidCallback onCreateJob;
  final VoidCallback onRefresh;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return TorqueSurface(
      padding: EdgeInsets.zero,
      child: TorqueEmpty(
        icon: emptyQueue ? Icons.directions_car_outlined : Icons.search_off,
        title: emptyQueue
            ? t(TechnicianKeys.technicianBayNoCar)
            : t(TechnicianKeys.technicianBayNoResults),
        message: emptyQueue
            ? t(TechnicianKeys.technicianBayEmptyBody)
            : t(TechnicianKeys.technicianNoJobsBody),
        action: emptyQueue
            ? Wrap(
                spacing: TorqueTokens.s8,
                runSpacing: TorqueTokens.s8,
                alignment: WrapAlignment.center,
                children: [
                  TorqueButton(
                    key: const Key('bay-empty-create'),
                    label: t(TechnicianKeys.jobsCreateCta),
                    onPressed: onCreateJob,
                  ),
                  TorqueButton(
                    key: const Key('bay-empty-refresh'),
                    label: t(TechnicianKeys.refresh),
                    variant: TorqueButtonVariant.tonal,
                    onPressed: onRefresh,
                  ),
                ],
              )
            : TorqueButton(
                key: const Key('bay-no-results-clear'),
                label: t(TechnicianKeys.technicianBayClear),
                variant: TorqueButtonVariant.tonal,
                onPressed: onClearFilters,
              ),
      ),
    );
  }
}
