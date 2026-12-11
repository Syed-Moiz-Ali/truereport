import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/shared/technician_intl.dart';

import 'queue/jobs_queue_format.dart';

/// Bay display formatting (T2): thin pass-throughs over the shared queue
/// formatters so the board widgets never format dates or vehicle labels
/// inline. Bucketing/verbs stay in `queue/queue_model.dart`.
String bayDateLabel(DateTime day, String locale) =>
    queueDateFormat(day, locale);

String bayVehicleLabel(JobSummary job) => queueVehicleLabel(job);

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
