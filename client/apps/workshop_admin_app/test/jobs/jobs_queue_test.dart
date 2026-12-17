import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/jobs/dispatch/dispatch_queue.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _messages = <String, String>{
  'jobsTab': 'Jobs',
  'jobsCountSummary': '{total} jobs · {review} need review',
  'jobsQueueSubtitle': 'Workshop dispatch queue',
  'newJob': 'New job',
  'search': 'Search',
  'filterAll': 'All',
  'retry': 'Refresh',
  'retryAction': 'Retry',
  'commonLoadFailed': 'Could not load jobs.',
  'jobsNoJobsInView': 'No jobs in this view',
  'noResults': 'No matching results.',
  'jobsClearFilters': 'Clear filters',
  'jobsEmptyFirstUseTitle': 'No jobs yet',
  'jobsEmptyFirstUseBody': 'Create the first job to start the queue.',
  'jobsCreateCta': 'Create job',
  'jobsPageRange': '{start}–{end} of {total}',
  'commonPrevious': 'Previous',
  'commonNext': 'Next',
  'unassigned': 'Unassigned',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'statusDraft': 'Draft',
  'statusScheduled': 'Scheduled',
  'statusAssigned': 'Assigned',
  'statusInProgress': 'In progress',
  'statusPendingReview': 'Pending review',
  'statusApproved': 'Approved',
  'statusPublished': 'Published',
  'statusRejected': 'Rejected',
  'statusCancelled': 'Cancelled',
  'statusClosed': 'Closed',
  'roleTechnician': 'Technician',
  'roleWorkshopAdmin': 'Workshop Admin',
};

const _zeroCounts = CleanJobCounts(
  total: 0,
  draft: 0,
  scheduled: 0,
  assigned: 0,
  inProgress: 0,
  pendingReview: 0,
  approved: 0,
  published: 0,
  rejected: 0,
  cancelled: 0,
);

void main() {
  testWidgets('chip counts render All + non-zero statuses and filter narrows', (
    tester,
  ) async {
    final seenKeys = <String>[];
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith((ref, key) async {
          seenKeys.add(key);
          return JobPage(
            items: fixturePendingJobs.items,
            page: 0,
            size: 20,
            total: 39,
            totalPages: 2,
          );
        }),
      ),
      child: const Scaffold(body: DispatchQueuePage()),
    );

    expect(find.textContaining('39'), findsWidgets);
    expect(find.byKey(const Key('jobs-filter-all')), findsOneWidget);
    expect(find.textContaining('All \u206639\u2069'), findsOneWidget);
    expect(find.byKey(const Key('jobs-filter-PENDING_REVIEW')), findsOneWidget);
    expect(find.byKey(const Key('jobs-filter-CLOSED')), findsNothing);

    await tester.tap(find.byKey(const Key('jobs-filter-PENDING_REVIEW')));
    await tester.pumpAndSettle();

    expect(
      seenKeys.last,
      cleanJobsKey(page: 0, size: 20, status: 'PENDING_REVIEW', search: ''),
    );
  });

  testWidgets('search debounces 300ms and clear resets query', (tester) async {
    final seenKeys = <String>[];
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith((ref, key) async {
          seenKeys.add(key);
          return JobPage(
            items: fixturePendingJobs.items,
            page: 0,
            size: 20,
            total: 2,
            totalPages: 1,
          );
        }),
      ),
      child: const Scaffold(body: DispatchQueuePage()),
    );

    seenKeys.clear();
    await tester.enterText(find.byKey(const Key('jobs-search')), 'toyota');
    await tester.pump(const Duration(milliseconds: 150));
    expect(seenKeys, isEmpty);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(
      seenKeys.last,
      cleanJobsKey(page: 0, size: 20, status: '', search: 'toyota'),
    );

    await tester.tap(find.byKey(const Key('jobs-search-clear')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byKey(const Key('jobs-search')));
    expect(field.controller?.text, isEmpty);
    expect(find.byKey(const Key('jobs-search-clear')), findsNothing);
  });

  testWidgets('no-results state clears filters and empty workshop shows CTA', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        counts: _zeroCounts,
        jobsOverride: cleanJobsProvider.overrideWith(
          (ref, key) async => const JobPage(
            items: <CleanJob>[],
            page: 0,
            size: 20,
            total: 0,
            totalPages: 0,
          ),
        ),
      ),
      child: const Scaffold(
        body: DispatchQueuePage(initialStatus: 'PENDING_REVIEW'),
      ),
    );

    expect(find.text('No jobs in this view'), findsOneWidget);
    expect(find.byKey(const Key('jobs-clear-filters')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('jobs-clear-filters')));
    await tester.tap(find.byKey(const Key('jobs-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.text('No jobs yet'), findsOneWidget);
    expect(find.byKey(const Key('jobs-empty-create')), findsOneWidget);
  });

  testWidgets('error state retries cleanly', (tester) async {
    var shouldFail = true;
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith((ref, key) async {
          if (shouldFail) {
            throw Exception('network down');
          }
          return JobPage(
            items: fixturePendingJobs.items,
            page: 0,
            size: 20,
            total: 2,
            totalPages: 1,
          );
        }),
      ),
      child: const Scaffold(body: DispatchQueuePage()),
    );

    expect(find.text('Could not load jobs.'), findsOneWidget);
    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('job-job-1')), findsOneWidget);
  });

  testWidgets('pager shows range and disables prev/next at ends', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith((ref, key) async {
          final isPage1 = key.startsWith('1\u0001');
          return JobPage(
            items: fixturePendingJobs.items,
            page: isPage1 ? 1 : 0,
            size: 20,
            total: 22,
            totalPages: 2,
          );
        }),
      ),
      child: const Scaffold(body: DispatchQueuePage()),
    );

    expect(
      find.textContaining('\u20661\u2069–\u20662\u2069 of \u206622\u2069'),
      findsOneWidget,
    );
    expect(
      tester.widget<WsIconButton>(find.byKey(const Key('jobs-prev-page'))).onPressed,
      isNull,
    );
    expect(
      tester.widget<WsIconButton>(find.byKey(const Key('jobs-next-page'))).onPressed,
      isNotNull,
    );

    await tester.tap(find.byKey(const Key('jobs-next-page')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<WsIconButton>(find.byKey(const Key('jobs-prev-page'))).onPressed,
      isNotNull,
    );
    expect(
      tester.widget<WsIconButton>(find.byKey(const Key('jobs-next-page'))).onPressed,
      isNull,
    );
  });

  testWidgets('row tap opens detail and renders cleanly in RTL and 200%', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      textScale: 2.0,
      messages: _messages,
      overrides: [
        ...workshopOverrides(activeLanguage: 'ar'),
        cleanJobProvider('job-1').overrideWith(
          (ref) async => fixturePendingJobs.items.first,
        ),
      ],
      child: const Scaffold(body: DispatchQueuePage()),
    );

    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('job-job-1')));
    await tester.pumpAndSettle();
    expect(find.byType(JobRecordPage), findsOneWidget);
  });

  testWidgets('source badge renders per job source', (tester) async {
    final base = fixturePendingJobs.items;
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith(
          (ref, key) async => JobPage(
            items: <CleanJob>[
              base[0].copyWith(source: 'TECHNICIAN'),
              base[1].copyWith(source: 'ADMIN'),
            ],
            page: 0,
            size: 20,
            total: 2,
            totalPages: 1,
          ),
        ),
      ),
      child: const Scaffold(body: DispatchQueuePage()),
    );

    expect(find.byKey(const Key('job-source-TECHNICIAN')), findsOneWidget);
    expect(find.byKey(const Key('job-source-ADMIN')), findsOneWidget);
  });
}
