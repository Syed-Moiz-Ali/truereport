import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/jobs/publish/job_publish_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

final Uint8List _qrFixtureBytes = File(
  'test/support/fixtures/qr_abc123.png',
).readAsBytesSync();

class _RecordingPublishApi implements AdminApi {
  int publishCalls = 0;
  bool? lastPdfDownloadEnabled;
  int rotateCalls = 0;
  int revokeCalls = 0;
  String? lastRevokeReason;
  int unpublishCalls = 0;
  String? lastUnpublishReason;
  int setPdfCalls = 0;
  bool? lastSetPdfEnabled;
  int retryDocCalls = 0;
  String? lastRetryDocType;

  @override
  Future<PublicLink> publishJob(
    String jobId, {
    bool? pdfDownloadEnabled,
  }) async {
    publishCalls++;
    lastPdfDownloadEnabled = pdfDownloadEnabled;
    return _activeLink;
  }

  @override
  Future<PublicLink> rotateJobToken(String jobId) async {
    rotateCalls++;
    return _activeLink.copyWith(token: 'rotated123');
  }

  @override
  Future<PublicLink> revokeJob(String jobId, String reason) async {
    revokeCalls++;
    lastRevokeReason = reason;
    return _activeLink.copyWith(
      status: 'REVOKED',
      revocationReason: reason,
    );
  }

  @override
  Future<PublicLink> unpublishJob(String jobId, String reason) async {
    unpublishCalls++;
    lastUnpublishReason = reason;
    return _activeLink.copyWith(status: 'UNPUBLISHED');
  }

  @override
  Future<ReportLinkResult> setPdfDownload(String jobId, bool enabled) async {
    setPdfCalls++;
    lastSetPdfEnabled = enabled;
    return ReportLinkResult(
      state: 'ACTIVE',
      publicUrl: 'https://truereport.app/r/abc123',
      pdfDownloadEnabled: enabled,
    );
  }

  @override
  Future<List<JobDocument>> retryJobDocument(String jobId, String type) async {
    retryDocCalls++;
    lastRetryDocType = type;
    return const <JobDocument>[];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

const PublicLink _activeLink = PublicLink(
  jobId: 'job-1',
  status: 'ACTIVE',
  publicUrl: 'https://truereport.app/r/abc123',
  token: 'abc123',
  qrUrl: 'https://truereport.app/qr/abc123',
  pdfDownloadEnabled: true,
  activatedAt: '2026-12-08T10:00:00Z',
  revokedAt: null,
  revocationReason: null,
);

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
  'commonYes': 'Yes',
  'commonNo': 'No',
  'commonNotAvailable': '—',
  'commonReasonRequired': 'A reason is required.',
  'retryAction': 'Retry',
  'refresh': 'Refresh',
  'checklist': 'Checklist',
  'status': 'Status',
  'pdfDownload': 'PDF download',
  'reportTitle': 'Report',
  'reportVersionLabel': 'Report version',
  'jobsPublicationStatus': 'Publication',
  'jobsPublishTitle': 'Publish',
  'jobsPublishReady': 'Ready to publish',
  'jobsPublishBlocked': 'Publish is blocked until all checks pass:',
  'jobsPublishCopyLink': 'Copy link',
  'jobsPublishOpenQr': 'View QR code',
  'jobsPublishDocuments': 'Documents',
  'jobsPublishRetryDocument': 'Retry',
  'jobsPublishOpenReport': 'Open report',
  'jobsPublishScanHint': 'Scan to open the customer report',
  'jobsQrUnavailable': 'QR unavailable',
  'jobsReportStatusReady': 'Ready',
  'jobsReportStatusPending': 'Generating',
  'jobsReportStatusFailed': 'Failed',
  'pubActive': 'Active',
  'pubRevoked': 'Revoked',
  'jobsChecklistNotReady': 'Not ready',
  'jobsPublicLinkTitle': 'Public link',
  'jobsQrTitle': 'QR code',
  'jobsRotateToken': 'Rotate token',
  'jobsUnpublish': 'Unpublish',
  'jobsUnpublishReason': 'Unpublish reason',
  'jobsRevoke': 'Revoke',
  'jobsRevokeReason': 'Revocation reason',
  'jobsRevocationReason': 'Revocation reason',
  'jobsRevokedAt': 'Revoked',
  'jobsDocumentsEmpty': 'No documents yet',
  'jobsDocsGeneratedAfterPublish': 'Documents generate after publish.',
  'jobsPublished': 'Job published.',
  'jobsTokenRotated': 'Token rotated.',
  'jobsLinkUnpublished': 'Link unpublished.',
  'linkRevoked': 'Link revoked.',
  'linkCopied': 'Link copied.',
  'copyLink': 'Copy link',
  'jobsDocumentRetried': 'Document queued for retry.',
  'consentGranted': 'Granted',
  'consentNotGranted': 'Public-link consent is not recorded.',
  'jobsConsentGrant': 'Record consent',
  'jobsNotEditable': 'This job cannot be edited in its current status.',
  'jobsRecordAssessed': '{assessed} / {total} assessed',
  'jobsRecordScore': '{score}/100',
  'jobsRecordPublish': 'Publish',
  'jobsRecordCustomerLink': 'Customer link',
  'jobsRecordBackToJobs': 'Back to jobs',
  'jobsRecordReportAndLink': 'Report & link',
  'jobsRecordOpenReport': 'Open report',
  'jobsRecordDocuments': 'Documents',
  'jobsReviewStatus': 'Review',
  'jobsNoFindings': 'No findings',
  'findings': 'Findings',
  'jobsHistory': 'Timeline',
  'jobsRecordSubmissions': 'Submissions',
  'jobsVin': 'VIN',
  'jobsOdometer': 'Odometer',
  'jobsCustomer': 'Customer',
  'jobsTechnician': 'Technician',
  'scheduledAt': 'Scheduled',
  'jobsFieldPreferredLanguage': 'Preferred language',
  'unassigned': 'Unassigned',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'statusApproved': 'Approved',
  'statusPublished': 'Published',
  'statusPendingReview': 'Pending review',
};

PublishChecklist _checklist({required bool ready, bool consentGranted = true}) {
  return PublishChecklist(
    jobId: 'job-1',
    ready: ready,
    items: <ChecklistEntry>[
      ChecklistEntry(
        code: 'CONSENT_GRANTED',
        passed: consentGranted,
        messageEn: 'Customer consent recorded',
        messageAr: 'تم تسجيل موافقة العميل',
      ),
      ChecklistEntry(
        code: 'SIGNATURES',
        passed: ready,
        messageEn: 'Technician signature present',
        messageAr: 'توقيع الفني موجود',
      ),
    ],
    itemsAssessed: 10,
    itemsTotal: 12,
    score: 84,
    gradeCode: 'B',
    safetyCapApplied: false,
    safetyCapReason: null,
    consentGranted: consentGranted,
    signaturePresent: ready,
    documentsReady: ready,
    allowedActions: const <JobAction>[
      JobAction(code: 'PUBLISH', tone: 'success', requiresConsent: true),
    ],
  );
}

List<Override> _publishOverrides({
  required CleanJob job,
  required PublishChecklist checklist,
  PublicLink? link,
  List<JobDocument> docs = const <JobDocument>[],
  Future<List<int>> Function()? qrBuilder,
  AdminApi? api,
}) {
  return <Override>[
    ...workshopOverrides(),
    if (api != null) adminApiProvider.overrideWithValue(api),
    cleanJobProvider.overrideWith((ref, id) async => job),
    publishChecklistProvider.overrideWith((ref, id) async => checklist),
    publicLinkProvider.overrideWith(
      (ref, id) => link != null
          ? Future<PublicLink>.value(link)
          : Future<PublicLink>.error(
              const AppFailure(
                code: 'NOT_FOUND',
                messageKey: 'commonNotAvailable',
                statusCode: 404,
              ),
            ),
    ),
    jobQrProvider.overrideWith(
      (ref, id) => qrBuilder != null
          ? qrBuilder()
          : Future<List<int>>.value(_qrFixtureBytes),
    ),
    jobDocumentsProvider.overrideWith((ref, id) async => docs),
    jobAssignmentsProvider.overrideWith((ref, id) async => const []),
    jobSubmissionsProvider.overrideWith((ref, id) async => const []),
    reportProvider.overrideWith(
      (ref, id) async => const ReportAdmin(
        reportId: 'rep-1',
        jobId: 'job-1',
        reportNumber: 'RPT-001',
        version: 2,
        generationStatus: 'READY',
        generationError: null,
        attempts: 1,
        reportReady: true,
        pdfReady: true,
        pdfDownloadEnabled: true,
        linkState: 'ACTIVE',
        consentState: 'GRANTED',
        publicUrl: 'https://truereport.app/r/abc123',
        finalizedAt: '2026-12-08T10:00:00Z',
        snapshotHash: 'hash',
      ),
    ),
    workshopLanguagesProvider.overrideWith(
      (ref) async => const <WorkshopLanguage>[
        WorkshopLanguage(
          code: 'en',
          nativeName: 'English',
          direction: 'LTR',
          status: 'LIVE',
          active: true,
        ),
      ],
    ),
    statusesProvider.overrideWith((ref, code) async {
      if (code == 'publication') {
        return const <ReferenceRecord>[
          ReferenceRecord(
            code: 'ACTIVE',
            labelKey: 'pubActive',
            tone: 'success',
            order: 1,
          ),
          ReferenceRecord(
            code: 'REVOKED',
            labelKey: 'pubRevoked',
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
  testWidgets('not-ready blocks primary and lists failed checks', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _publishOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'APPROVED'),
        checklist: _checklist(ready: false, consentGranted: false),
      ),
      messages: _messages,
      child: const Scaffold(body: JobPublishPage(jobId: 'job-1')),
    );

    final publishBtn = tester.widget<WsButton>(
      find.byKey(const Key('jobs-publish-button')),
    );
    expect(publishBtn.onPressed, isNull);
    expect(find.byKey(const Key('publish-blocked-banner')), findsOneWidget);
    expect(find.textContaining('Technician signature present'), findsWidgets);
  });

  testWidgets('publish creates link and shows URL and QR', (tester) async {
    final api = _RecordingPublishApi();
    var currentJob = fixturePendingJobs.items.first.copyWith(status: 'APPROVED');
    PublicLink? currentLink;

    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: <Override>[
        ...workshopOverrides(),
        adminApiProvider.overrideWithValue(api),
        cleanJobProvider.overrideWith((ref, id) async => currentJob),
        publishChecklistProvider.overrideWith(
          (ref, id) async => _checklist(ready: true),
        ),
        publicLinkProvider.overrideWith(
          (ref, id) => currentLink != null
              ? Future<PublicLink>.value(currentLink)
              : Future<PublicLink>.error(
                  const AppFailure(
                    code: 'NOT_FOUND',
                    messageKey: 'commonNotAvailable',
                    statusCode: 404,
                  ),
                ),
        ),
        jobQrProvider.overrideWith((ref, id) async => _qrFixtureBytes),
        jobDocumentsProvider.overrideWith((ref, id) async => const []),
        reportProvider.overrideWith(
          (ref, id) async => const ReportAdmin(
            reportId: 'rep-1',
            jobId: 'job-1',
            reportNumber: 'RPT-001',
            version: 2,
            generationStatus: 'READY',
            generationError: null,
            attempts: 1,
            reportReady: true,
            pdfReady: true,
            pdfDownloadEnabled: true,
            linkState: 'ACTIVE',
            consentState: 'GRANTED',
            publicUrl: 'https://truereport.app/r/abc123',
            finalizedAt: '2026-12-08T10:00:00Z',
            snapshotHash: 'hash',
          ),
        ),
        statusesProvider.overrideWith((ref, code) async {
      if (code == 'publication') {
        return const <ReferenceRecord>[
          ReferenceRecord(
            code: 'ACTIVE',
            labelKey: 'pubActive',
            tone: 'success',
            order: 1,
          ),
          ReferenceRecord(
            code: 'REVOKED',
            labelKey: 'pubRevoked',
            tone: 'danger',
            order: 2,
          ),
        ];
      }
      return fixtureJobStatuses;
    }),
      ],
    );
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_messages),
          child: MaterialApp(
            theme: wsTheme(),
            home: const Scaffold(body: JobPublishPage(jobId: 'job-1')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    currentJob = currentJob.copyWith(status: 'PUBLISHED');
    currentLink = _activeLink;
    await tester.tap(find.byKey(const Key('jobs-publish-button')));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(api.publishCalls, 1);
    expect(api.lastPdfDownloadEnabled, isTrue);
    expect(find.text('https://truereport.app/r/abc123'), findsOneWidget);
    expect(find.byKey(const Key('publish-qr-preview')), findsOneWidget);
  });

  testWidgets(
    'copy, rotate, revoke, unpublish, and PDF switch call exact endpoints',
    (tester) async {
      final api = _RecordingPublishApi();
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: _publishOverrides(
          job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
          checklist: _checklist(ready: true),
          link: _activeLink,
          api: api,
        ),
        messages: _messages,
        child: const Scaffold(body: JobPublishPage(jobId: 'job-1')),
      );

      // Copy link
      await tester.tap(find.byKey(const Key('publish-copy-link-button')));
      await tester.pumpAndSettle();
      expect(copiedText, 'https://truereport.app/r/abc123');
      ScaffoldMessenger.of(
        tester.element(find.byType(JobPublishPage)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      // PDF switch
      await tester.ensureVisible(find.byKey(const Key('publish-link-pdf-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-link-pdf-switch')));
      await tester.pumpAndSettle();
      expect(api.setPdfCalls, 1);
      expect(api.lastSetPdfEnabled, isFalse);

      // Rotate
      await tester.ensureVisible(find.byKey(const Key('publish-rotate-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-rotate-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-rotate-confirm')));
      await tester.pumpAndSettle();
      expect(api.rotateCalls, 1);

      // Unpublish
      await tester.ensureVisible(find.byKey(const Key('publish-unpublish-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-unpublish-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('publish-unpublish-reason-field')),
        'Updating photos',
      );
      await tester.tap(find.byKey(const Key('publish-unpublish-submit')));
      await tester.pumpAndSettle();
      expect(api.unpublishCalls, 1);
      expect(api.lastUnpublishReason, 'Updating photos');

      // Revoke requires reason
      await tester.ensureVisible(find.byKey(const Key('publish-revoke-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-revoke-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-revoke-submit')));
      await tester.pumpAndSettle();
      expect(api.revokeCalls, 0);
      expect(find.text('A reason is required.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('publish-revoke-reason-field')),
        'Customer request',
      );
      await tester.tap(find.byKey(const Key('publish-revoke-submit')));
      await tester.pumpAndSettle();
      expect(api.revokeCalls, 1);
      expect(api.lastRevokeReason, 'Customer request');
    },
  );

  testWidgets('document retry and copy downloadUrl work', (tester) async {
    final api = _RecordingPublishApi();
    String? copiedUrl;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedUrl = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    const docs = <JobDocument>[
      JobDocument(
        id: 'doc-failed',
        documentTypeCode: 'REPORT_PDF',
        nameEn: 'Customer PDF',
        nameAr: 'PDF',
        language: 'en',
        status: 'FAILED',
        bytes: null,
        generatedAt: null,
        error: 'Renderer timeout',
        downloadUrl: null,
      ),
      JobDocument(
        id: 'doc-ready',
        documentTypeCode: 'SUMMARY_PDF',
        nameEn: 'Summary PDF',
        nameAr: 'ملخص',
        language: 'en',
        status: 'READY',
        bytes: 120400,
        generatedAt: '2026-12-08T10:01:00Z',
        error: null,
        downloadUrl: 'https://truereport.app/docs/summary.pdf',
      ),
    ];

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _publishOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        checklist: _checklist(ready: true),
        link: _activeLink,
        docs: docs,
        api: api,
      ),
      messages: _messages,
      child: const Scaffold(body: JobPublishPage(jobId: 'job-1')),
    );

    expect(find.text('Renderer timeout'), findsOneWidget);
    await tester.tap(find.byKey(const Key('jobs-retry-document-doc-failed')));
    await tester.pumpAndSettle();
    expect(api.retryDocCalls, 1);
    expect(api.lastRetryDocType, 'REPORT_PDF');

    await tester.tap(find.byKey(const Key('jobs-copy-document-doc-ready')));
    await tester.pumpAndSettle();
    expect(copiedUrl, 'https://truereport.app/docs/summary.pdf');
  });

  testWidgets('a single primary document renders one row', (tester) async {
    // R1-01: the server now returns one primary document per version; the list
    // must render it like any other row (no divider, no empty state).
    const docs = <JobDocument>[
      JobDocument(
        id: 'doc-primary',
        documentTypeCode: 'ELECTRICAL_DIAGNOSTICS',
        nameEn: 'Electrical Diagnostics Report',
        nameAr: 'تقرير التشخيص الكهربائي',
        language: 'en',
        status: 'READY',
        bytes: 120400,
        generatedAt: '2026-12-08T10:01:00Z',
        error: null,
        downloadUrl: 'https://truereport.app/docs/primary.pdf',
      ),
    ];

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _publishOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        checklist: _checklist(ready: true),
        link: _activeLink,
        docs: docs,
      ),
      messages: _messages,
      child: const Scaffold(body: JobPublishPage(jobId: 'job-1')),
    );

    expect(find.text('Electrical Diagnostics Report'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('publish-documents-surface')),
        matching: find.byType(WsRowTile),
      ),
      findsOneWidget,
      reason: 'one document row, no duplicate type rows',
    );
    expect(
      find.byKey(const Key('jobs-document-status-doc-primary')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('jobs-copy-document-doc-primary')),
      findsOneWidget,
    );
    expect(find.text('No documents yet'), findsNothing);
  });

  testWidgets('route tests: record -> publish -> back, cold load, refresh', (
    tester,
  ) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _publishOverrides(
        job: fixturePendingJobs.items.first.copyWith(
          status: 'APPROVED',
          allowedActions: const <JobAction>[
            JobAction(code: 'PUBLISH', tone: 'success'),
          ],
        ),
        checklist: _checklist(ready: true),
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

    // Cold load
    router.go('/workshop/jobs/job-1/publish');
    await tester.pumpAndSettle();
    expect(find.byType(JobPublishPage), findsOneWidget);

    // Refresh
    router.refresh();
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1/publish',
    );

    // Back to record
    await tester.tap(find.byKey(const Key('publish-back')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1',
    );

    // Record -> Publish
    await tester.tap(find.byKey(const Key('record-primary-action')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1/publish',
    );
  });

  testWidgets('QR placeholder on empty/broken bytes, retry invalidates, and report status is localized', (
    tester,
  ) async {
    var qrCalls = 0;
    List<int> nextQr = const <int>[];

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _publishOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        checklist: _checklist(ready: true),
        link: _activeLink,
        qrBuilder: () async {
          qrCalls++;
          return nextQr;
        },
      ),
      messages: _messages,
      child: const Scaffold(body: JobPublishPage(jobId: 'job-1')),
    );

    // Empty bytes -> placeholder, no preview, no caption/view button.
    expect(find.byKey(const Key('publish-qr-placeholder')), findsOneWidget);
    expect(find.byKey(const Key('publish-qr-preview')), findsNothing);
    expect(find.text('Scan to open the customer report'), findsNothing);
    expect(find.byKey(const Key('publish-open-qr-button')), findsNothing);

    // Report card uses localized Active / Ready labels, not raw codes.
    expect(find.text('ACTIVE'), findsNothing);
    expect(find.text('READY'), findsNothing);
    expect(find.text('Active'), findsWidgets);
    expect(find.text('Ready'), findsWidgets);

    // Retry with broken image bytes -> placeholder via errorBuilder, no preview.
    nextQr = const <int>[1, 2, 3, 4];
    await tester.tap(find.byKey(const Key('publish-qr-retry')));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(qrCalls, 2);
    expect(find.byKey(const Key('publish-qr-placeholder')), findsOneWidget);
    expect(find.byKey(const Key('publish-qr-preview')), findsNothing);

    // Retry with real QR bytes -> preview, caption, and View QR code button.
    nextQr = _qrFixtureBytes;
    await tester.tap(find.byKey(const Key('publish-qr-retry')));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(qrCalls, 3);
    expect(find.byKey(const Key('publish-qr-preview')), findsOneWidget);
    expect(find.byKey(const Key('publish-qr-placeholder')), findsNothing);
    expect(find.text('Scan to open the customer report'), findsOneWidget);
    expect(find.byKey(const Key('publish-open-qr-button')), findsOneWidget);
  });
}
