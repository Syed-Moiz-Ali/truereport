import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/jobs/review/job_review_page.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

class _RecordingReviewApi implements AdminApi {
  _RecordingReviewApi({
    this.approveCompleter,
    this.errorToThrow,
  });

  final Completer<CleanJob>? approveCompleter;
  final Object? errorToThrow;

  int approveCalls = 0;
  int? lastApproveVersion;
  String? lastApproveReason;

  int rejectCalls = 0;
  int? lastRejectVersion;
  String? lastRejectReason;
  Map<String, String>? lastRejectComments;

  int consentCalls = 0;
  bool? lastConsentGranted;
  int? lastConsentVersion;

  @override
  Future<CleanJob> approveJob(
    String jobId, {
    String? reason,
    String? safetyCapReason,
    int? version,
  }) async {
    approveCalls++;
    lastApproveVersion = version;
    lastApproveReason = reason;
    if (errorToThrow != null) throw errorToThrow!;
    if (approveCompleter != null) return approveCompleter!.future;
    return fixturePendingJobs.items.first.copyWith(status: 'APPROVED');
  }

  @override
  Future<CleanJob> rejectJob(
    String jobId,
    String reason, {
    int? version,
    Map<String, String> itemComments = const <String, String>{},
  }) async {
    rejectCalls++;
    lastRejectVersion = version;
    lastRejectReason = reason;
    lastRejectComments = Map<String, String>.from(itemComments);
    if (errorToThrow != null) throw errorToThrow!;
    return fixturePendingJobs.items.first.copyWith(
      status: 'REJECTED',
      cancelReason: reason,
    );
  }

  @override
  Future<CleanJob> updateJobConsent(
    String jobId, {
    required bool consentGranted,
    int? version,
    String? reason,
  }) async {
    consentCalls++;
    lastConsentGranted = consentGranted;
    lastConsentVersion = version;
    if (errorToThrow != null) throw errorToThrow!;
    return fixturePendingJobs.items.first.copyWith(
      consentGranted: consentGranted,
    );
  }

  @override
  Future<List<int>> reviewEvidenceBytes(
    String jobId,
    String evidenceId,
  ) async => const <int>[37, 80, 68, 70];

  int visibilityCalls = 0;
  String? lastVisibilityEvidence;
  bool? lastCustomerVisible;

  @override
  Future<void> setEvidenceCustomerVisibility(
    String jobId,
    String evidenceId, {
    required bool customerVisible,
  }) async {
    visibilityCalls++;
    lastVisibilityEvidence = evidenceId;
    lastCustomerVisible = customerVisible;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

const Map<String, String> _messages = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'commonBack': 'Back',
  'cancel': 'Cancel',
  'commonLoadFailed': 'Could not load job.',
  'commonNotAvailable': '—',
  'retryAction': 'Retry',
  'refresh': 'Refresh',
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
  'jobsReviewTitle': 'Review',
  'jobsReviewApprove': 'Approve',
  'jobsReviewReject': 'Reject',
  'jobsReviewReasonRequired': 'A rejection reason is required.',
  'jobsReviewApproveBody':
      'Approving moves this job to Approved so it can be published to the customer.',
  'jobsReviewNoOutcomes':
      'No review decisions are available for this job right now.',
  'jobsReviewComment': 'Comment',
  'jobsApproveReasonOptional': 'Approval reason (optional)',
  'jobsRejectReason': 'Rejection reason',
  'jobsRejectHint':
      'Record a reason and item feedback. An administrator can reopen this job for corrections.',
  'jobsItemChanges': 'Add item feedback',
  'reviewAndFinalize': 'Review & finalize',
  'jobsNotScored': 'Not scored yet',
  'jobsNotEditable': 'This job cannot be edited in its current status.',
  'jobsNoVersion': 'Reload this job before submitting a decision.',
  'jobsConflictReload': 'This job was updated elsewhere. Reload to continue.',
  'jobsApproved': 'Job approved.',
  'jobsRejected': 'Job rejected.',
  'jobsSafetyCapPreview': 'Safety cap preview',
  'consentPublicLink': 'Customer consent for public link',
  'consentGranted': 'Granted',
  'consentNotGranted': 'Public-link consent is not recorded.',
  'jobsConsentGrant': 'Record consent',
  'consentRecorded': 'Consent recorded.',
  'findings': 'Findings',
  'jobsNoFindings': 'No findings',
  'jobsHistory': 'Timeline',
  'unassigned': 'Unassigned',
  'reportVersionLabel': 'Report version',
  'jobsPublicationStatus': 'Publication',
  'jobsVin': 'VIN',
  'jobsOdometer': 'Odometer',
  'jobsCustomer': 'Customer',
  'jobsTechnician': 'Technician',
  'scheduledAt': 'Scheduled',
  'jobsFieldPreferredLanguage': 'Preferred language',
  'statusPendingReview': 'Pending review',
  'statusApproved': 'Approved',
  'statusRejected': 'Rejected',
  'statusDraft': 'Draft',
  'statusScheduled': 'Scheduled',
  'statusAssigned': 'Assigned',
  'statusInProgress': 'In progress',
  'statusPublished': 'Published',
  'statusCancelled': 'Cancelled',
  'findingPass': 'Pass',
  'findingFail': 'Fail',
  'technicianPhoto': 'Photo',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'jobsShare': 'Share',
};

const JobReview _defaultReview = JobReview(
  jobId: 'job-1',
  status: 'PENDING_REVIEW',
  itemsAssessed: 10,
  itemsTotal: 12,
  scorePreview: 84,
  gradePreview: 'B',
  safetyCapPreview: 'Front brake pads require replacement',
  findings: <ReviewFinding>[
    ReviewFinding(
      itemVersionId: 'iv-1',
      stableCode: 'BRAKE_PAD_FRONT',
      label: 'Front brake pads',
      resultCode: 'FAIL',
      score: 40,
      evidencePhotos: <dynamic>[
        <String, dynamic>{'id': 'ev-photo-1', 'type': 'PHOTO'},
      ],
      evidenceVideos: <dynamic>[],
      signaturePresent: true,
      completedAt: '2026-12-08T09:30:00Z',
      issueValues: <String, dynamic>{'location': 'Front Left'},
    ),
  ],
  allowedActions: <JobAction>[
    JobAction(code: 'APPROVE', tone: 'success'),
    JobAction(code: 'REJECT', tone: 'danger', dangerous: true),
  ],
);

List<Override> _reviewOverrides({
  CleanJob? job,
  CleanJob Function()? jobBuilder,
  JobReview review = _defaultReview,
  AdminApi? api,
}) {
  return <Override>[
    ...workshopOverrides(),
    if (api != null) adminApiProvider.overrideWithValue(api),
    cleanJobProvider.overrideWith(
      (ref, id) async => jobBuilder != null ? jobBuilder() : job!,
    ),
    jobReviewProvider.overrideWith((ref, id) async => review),
    jobAssignmentsProvider.overrideWith((ref, id) async => const []),
    jobSubmissionsProvider.overrideWith((ref, id) async => const []),
    jobDocumentsProvider.overrideWith((ref, id) async => const []),
    statusesProvider.overrideWith((ref, code) async {
      if (code == 'finding_result') {
        return const <ReferenceRecord>[
          ReferenceRecord(
            code: 'PASS',
            labelKey: 'findingPass',
            tone: 'success',
            order: 1,
          ),
          ReferenceRecord(
            code: 'FAIL',
            labelKey: 'findingFail',
            tone: 'danger',
            order: 2,
          ),
        ];
      }
      return fixtureJobStatuses;
    }),
  ];
}

void main() {
  testWidgets(
    'approve sends job version even without consent and navigates to record',
    (tester) async {
      final api = _RecordingReviewApi();
      var currentJob = fixturePendingJobs.items.first.copyWith(
        consentGranted: false,
        version: 4,
      );

      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: _reviewOverrides(
          jobBuilder: () => currentJob,
          api: api,
        ),
      );
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = container.read(adminRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: UiStringsScope(
            strings: UiStrings.fromMessages(_messages),
            child: MaterialApp.router(
              theme: wsTheme(),
              routerConfig: router,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
            ),
          ),
        ),
      );
      router.go('/workshop/jobs/job-1/review');
      await tester.pumpAndSettle();

      // Consent banner is shown, but Approve still proceeds.
      expect(find.byKey(const Key('jobs-consent-bar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('jobs-approve-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('review-approve-note-field')),
        'Looks good',
      );
      currentJob = currentJob.copyWith(status: 'APPROVED');
      await tester.tap(find.byKey(const Key('review-sheet-approve-confirm')));
      await tester.pumpAndSettle();

      expect(api.approveCalls, 1);
      expect(api.lastApproveVersion, 4);
      expect(api.lastApproveReason, 'Looks good');
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshop/jobs/job-1',
      );
    },
  );

  testWidgets(
    'reject from sheet requires reason, sends item comments on desktop (1440), and leaves record rejected',
    (tester) async {
      final api = _RecordingReviewApi();
      var currentJob = fixturePendingJobs.items.first.copyWith(version: 4);

      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: _reviewOverrides(
          jobBuilder: () => currentJob,
          api: api,
        ),
      );
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = container.read(adminRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: UiStringsScope(
            strings: UiStrings.fromMessages(_messages),
            child: MaterialApp.router(
              theme: wsTheme(),
              routerConfig: router,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
            ),
          ),
        ),
      );
      router.go('/workshop/jobs/job-1/review');
      await tester.pumpAndSettle();

      // No reject inputs remain on the main screen or the side decision card.
      expect(find.byKey(const Key('jobs-approve-reason')), findsNothing);
      expect(
        find.byKey(const Key('review-comment-BRAKE_PAD_FRONT')),
        findsNothing,
      );

      // Header reject uses dangerTonal and only one filled primary exists.
      final headerReject = tester.widget<WsButton>(
        find.byKey(const Key('jobs-reject-button')),
      );
      expect(headerReject.variant, WsButtonVariant.dangerTonal);
      expect(
        tester.widgetList<WsButton>(
          find.byWidgetPredicate(
            (w) => w is WsButton && w.variant == WsButtonVariant.primary,
          ),
        ),
        hasLength(1),
      );

      // Safety-cap banner starts with label, and decision card shows both outcomes + consent.
      expect(
        find.text('Safety cap preview: Front brake pads require replacement'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('review-outcome-pill-approve')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('review-outcome-pill-reject')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('review-decision-consent-pill')),
        findsOneWidget,
      );

      // Open reject sheet.
      await tester.tap(find.byKey(const Key('jobs-reject-button')));
      await tester.pumpAndSettle();

      // Empty submit shows inline validation, no API call.
      await tester.tap(find.byKey(const Key('review-sheet-reject-submit')));
      await tester.pumpAndSettle();
      expect(api.rejectCalls, 0);
      expect(find.text('A rejection reason is required.'), findsOneWidget);

      // Toggle item feedback and enter comment + reason.
      await tester.tap(find.byKey(const Key('review-sheet-feedback-toggle')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('review-sheet-comment-BRAKE_PAD_FRONT')),
        'Retake brake pad photo',
      );
      await tester.enterText(
        find.byKey(const Key('review-sheet-reason-field')),
        'Blurry evidence',
      );
      currentJob = currentJob.copyWith(
        status: 'REJECTED',
        cancelReason: 'Blurry evidence',
      );
      await tester.tap(find.byKey(const Key('review-sheet-reject-submit')));
      await tester.pumpAndSettle();

      expect(api.rejectCalls, 1);
      expect(api.lastRejectVersion, 4);
      expect(api.lastRejectReason, 'Blurry evidence');
      expect(api.lastRejectComments, {'BRAKE_PAD_FRONT': 'Retake brake pad photo'});
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshop/jobs/job-1',
      );
      expect(find.byKey(const Key('record-status-banner')), findsOneWidget);
      expect(find.textContaining('Blurry evidence'), findsOneWidget);
    },
  );

  testWidgets(
    'reject from sheet sends item comments on phone (390)',
    (tester) async {
      final api = _RecordingReviewApi();
      await pumpShot(
        tester,
        size: const Size(390, 844),
        overrides: _reviewOverrides(
          job: fixturePendingJobs.items.first.copyWith(version: 4),
          api: api,
        ),
        messages: _messages,
        child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
      );

      expect(find.byKey(const Key('jobs-approve-reason')), findsNothing);
      await tester.tap(find.byKey(const Key('jobs-reject-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('review-sheet-feedback-toggle')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('review-sheet-comment-BRAKE_PAD_FRONT')),
        'Phone pad note',
      );
      await tester.enterText(
        find.byKey(const Key('review-sheet-reason-field')),
        'Missing pad thickness',
      );
      await tester.tap(find.byKey(const Key('review-sheet-reject-submit')));
      await tester.pumpAndSettle();

      expect(api.rejectCalls, 1);
      expect(api.lastRejectVersion, 4);
      expect(api.lastRejectReason, 'Missing pad thickness');
      expect(api.lastRejectComments, {'BRAKE_PAD_FRONT': 'Phone pad note'});
    },
  );

  testWidgets('409 conflict shows conflict copy and reload action', (
    tester,
  ) async {
    final api = _RecordingReviewApi(
      errorToThrow: const AppFailure(
        code: 'JOB_VERSION_CONFLICT',
        messageKey: 'jobsConflictReload',
        statusCode: 409,
      ),
    );
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(
        job: fixturePendingJobs.items.first,
        api: api,
      ),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    await tester.tap(find.byKey(const Key('jobs-approve-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-sheet-approve-confirm')));
    await tester.pumpAndSettle();

    expect(api.approveCalls, 1);
    expect(find.byKey(const Key('review-error-banner')), findsOneWidget);
    expect(
      find.text('This job was updated elsewhere. Reload to continue.'),
      findsOneWidget,
    );
    expect(find.text('Refresh'), findsOneWidget);
  });

  testWidgets('consent action calls updateJobConsent with job version', (
    tester,
  ) async {
    final api = _RecordingReviewApi();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(
        job: fixturePendingJobs.items.first.copyWith(
          consentGranted: false,
          version: 7,
        ),
        api: api,
      ),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    await tester.tap(find.text('Record consent'));
    await tester.pumpAndSettle();

    expect(api.consentCalls, 1);
    expect(api.lastConsentGranted, true);
    expect(api.lastConsentVersion, 7);
    expect(find.text('Consent recorded.'), findsOneWidget);
  });

  testWidgets('read-only when not pending or when version is missing', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'APPROVED'),
        review: const JobReview(
          jobId: 'job-1',
          status: 'APPROVED',
          itemsAssessed: 10,
          itemsTotal: 12,
          scorePreview: 84,
          gradePreview: 'B',
          safetyCapPreview: null,
          findings: [],
          allowedActions: [],
        ),
      ),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    expect(find.byKey(const Key('review-read-only-banner')), findsOneWidget);
    expect(find.byKey(const Key('review-side-readonly')), findsOneWidget);
    expect(find.byKey(const Key('jobs-approve-button')), findsNothing);
    expect(find.byKey(const Key('jobs-reject-button')), findsNothing);
  });

  testWidgets('missing version shows no-version banner and reload', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(
        job: CleanJob.fromJson(<String, dynamic>{
          'id': 'job-1',
          'reference': 'TR-2026-0412',
          'status': 'PENDING_REVIEW',
          'customerName': 'Khalid Al Ameri',
          'vehicleMake': 'Toyota',
          'vehicleModel': 'Land Cruiser',
          'consentGranted': true,
          'version': null,
        }),
      ),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    expect(find.byKey(const Key('review-no-version-banner')), findsOneWidget);
  });

  testWidgets('only served outcomes render', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(
        job: fixturePendingJobs.items.first,
        review: const JobReview(
          jobId: 'job-1',
          status: 'PENDING_REVIEW',
          itemsAssessed: 10,
          itemsTotal: 12,
          scorePreview: 84,
          gradePreview: 'B',
          safetyCapPreview: null,
          findings: [],
          allowedActions: <JobAction>[JobAction(code: 'APPROVE')],
        ),
      ),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    expect(find.byKey(const Key('jobs-approve-button')), findsOneWidget);
    expect(find.byKey(const Key('jobs-reject-button')), findsNothing);
  });

  testWidgets('busy disables both actions and has only one primary button', (
    tester,
  ) async {
    final completer = Completer<CleanJob>();
    final api = _RecordingReviewApi(approveCompleter: completer);

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(
        job: fixturePendingJobs.items.first,
        api: api,
      ),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    final primaryButtons = tester.widgetList<WsButton>(
      find.byType(WsButton).evaluate().where((e) {
        final w = e.widget;
        return w is WsButton && w.variant == WsButtonVariant.primary;
      }).map((e) => find.byWidget(e.widget)).fold<Finder>(
        find.byWidgetPredicate(
          (w) => w is WsButton && w.variant == WsButtonVariant.primary,
        ),
        (prev, _) => prev,
      ),
    );
    expect(primaryButtons.length, 1);

    await tester.tap(find.byKey(const Key('jobs-approve-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-sheet-approve-confirm')));
    await tester.pump();

    final approveBtn = tester.widget<WsButton>(
      find.byKey(const Key('jobs-approve-button')),
    );
    final rejectBtn = tester.widget<WsButton>(
      find.byKey(const Key('jobs-reject-button')),
    );
    expect(approveBtn.loading, isTrue);
    expect(approveBtn.onPressed, isNull);
    expect(rejectBtn.onPressed, isNull);

    completer.complete(
      fixturePendingJobs.items.first.copyWith(status: 'APPROVED'),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('DOCUMENT evidence renders, shares, and opens the document dialog', (
    tester,
  ) async {
    final api = _RecordingReviewApi();
    const review = JobReview(
      jobId: 'job-1',
      status: 'PENDING_REVIEW',
      itemsAssessed: 10,
      itemsTotal: 12,
      scorePreview: 84,
      gradePreview: 'B',
      safetyCapPreview: null,
      findings: <ReviewFinding>[
        ReviewFinding(
          itemVersionId: 'iv-1',
          stableCode: 'BRAKE_PAD_FRONT',
          label: 'Front brake pads',
          resultCode: 'FAIL',
          score: 40,
          evidencePhotos: <dynamic>[],
          evidenceVideos: <dynamic>[],
          evidenceDocuments: <dynamic>[
            <String, dynamic>{
              'id': 'ev-doc-1234',
              'type': 'DOCUMENT',
              'mime': 'application/pdf',
            },
          ],
          signaturePresent: true,
          completedAt: '2026-12-08T09:30:00Z',
          issueValues: <String, dynamic>{},
        ),
      ],
    );
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(
        job: fixturePendingJobs.items.first,
        review: review,
        api: api,
      ),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    expect(find.text('Documents'), findsWidgets);

    await tester.tap(find.byKey(const Key('review-finding-BRAKE_PAD_FRONT')));
    await tester.pumpAndSettle();

    // R2-02: documents start hidden and the toggle sends the share request.
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    await tester.tap(find.byKey(const Key('evidence-share-ev-doc-1234')));
    await tester.pumpAndSettle();
    expect(api.visibilityCalls, 1);
    expect(api.lastVisibilityEvidence, 'ev-doc-1234');
    expect(api.lastCustomerVisible, isTrue);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

    await tester.tap(find.textContaining('ev-doc-1'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.description_outlined), findsWidgets);
    expect(find.textContaining('application/pdf'), findsOneWidget);
  });

  testWidgets('findings open ReviewFindingDetails sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reviewOverrides(job: fixturePendingJobs.items.first),
      messages: _messages,
      child: const Scaffold(body: JobReviewPage(jobId: 'job-1')),
    );

    await tester.tap(find.byKey(const Key('review-finding-BRAKE_PAD_FRONT')));
    await tester.pumpAndSettle();

    expect(find.byType(ReviewFindingDetails), findsOneWidget);
  });

  testWidgets(
    'route tests: record -> review -> back, cold load, and refresh',
    (tester) async {
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: _reviewOverrides(job: fixturePendingJobs.items.first),
      );
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = container.read(adminRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: UiStringsScope(
            strings: UiStrings.fromMessages(_messages),
            child: MaterialApp.router(
              theme: wsTheme(),
              routerConfig: router,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
            ),
          ),
        ),
      );

      // Cold load of review URL.
      router.go('/workshop/jobs/job-1/review');
      await tester.pumpAndSettle();
      expect(find.byType(JobReviewPage), findsOneWidget);

      // Refresh keeps review URL.
      router.refresh();
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshop/jobs/job-1/review',
      );
      expect(find.byType(JobReviewPage), findsOneWidget);

      // Back returns to record.
      await tester.tap(find.byKey(const Key('review-back')));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshop/jobs/job-1',
      );

      // Record primary "Review & decide" goes to review.
      await tester.tap(find.byKey(const Key('record-primary-action')));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshop/jobs/job-1/review',
      );
    },
  );
}
