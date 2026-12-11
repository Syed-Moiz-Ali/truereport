import 'package:technician_app/src/inspection_models.dart';

import 'queue/jobs_queue_format.dart';

/// Bay display formatting (T2): thin pass-throughs over the shared queue
/// formatters so the board widgets never format dates or vehicle labels
/// inline. Bucketing/verbs stay in `queue/queue_model.dart`.
String bayDateLabel(DateTime day, String locale) =>
    queueDateFormat(day, locale);

String bayVehicleLabel(JobSummary job) => queueVehicleLabel(job);

/// HH:mm from the job's queue moment (scheduled/completion), empty when
/// the job has no moment.
String bayShortTime(JobSummary job) {
  final m = queueMoment(job);
  if (m == null) return '';
  final hh = m.hour.toString().padLeft(2, '0');
  final mm = m.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}
