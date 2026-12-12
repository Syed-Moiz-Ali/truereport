import 'package:intl/intl.dart';
import 'package:l10n/ui_strings.dart';

import '../../../inspection_models.dart';
import '../../../shared/technician_intl.dart';

/// Moment a job belongs to: the schedule when present, otherwise the actual
/// start. Grouping and the printed time use this one value, so a job scheduled
/// yesterday but started today still belongs to yesterday and prints
/// yesterday's time.
///
/// Displayed on the Dubai wall clock used across the technician app.
DateTime? queueMoment(JobSummary job) {
  final scheduled = job.scheduledAt;
  final raw = scheduled != null && scheduled.isNotEmpty
      ? scheduled
      : (job.startedAt ?? '');
  return parseWallTime(raw);
}

/// Local-midnight key for grouping, or null when the job has no date.
DateTime? queueDayKey(JobSummary job) {
  final moment = queueMoment(job);
  if (moment == null) {
    return null;
  }
  return DateTime(moment.year, moment.month, moment.day);
}

String _localeName(String locale) {
  final language = locale.split(RegExp(r'[_-]')).first.toLowerCase();
  return language == 'ar' ? 'ar' : 'en';
}

DateFormat _format(String pattern, String locale) {
  try {
    return DateFormat(pattern, _localeName(locale));
  } on Exception {
    return DateFormat(pattern, 'en');
  }
}

String queueTimeLabel(JobSummary job) {
  final moment = queueMoment(job);
  if (moment == null) {
    return '';
  }
  // Western digits for times, matching the app's Arabic digit convention.
  // Explicit zone label: the wall clock is Asia/Dubai, never UTC.
  return "${_format('HH:mm', 'en').format(moment)} GST";
}

/// Appointment time of a job: the scheduled hour, falling back to the start
/// time when the job carries no schedule. The agenda gutter shows when the car
/// is due, not when the technician happened to open it.
///
/// Reads [queueMoment] so the label and the day bucket can never disagree.
/// Explicit `GST` suffix: Asia/Dubai wall clock, never UTC.
String queueSlotLabel(JobSummary job) {
  final moment = queueMoment(job);
  if (moment == null) {
    return '';
  }
  return "${_format('HH:mm', 'en').format(moment)} GST";
}

/// Vehicle identity for a queue row: make + model + year, falling back to the
/// plate and finally the job reference so a row is never blank.
String queueVehicleLabel(JobSummary job) {
  final year = job.vehicleYear;
  final base = '${job.vehicleMake} ${job.vehicleModel}'.trim();
  if (base.isEmpty) {
    return job.vehiclePlate ?? job.reference;
  }
  return year == null ? base : '$base $year';
}

/// Id of the job whose inspection is open right now, or null. The agenda marks
/// exactly one row as live, so this is the single source for that state.
String? queueLiveJobId(List<JobSummary> jobs) {
  // gate-allow: codes — flow state, not a display label.
  for (final job in jobs) {
    if (job.status == 'IN_PROGRESS') {
      return job.id;
    }
  }
  return null;
}

/// Time of the next job that has not reached its hour yet, otherwise the live
/// job's time. Null when the day holds nothing left to start.
String? queueNextTimeLabel(List<JobSummary> jobs, {DateTime? now}) {
  final dubai = (now ?? DateTime.now()).toUtc().add(technicianDubaiOffset);
  for (final job in jobs) {
    final moment = queueMoment(job);
    if (moment != null && moment.isAfter(dubai)) {
      return queueSlotLabel(job);
    }
  }
  final live = queueLiveJobId(jobs);
  if (live == null) {
    return null;
  }
  for (final job in jobs) {
    if (job.id == live) {
      return queueSlotLabel(job);
    }
  }
  return null;
}

String queueDateFormat(DateTime day, String locale, {bool weekday = true}) =>
    _format(weekday ? 'EEE d MMM' : 'd MMM', locale).format(day);

DateTime queueTodayKey([DateTime? now]) {
  final dubai = (now ?? DateTime.now()).toUtc().add(technicianDubaiOffset);
  return DateTime(dubai.year, dubai.month, dubai.day);
}

String queueWeekdayShort(DateTime day, String locale) =>
    _format('EEE', locale).format(day);

String queueDayNumber(DateTime day) => _format('d', 'en').format(day);

String queueDayLabel(
  DateTime? day,
  UiStrings t,
  String locale, {
  DateTime? now,
}) {
  if (day == null) {
    return t(TechnicianKeys.technicianQueued);
  }
  final todayKey = queueTodayKey(now);
  final difference = day.difference(todayKey).inDays;
  if (difference == 0) {
    return t(TechnicianKeys.dashboardToday, {
      'date': queueDateFormat(day, locale, weekday: false),
    });
  }
  return queueDateFormat(day, locale);
}

/// Group order: today, upcoming (ascending), past (descending), no date.
List<QueueDaySection> groupQueueJobs(List<JobSummary> jobs, {DateTime? now}) {
  final todayKey = queueTodayKey(now);
  final buckets = <DateTime, List<JobSummary>>{};
  final undated = <JobSummary>[];

  for (final job in jobs) {
    final key = queueDayKey(job);
    if (key == null) {
      undated.add(job);
    } else {
      buckets.putIfAbsent(key, () => <JobSummary>[]).add(job);
    }
  }

  final upcoming = buckets.keys.where((key) => key.isAfter(todayKey)).toList()
    ..sort();
  final past = buckets.keys.where((key) => key.isBefore(todayKey)).toList()
    ..sort((a, b) => b.compareTo(a));
  final ordered = <DateTime>[
    if (buckets.containsKey(todayKey)) todayKey,
    ...upcoming,
    ...past,
  ];

  return [
    for (final key in ordered)
      QueueDaySection(
        day: key,
        jobs: buckets[key]!
          ..sort((a, b) {
            final left = queueMoment(a);
            final right = queueMoment(b);
            if (left == null || right == null) {
              return 0;
            }
            return left.compareTo(right);
          }),
      ),
    if (undated.isNotEmpty) QueueDaySection(day: null, jobs: undated),
  ];
}

class QueueDaySection {
  const QueueDaySection({required this.day, required this.jobs});

  final DateTime? day;
  final List<JobSummary> jobs;
}
