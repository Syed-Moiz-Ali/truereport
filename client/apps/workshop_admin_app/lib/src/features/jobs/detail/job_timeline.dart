import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';

import '../../../workshop_job_providers.dart';
import '../shared/reference_status.dart';

class JobTimeline extends ConsumerStatefulWidget {
  const JobTimeline({required this.jobId, super.key});
  final String jobId;
  @override
  ConsumerState<JobTimeline> createState() => _JobTimelineState();
}

class _JobTimelineState extends ConsumerState<JobTimeline> {
  int _pages = 1;
  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final statuses = ref.watch(statusesProvider('job')).value;
    final last = ref.watch(
      jobHistoryPageProvider((jobId: widget.jobId, page: _pages - 1)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t(WorkshopAdminKeys.jobsHistory),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (var page = 0; page < _pages; page++)
          ref
              .watch(jobHistoryPageProvider((jobId: widget.jobId, page: page)))
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => TextButton(
                  onPressed: () => ref.invalidate(jobHistoryPageProvider),
                  child: Text(t(WorkshopAdminKeys.retryAction)),
                ),
                data: (rows) => Column(
                  children: [
                    for (final event in rows)
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(
                          referenceStatusText(
                            statuses,
                            event.toStatus,
                            strings: UiStrings.of(context),
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (event.actorName != null) event.actorName!,
                            if (event.occurredAt != null)
                              _date(context, event.occurredAt!),
                            if (event.reason != null) event.reason!,
                          ].join(' · '),
                        ),
                      ),
                  ],
                ),
              ),
        if ((last.value?.length ?? 0) == 20)
          TextButton(
            onPressed: () => setState(() => _pages++),
            child: Text(t(WorkshopAdminKeys.jobsLoadMore)),
          ),
      ],
    );
  }

  String _date(BuildContext context, String raw) {
    return WorkshopClock.formatInstantWithZone(context, raw, fallback: raw);
  }
}
