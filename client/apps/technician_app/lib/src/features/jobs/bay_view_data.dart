import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/item_sync_state.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'bay_format.dart';
import 'bay_job_tile.dart';
import 'bay_live_tile.dart';
import 'queue/queue_model.dart';

/// Status tone by meaning (DESIGN § Status system): emerald = in
/// progress/done, amber = scheduled/needs you, rose = cancelled/rejected,
/// neutral = assigned/idle. Tone only — labels resolve through the served
/// job statuses (statusesProvider('job') records in deriveBayViewData).
TorqueStatusTone bayToneFor(JobSummary job) {
  if (isDoneJob(job)) {
    return (job.status == 'CANCELLED' || job.status == 'REJECTED')
        ? TorqueStatusTone.blocked
        : TorqueStatusTone.done;
  }
  return switch (job.status) {
    // gate-allow: behaviour - tone only; label is the served job status.
    'IN_PROGRESS' => TorqueStatusTone.active,
    // gate-allow: behaviour - tone only; label is the served job status.
    'SCHEDULED' => TorqueStatusTone.pending,
    _ => TorqueStatusTone.neutral,
  };
}

typedef BayViewData = ({
  BayLiveCarData? liveData,
  BayCompactCarData? nextUpCar,
  List<BayCompactCarData> laterCars,
  List<BayCompactCarData> doneCars,
  int kpiJobs,
  int kpiDone,
  int kpiLeft,
  int kpiOverdue,
  int groupToStart,
  int groupActive,
  int groupDone,
});

/// Derives every number and tile datum the board renders from the same
/// loaded buckets (no invented values): KPIs, live hero, next-up split.
BayViewData deriveBayViewData({
  required UiStrings t,
  required QueueBuckets buckets,
  required JobSummary? focus,
  required List<JobSummary> gridCars,
  required List<ReferenceRecord> statuses,
  required bool statusesReady,
  required bool isDoneView,
  Map<String, ItemSyncState> syncStates = const <String, ItemSyncState>{},
}) {
  final startedTime = focus == null ? null : bayStartedTime(focus);
  final liveData = focus == null
      ? null
      : BayLiveCarData(
          id: focus.id,
          statusLabel: focus.status == 'IN_PROGRESS'
              ? t(TechnicianKeys.technicianBayLive)
              : t(TechnicianKeys.technicianBayNext),
          isLive: focus.status == 'IN_PROGRESS',
          time: bayShortTime(focus),
          vehicle: bayVehicleLabel(focus),
          plate: focus.vehiclePlate ?? focus.reference,
          customer: focus.customerName,
          jobRef: focus.reference,
          done: focus.completedItems,
          total: focus.totalItems,
          progressText: t(TechnicianKeys.technicianBayItemsOf, {
            'done': '${focus.completedItems}',
            'total': '${focus.totalItems}',
          }),
          actionLabel: verbFor(focus) == QueueVerb.start
              ? t(TechnicianKeys.start)
              : t(TechnicianKeys.technicianDeckContinueAction),
          openJobLabel: t(TechnicianKeys.jobsOpenJob),
          syncState: syncStates[focus.id],
          startedMeta: startedTime == null
              ? null
              : t(TechnicianKeys.technicianBayStartedAt, {'time': startedTime}),
        );

  BayCompactCarData toCompact(JobSummary job) => BayCompactCarData(
    id: job.id,
    time: bayShortTime(job),
    vehicle: bayVehicleLabel(job),
    plate: job.vehiclePlate ?? job.reference,
    customer: job.customerName,
    statusLabel: statusesReady
        ? referenceStatusCodeLabel(statuses, job.status, strings: t)
        : '—',
    statusTone: bayToneFor(job),
    syncState: syncStates[job.id],
    progressText: t(TechnicianKeys.technicianBayItemsOf, {
      'done': '${job.completedItems}',
      'total': '${job.totalItems}',
    }),
  );

  final compactCars = gridCars.map(toCompact).toList();
  final doneCars = buckets.doneToday.map(toCompact).toList();
  final nextUpCar = !isDoneView && compactCars.isNotEmpty
      ? compactCars.first
      : null;
  final laterCars = nextUpCar == null
      ? (isDoneView ? const <BayCompactCarData>[] : compactCars)
      : compactCars.skip(1).toList();

  // KPI strip + footer derive from the same buckets the list renders:
  // JOBS = every visible job, DONE = doneToday, LEFT = actionable
  // remaining, OVERDUE = unfinished bucket (past/undated actionable).
  final kpiJobs = buckets.visible.length;
  final kpiDone = buckets.doneToday.length;
  final kpiLeft =
      buckets.now.length +
      buckets.today.length +
      buckets.upcoming.length +
      buckets.unfinished.length;
  final kpiOverdue = buckets.unfinished.length;
  // Ready / active / done grouping from the same buckets as the list, so
  // the group counts can never disagree with the rows.
  return (
    liveData: liveData,
    nextUpCar: nextUpCar,
    laterCars: laterCars,
    doneCars: doneCars,
    kpiJobs: kpiJobs,
    kpiDone: kpiDone,
    kpiLeft: kpiLeft,
    kpiOverdue: kpiOverdue,
    groupToStart: buckets.toStartCount,
    groupActive: buckets.inProgressCount,
    groupDone: buckets.doneToday.length,
  );
}
