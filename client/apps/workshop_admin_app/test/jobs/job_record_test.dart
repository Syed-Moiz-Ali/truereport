import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _messages = <String, String>{
  'commonBack': 'Back',
  'commonLoadFailed': 'Could not load job.',
  'commonNotAvailable': '—',
  'retryAction': 'Retry',
  'jobDetailMoreActions': 'More actions',
  'jobsNotFound': 'This job no longer exists.',
  'jobsRecordBackToJobs': 'Back to jobs',
  'jobsRecordReviewAndDecide': 'Review & decide',
  'jobsRecordPublish': 'Publish',
  'jobsRecordCustomerLink': 'Customer link',
  'jobsRecordSubmissions': 'Submissions',
  'jobsRecordRevision': 'Revision {number}',
  'jobsRecordAssessed': '{assessed} / {total} assessed',
  'jobsRecordReportAndLink': 'Report & link',
  'jobsRecordOpenReport': 'Open report',
  'jobsRecordDocuments': 'Documents',
  'jobsRecordScore': '{score}/100',
  'jobsRecordStepOf': 'Step {current} of {total} · {label}',
  'jobsRecordPhotoOne': '{count} photo',
  'jobsRecordPhotoMany': '{count} photos',
  'jobsRecordVideoOne': '{count} video',
  'jobsRecordVideoMany': '{count} videos',
  'jobsRecordShowAll': 'Show all {count}',
  'jobsAwaitingSubmission': 'Awaiting submission',
  'jobsAwaitingSubmissionBody': 'The technician has not submitted findings yet.',
  'jobsNotScored': 'Not scored yet',
  'jobsReviewStatus': 'Review',
  'jobsPublicationStatus': 'Publication',
  'jobsVin': 'VIN',
  'jobsOdometer': 'Odometer',
  'jobsCustomer': 'Customer',
  'jobsTechnician': 'Technician',
  'templatesTab': 'Template',
  'scheduledAt': 'Scheduled',
  'jobsFieldPreferredLanguage': 'Preferred language',
  'status': 'Status',
  'findings': 'Findings',
  'jobsNoFindings': 'No findings',
  'jobsHistory': 'Timeline',
  'jobsLoadMore': 'Load more',
  'unassigned': 'Unassigned',
  'reportVersionLabel': 'Report version',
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
  'actionReopen': 'Reopen',
  'actionAssign': 'Assign',
  'actionCancel': 'Cancel',
  'templatesSource': 'Source',
  'roleTechnician': 'Technician',
  'roleWorkshopAdmin': 'Workshop Admin',
};

CleanJob _jobWithStatus(
  String status, {
  String? cancelReason,
  List<JobAction> allowedActions = const <JobAction>[],
}) {
  final base = fixturePendingJobs.items.first;
  return CleanJob(
    id: base.id,
    reference: base.reference,
    status: status,
    reviewStatus: base.reviewStatus,
    publicationStatus: base.publicationStatus,
    templateVersionId: base.templateVersionId,
    templateName: base.templateName,
    templateVersionNo: base.templateVersionNo,
    assignedTechnicianId: base.assignedTechnicianId,
    assignedTechnicianName: base.assignedTechnicianName,
    customerName: base.customerName,
    customerPhone: base.customerPhone,
    customerEmail: base.customerEmail,
    vehicleVin: base.vehicleVin,
    vehicleMake: base.vehicleMake,
    vehicleModel: base.vehicleModel,
    vehicleYear: base.vehicleYear,
    vehiclePlate: base.vehiclePlate,
    odometerValue: base.odometerValue,
    odometerUnit: base.odometerUnit,
    transmission: base.transmission,
    fuelType: base.fuelType,
    preferredLanguage: 'ar',
    scheduledAt: base.scheduledAt,
    startedAt: base.startedAt,
    completedAt: base.completedAt,
    approvedAt: base.approvedAt,
    publishedAt: base.publishedAt,
    cancelledAt: base.cancelledAt,
    approvedBy: base.approvedBy,
    cancelledBy: base.cancelledBy,
    cancelReason: cancelReason,
    score: base.score,
    gradeCode: base.gradeCode,
    safetyCapApplied: base.safetyCapApplied,
    safetyCapReason: base.safetyCapReason,
    consentGranted: true,
    createdAt: base.createdAt,
    updatedAt: base.updatedAt,
    version: 1,
    allowedActions: allowedActions,
  );
}

List<Override> _recordOverrides({
  CleanJob? job,
  JobReview? review,
  List<SubmissionRevision> submissions = const <SubmissionRevision>[],
  List<JobHistoryEvent> historyPage0 = const <JobHistoryEvent>[],
  List<JobHistoryEvent> historyPage1 = const <JobHistoryEvent>[],
  List<JobAssignment> assignments = const <JobAssignment>[],
  Override? jobOverride,
}) {
  final effectiveJob = job ?? _jobWithStatus('PENDING_REVIEW');
  final effectiveReview =
      review ??
      const JobReview(
        jobId: 'job-1',
        status: 'PENDING_REVIEW',
        itemsAssessed: 10,
        itemsTotal: 12,
        scorePreview: 84,
        gradePreview: 'B',
        safetyCapPreview: null,
        findings: <ReviewFinding>[
          ReviewFinding(
            itemVersionId: 'item-1',
            stableCode: 'BRAKE_PAD_FRONT',
            label: 'Front brake pads',
            resultCode: 'FAIL',
            score: 40,
            evidencePhotos: <dynamic>[
              {'id': 'photo-1234', 'type': 'PHOTO'},
            ],
            evidenceVideos: <dynamic>[],
            signaturePresent: false,
            completedAt: null,
            issueValues: <String, dynamic>{},
          ),
        ],
      );
  return <Override>[
    ...workshopOverrides(),
    jobOverride ?? cleanJobProvider('job-1').overrideWith((ref) async => effectiveJob),
    jobReviewProvider('job-1').overrideWith((ref) async => effectiveReview),
    jobAssignmentsProvider('job-1').overrideWith((ref) async => assignments),
    jobSubmissionsProvider('job-1').overrideWith((ref) async => submissions),
    jobHistoryPageProvider.overrideWith((ref, query) async {
      if (query.page == 0) return historyPage0;
      if (query.page == 1) return historyPage1;
      return const <JobHistoryEvent>[];
    }),
    jobDocumentsProvider('job-1').overrideWith((ref) async => const <JobDocument>[]),
    publicLinkProvider('job-1').overrideWith(
      (ref) async => const PublicLink(
        jobId: 'job-1',
        status: 'INACTIVE',
        publicUrl: null,
        token: null,
        qrUrl: null,
        pdfDownloadEnabled: false,
        activatedAt: null,
        revokedAt: null,
        revocationReason: null,
      ),
    ),
    reportProvider('job-1').overrideWith(
      (ref) async => const ReportAdmin(
        reportId: 'rep-1',
        jobId: 'job-1',
        reportNumber: 'REP-001',
        version: 2,
        generationStatus: 'READY',
        generationError: null,
        attempts: 1,
        reportReady: true,
        pdfReady: true,
        pdfDownloadEnabled: true,
        linkState: 'INACTIVE',
        consentState: 'GRANTED',
        publicUrl: null,
        finalizedAt: '',
        snapshotHash: 'abcdef123456',
      ),
    ),
  ];
}

void main() {
  testWidgets('header primary action matches served actions per status', (
    tester,
  ) async {
    Future<void> checkStatus(
      String status,
      String expectedLabel,
      List<JobAction> actions,
    ) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpShot(
        tester,
        size: const Size(1280, 900),
        messages: _messages,
        overrides: _recordOverrides(
          job: _jobWithStatus(status, allowedActions: actions),
        ),
        child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('record-primary-action')),
          matching: find.text(expectedLabel),
        ),
        findsOneWidget,
      );
    }

    await checkStatus('PENDING_REVIEW', 'Review & decide', const [
      JobAction(code: 'REVIEW'),
      JobAction(code: 'CANCEL', dangerous: true),
    ]);
    await checkStatus('APPROVED', 'Publish', const [
      JobAction(code: 'PUBLISH'),
    ]);
    await checkStatus('PUBLISHED', 'Customer link', const [
      JobAction(code: 'PUBLIC_LINK'),
    ]);
    await checkStatus('REJECTED', 'Reopen', const [
      JobAction(code: 'REOPEN', labelKey: 'actionReopen'),
    ]);
  });

  testWidgets('not-scored state shows Not scored yet when scorePreview is null', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(
        review: const JobReview(
          jobId: 'job-1',
          status: 'PENDING_REVIEW',
          itemsAssessed: 3,
          itemsTotal: 12,
          scorePreview: null,
          gradePreview: null,
          safetyCapPreview: null,
          findings: <ReviewFinding>[],
        ),
      ),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );

    expect(find.byKey(const Key('record-not-scored')), findsOneWidget);
    expect(find.text('Not scored yet'), findsOneWidget);
  });

  testWidgets('findings row opens ReviewFindingDetails and submissions render', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(
        submissions: [
          SubmissionRevision(
            revision: 2,
            hash: 'a1b2c3d4e5f6',
            submittedAt: DateTime.now()
                .toUtc()
                .subtract(const Duration(minutes: 10))
                .toIso8601String(),
            score: 84,
            grade: 'B',
            findings: const [],
          ),
        ],
      ),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );

    expect(find.text('84/100'), findsOneWidget);
    expect(find.text('\u20661\u2069 photo'), findsOneWidget);
    expect(find.text('Revision \u20662\u2069'), findsOneWidget);
    expect(find.textContaining('\u2066a1b2c3d4\u2069'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('record-finding-BRAKE_PAD_FRONT')),
    );
    await tester.tap(find.byKey(const Key('record-finding-BRAKE_PAD_FRONT')));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewFindingDetails), findsOneWidget);
  });

  testWidgets('timeline load more loads page 1 when 20 events returned', (
    tester,
  ) async {
    final page0 = List<JobHistoryEvent>.generate(
      20,
      (i) => JobHistoryEvent(
        fromStatus: 'ASSIGNED',
        toStatus: 'IN_PROGRESS',
        actorName: 'Event $i',
        occurredAt: DateTime.now().toUtc().toIso8601String(),
        reason: null,
      ),
    );
    final page1 = [
      JobHistoryEvent(
        fromStatus: 'IN_PROGRESS',
        toStatus: 'PENDING_REVIEW',
        actorName: 'Second Page Actor',
        occurredAt: DateTime.now().toUtc().toIso8601String(),
        reason: null,
      ),
    ];

    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(historyPage0: page0, historyPage1: page1),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );

    final loadMore = find.byKey(const Key('record-timeline-load-more'));
    await tester.scrollUntilVisible(
      loadMore,
      300,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    expect(loadMore, findsOneWidget);
    await tester.tap(loadMore);
    await tester.pumpAndSettle();

    expect(find.textContaining('Second Page Actor'), findsOneWidget);
  });

  testWidgets('rejected banner, error retry, and not-found render cleanly', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(
        job: _jobWithStatus('REJECTED', cancelReason: 'Missing photos'),
      ),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );
    expect(find.byKey(const Key('record-status-banner')), findsOneWidget);
    expect(find.textContaining('Missing photos'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(
        jobOverride: cleanJobProvider('job-1').overrideWith(
          (ref) => Future<CleanJob>.error(
            const AppFailure(
              code: 'JOB_NOT_FOUND',
              messageKey: 'jobsNotFound',
              statusCode: 404,
            ),
          ),
        ),
      ),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );
    expect(find.text('This job no longer exists.'), findsOneWidget);
    expect(find.byKey(const Key('record-not-found-back')), findsOneWidget);

    var fail = true;
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(
        jobOverride: cleanJobProvider('job-1').overrideWith((ref) async {
          if (fail) throw Exception('offline');
          return _jobWithStatus('PENDING_REVIEW');
        }),
      ),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );
    expect(find.text('Could not load job.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('record-back')), findsOneWidget);
  });

  test('WorkshopSection.fromLocation highlights Jobs on record and null on notifications', () {
    expect(WorkshopSection.fromLocation('/workshop/jobs/job-1'), WorkshopSection.jobs);
    expect(WorkshopSection.fromLocation('/workshop/notifications'), isNull);
  });

  testWidgets('vertical stepper renders 7 rows at 1440 without clipping', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1440, 960),
      messages: _messages,
      overrides: _recordOverrides(),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );

    const codes = [
      'DRAFT',
      'SCHEDULED',
      'ASSIGNED',
      'IN_PROGRESS',
      'PENDING_REVIEW',
      'APPROVED',
      'PUBLISHED',
    ];
    for (final code in codes) {
      final step = find.byKey(Key('record-step-$code'));
      expect(step, findsOneWidget);
      expect(tester.getSize(step).height, greaterThan(0));
    }
  });

  testWidgets(
    'phone shows main before identity, compact Step 5 of 7 strip, and opens status sheet',
    (tester) async {
      await pumpShot(
        tester,
        size: const Size(390, 844),
        messages: _messages,
        overrides: _recordOverrides(),
        child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
      );

      final mainTop = tester.getTopLeft(find.byKey(const Key('record-main-column'))).dy;
      final idTop = tester.getTopLeft(find.byKey(const Key('record-identity-card'))).dy;
      expect(mainTop, lessThan(idTop));

      final strip = find.byKey(const Key('record-status-strip'));
      await tester.scrollUntilVisible(
        strip,
        300,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Step \u20665\u2069 of \u20667\u2069 · Pending review'),
        findsOneWidget,
      );
      await tester.tap(strip);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('record-step-PENDING_REVIEW')), findsOneWidget);
      expect(find.byKey(const Key('record-step-PUBLISHED')), findsOneWidget);
    },
  );

  testWidgets('submissions shows 5 then all revisions with Show all toggle', (
    tester,
  ) async {
    final subs = List<SubmissionRevision>.generate(
      7,
      (i) => SubmissionRevision(
        revision: i + 1,
        hash: 'hash000${i + 1}',
        submittedAt: DateTime.now().toUtc().toIso8601String(),
        score: 80 + i,
        grade: 'B',
        findings: const [],
      ),
    );

    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(submissions: subs),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );

    expect(find.text('Revision \u20661\u2069'), findsOneWidget);
    expect(find.text('Revision \u20666\u2069'), findsNothing);

    final showAll = find.byKey(const Key('record-submissions-show-all'));
    expect(showAll, findsOneWidget);
    await tester.scrollUntilVisible(
      showAll,
      300,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(showAll);
    await tester.pumpAndSettle();

    expect(find.text('Revision \u20666\u2069'), findsOneWidget);
    expect(find.text('Revision \u20667\u2069'), findsOneWidget);
  });

  testWidgets('timeline arrow mirrors in RTL', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      locale: const Locale('ar'),
      messages: _messages,
      overrides: _recordOverrides(
        historyPage0: [
          JobHistoryEvent(
            fromStatus: 'IN_PROGRESS',
            toStatus: 'PENDING_REVIEW',
            actorName: 'Tariq',
            occurredAt: DateTime.now().toUtc().toIso8601String(),
            reason: null,
          ),
        ],
      ),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );

    final arrowFinder = find.byIcon(Icons.arrow_forward).last;
    final icon = tester.widget<Icon>(arrowFinder);
    expect(icon.size, 14);
    expect(icon.icon!.matchTextDirection, isTrue);
    expect(
      Directionality.of(tester.element(arrowFinder)),
      TextDirection.rtl,
    );
  });

  testWidgets('identity card shows creation source and creator', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _messages,
      overrides: _recordOverrides(
        job: _jobWithStatus(
          'PENDING_REVIEW',
        ).copyWith(source: 'TECHNICIAN', createdByName: 'Tariq Haddad'),
      ),
      child: const Scaffold(body: JobRecordPage(jobId: 'job-1')),
    );

    expect(find.text('Source'), findsOneWidget);
    expect(find.text('Technician · Tariq Haddad'), findsOneWidget);
  });
}
