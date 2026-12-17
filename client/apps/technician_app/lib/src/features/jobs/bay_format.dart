import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/shared/technician_intl.dart';

import 'queue/jobs_queue_format.dart';

/// Bay display formatting (T2): thin pass-throughs over the shared queue
/// formatters so the board widgets never format dates or vehicle labels
/// inline. Bucketing/verbs stay in `queue/queue_model.dart`.
String bayDateLabel(DateTime day, String locale) =>
    queueDateFormat(day, locale);

String bayVehicleLabel(JobSummary job) => queueVehicleLabel(job);

/// Client-side search over the jobs already loaded on this phone: reference,
/// vehicle, plate or customer name, case-insensitive.
bool bayMatchesSearch(JobSummary job, String term) {
  if (term.isEmpty) return true;
  return job.reference.toLowerCase().contains(term) ||
      job.vehicleMake.toLowerCase().contains(term) ||
      job.vehicleModel.toLowerCase().contains(term) ||
      (job.vehiclePlate ?? '').toLowerCase().contains(term) ||
      job.customerName.toLowerCase().contains(term);
}

/// Plural-safe job count for every section header/footer (T2.5.1):
/// exactly "1 job" for one, "{count} jobs" otherwise.
String bayJobsCountLabel(UiStrings t, int count) => count == 1
    ? t(TechnicianKeys.technicianBayJobsCountOne)
    : t(TechnicianKeys.technicianBayJobsCountMany, <String, Object?>{
        'count': count,
      });

/// HH:mm from the job's queue moment (scheduled/completion), empty when
/// the job has no moment.
/// HH:mm the job actually started (startedAt, Dubai wall clock), or null
/// when the job has not started / carries no start time.
String? bayStartedTime(JobSummary job) {
  final wall = parseWallTime(job.startedAt);
  if (wall == null) return null;
  final mm = wall.minute.toString().padLeft(2, '0');
  return '${wall.hour}:$mm';
}

String bayShortTime(JobSummary job) {
  final m = queueMoment(job);
  if (m == null) return '';
  final hh = m.hour.toString().padLeft(2, '0');
  final mm = m.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}
