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
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:workshop_admin_app/src/features/reports/job_report_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

class _RecordingReportApi implements AdminApi {
  int pdfCalls = 0;
  int retryReportCalls = 0;
  String? lastRetryLanguage;
  int sendCalls = 0;
  String? lastSendChannel;
  String? lastSendLanguage;
  int retryDeliveryCalls = 0;
  String? lastRetryDeliveryId;
  int shareCalls = 0;
  String? lastShareEvidenceId;
  bool? lastShareVisible;
  int pdfToggleCalls = 0;
  bool? lastPdfToggle;

  @override
  Future<List<int>> reportPdf(String jobId) async {
    pdfCalls++;
    return const <int>[0x25, 0x50, 0x44, 0x46];
  }

  @override
  Future<ReportAdmin> retryReport(String jobId, {String? language}) async {
    retryReportCalls++;
    lastRetryLanguage = language;
    return _readyReport;
  }

  @override
  Future<ReportLinkResult> setPdfDownload(String jobId, bool enabled) async {
    pdfToggleCalls++;
    lastPdfToggle = enabled;
    return ReportLinkResult(
      state: 'ACTIVE',
      publicUrl: null,
      pdfDownloadEnabled: enabled,
    );
  }

  @override
  Future<void> setEvidenceCustomerVisibility(
    String jobId,
    String evidenceId, {
    required bool customerVisible,
  }) async {
    shareCalls++;
    lastShareEvidenceId = evidenceId;
    lastShareVisible = customerVisible;
  }

  @override
  Future<ReportDelivery> sendDelivery(
    String jobId, {
    required String channel,
    required String language,
    required String idempotencyKey,
  }) async {
    sendCalls++;
    lastSendChannel = channel;
    lastSendLanguage = language;
    return _failedDelivery;
  }

  @override
  Future<ReportDelivery> retryDelivery(
    String jobId,
    String deliveryId, {
    required String idempotencyKey,
  }) async {
    retryDeliveryCalls++;
    lastRetryDeliveryId = deliveryId;
    return _failedDelivery;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

const ReportAdmin _readyReport = ReportAdmin(
  reportId: 'rep-1',
  jobId: 'job-1',
  reportNumber: 'RPT-2026-0412',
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
  snapshotHash: '9f86d081884c7d659a2feaa0c55ad015',
  content: <String, dynamic>{
    'language': 'en',
    'score': 84,
    'gradeCode': 'B',
    'safetyCapApplied': true,
    'safetyCapReason': 'Brake pad thickness below 3mm',
    'verificationHash': '9f86d081884c7d659a2feaa0c55ad015',
    'coverage': <String, dynamic>{
      'completed': 44,
      'applicable': 48,
      'total': 50,
    },
    'summary': <String, dynamic>{
      'coveragePercent': 92,
      'findingsCount': 3,
      'safetyCriticalCount': 1,
      'passedCount': 41,
    },
    'vehicle': <String, dynamic>{
      'make': 'Toyota',
      'model': 'Land Cruiser',
      'year': 2022,
      'plate': 'DXB 48210',
      'vinMasked': 'JTMCY7AJ9N4******',
      'odometerValue': 48200,
      'odometerUnit': 'km',
    },
    'customer': <String, dynamic>{'name': 'Khalid Al Mansoor'},
    'technician': <String, dynamic>{'displayName': 'Tariq Hassan'},
    'workshop': <String, dynamic>{'name': 'Al Rashid Motors — Dubai'},
    'inspection': <String, dynamic>{'scope': 'Full 50-point pre-purchase'},
    'keyFindings': <Map<String, dynamic>>[
      <String, dynamic>{
        'jobItemId': 'item-1',
        'itemCode': 'BRK-01',
        'labelEn': 'Front brake pads',
        'labelAr': '╪¬┘è┘ä ╪º┘ä┘ü╪▒╪º┘à┘ä ╪º┘ä╪ú┘à╪º┘à┘è',
        'resultCode': 'DEFECT',
        'resultEn': 'Defect',
        'severityCode': 'SAFETY_CRITICAL',
        'severityEn': 'Safety critical',
        'note': '2.5mm remaining on front left',
        'evidenceCount': 1,
        'evidencePhotos': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'ev-photo-01', 'type': 'PHOTO'},
        ],
      },
      <String, dynamic>{
        'jobItemId': 'item-2',
        'itemCode': 'BAT-01',
        'labelEn': 'Battery health',
        'resultCode': 'ATTENTION',
        'resultEn': 'Attention',
        'severityCode': 'MODERATE',
        'severityEn': 'Moderate',
        'note': '12.1V resting voltage',
      },
    ],
    'categories': <Map<String, dynamic>>[
      <String, dynamic>{
        'labelEn': 'Brakes & Suspension',
        'labelAr': '╪º┘ä┘ü╪▒╪º┘à┘ä ┘ê╪º┘ä╪¬╪╣┘ä┘è┘é',
        'passedCount': 10,
        'attentionCount': 0,
        'defectCount': 1,
      },
      <String, dynamic>{
        'labelEn': 'Engine & Electrical',
        'passedCount': 16,
        'attentionCount': 1,
        'defectCount': 0,
      },
    ],
  },
);

const ReportDelivery _failedDelivery = ReportDelivery(
  id: 'del-1',
  channel: 'EMAIL',
  recipientMasked: 'k***@example.com',
  language: 'en',
  status: 'FAILED',
  attempts: 2,
  maxAttempts: 3,
  pdfAttached: true,
  linkState: 'ACTIVE',
  lastErrorCode: 'SMTP_TIMEOUT',
  lastErrorMessage: 'SMTP gateway timed out',
  nextAttemptAt: '2026-12-08T10:05:00Z',
  createdAt: '2026-12-08T10:00:00Z',
  updatedAt: '2026-12-08T10:02:00Z',
  attemptHistory: <ReportDeliveryAttempt>[],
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
  'commonConfirm': 'Confirm',
  'commonYes': 'Yes',
  'commonNo': 'No',
  'commonNotAvailable': '—',
  'retryAction': 'Retry',
  'status': 'Status',
  'pdfDownload': 'PDF download',
  'downloadPdf': 'Download PDF',
  'pdfBytesSaved': 'Saved PDF',
  'report': 'Report',
  'reportUnavailable': 'Report not available yet.',
  'reportVersionLabel': 'Report version',
  'reportStatus': 'Generation queued',
  'jobsPublicationStatus': 'Publication',
  'jobsRecordCustomerLink': 'Customer link',
  'jobsRecordOpenReport': 'Open report',
  'jobsRecordReportAndLink': 'Report & link',
  'jobsRecordDocuments': 'Documents',
  'jobsFieldPreferredLanguage': 'Preferred language',
  'consentPublicLink': 'Customer consent for public link',
  'consentGranted': 'Granted',
  'consentNotGranted': 'Public-link consent is not recorded.',
  'jobsReportTitle': 'Report',
  'jobsReportStatus': 'Report status',
  'jobsReportAttempts': 'Attempts',
  'jobsReportDeliveries': 'Deliveries',
  'jobsReportNoDeliveries': 'No deliveries yet',
  'jobsReportSend': 'Send report',
  'jobsReportRetryGeneration': 'Retry generation',
  'jobsReportPreview': 'Preview',
  'jobsReportContentUnavailable': 'Report content unavailable',
  'jobsReportSummaryNote':
      'The PDF is the customer document; this is a summary.',
  'jobsReportShowAllFindings': 'Show all {count}',
  'jobsReportVerification': 'Verification hash',
  'jobsVehicle': 'Vehicle',
  'vehiclePlate': 'Plate',
  'vehicleVin': 'VIN',
  'odometer': 'Odometer',
  'jobsCustomer': 'Customer',
  'jobsTechnician': 'Technician',
  'workshop': 'Workshop',
  'scope': 'Inspection scope',
  'coverage': 'Coverage',
  'keyFindings': 'Key findings',
  'categories': 'Categories',
  'jobsChecklistPassed': 'Passed',
  'technicianResultAttention': 'Attention',
  'technicianResultDefect': 'Defect',
  'reportSafetyCapApplied': 'Safety cap applied',
  'jobsReportStatusReady': 'Ready',
  'jobsReportStatusPending': 'Generating',
  'jobsReportStatusFailed': 'Failed',
  'sendReportTitle': 'Send report',
  'deliveryChannel': 'Channel',
  'deliveryLanguage': 'Language',
  'channelEmail': 'Email',
  'channelSms': 'SMS',
  'channelWhatsapp': 'WhatsApp',
  'deliveryConsentHint': 'Delivery uses the customer contact on file.',
  'deliveryPdfAttached': 'PDF attached',
  'deliveryQueued': 'Delivery queued.',
  'deliveryRestricted': 'Restricted to {count} approved recipients',
  'deliveryRecipientBlocked': 'This recipient is not on the approved list. Add them in server configuration before sending.',
  'retryDelivery': 'Retry delivery',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'statusPublished': 'Published',
  'pubActive': 'Active',
  'delFailed': 'Failed',
};

List<Override> _reportOverrides({
  CleanJob? job,
  ReportAdmin? report,
  Future<ReportAdmin> Function()? reportBuilder,
  List<ReportDelivery>? deliveries,
  Future<List<ReportDelivery>> Function()? deliveriesBuilder,
  AdminApi? api,
  DeliveryReadiness? readiness,
  JobReview? review,
  List<JobDocument>? documents,
}) {
  final target =
      job ?? fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED');
  return <Override>[
    ...workshopOverrides(),
    if (api != null) adminApiProvider.overrideWithValue(api),
    cleanJobProvider.overrideWith((ref, id) async => target),
    jobReviewProvider.overrideWith(
      (ref, id) async =>
          review ??
          const JobReview(
            jobId: 'job-1',
            status: 'APPROVED',
            itemsAssessed: 0,
            itemsTotal: 0,
            scorePreview: null,
            gradePreview: null,
            safetyCapPreview: null,
            findings: <ReviewFinding>[],
          ),
    ),
    jobDocumentsProvider.overrideWith(
      (ref, id) async => documents ?? const <JobDocument>[],
    ),
    publicLinkProvider.overrideWith(
      (ref, id) async => const PublicLink(
        jobId: 'job-1',
        status: 'ACTIVE',
        publicUrl: 'https://truereport.app/r/abc123',
        token: 'abc123',
        qrUrl: null,
        pdfDownloadEnabled: true,
        activatedAt: null,
        revokedAt: null,
        revocationReason: null,
      ),
    ),
    reportProvider.overrideWith(
      (ref, id) => reportBuilder != null
          ? reportBuilder()
          : Future<ReportAdmin>.value(report ?? _readyReport),
    ),
    reportDeliveriesProvider.overrideWith(
      (ref, id) => deliveriesBuilder != null
          ? deliveriesBuilder()
          : Future<List<ReportDelivery>>.value(
              deliveries ?? const <ReportDelivery>[],
            ),
    ),
    deliveryChannelsProvider.overrideWith(
      (ref) async => const <DeliveryChannelOption>[
        DeliveryChannelOption(channel: 'EMAIL', available: true),
        DeliveryChannelOption(channel: 'WHATSAPP', available: true),
        DeliveryChannelOption(channel: 'SMS', available: false),
      ],
    ),
    if (readiness != null)
      deliveryJobReadinessProvider.overrideWith(
        (ref, jobId) async => readiness,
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
        WorkshopLanguage(
          code: 'ar',
          nativeName: 'العربية',
          direction: 'RTL',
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
        ];
      }
      if (code == 'delivery') {
        return const <ReferenceRecord>[
          ReferenceRecord(
            code: 'FAILED',
            labelKey: 'delFailed',
            tone: 'danger',
            order: 1,
          ),
        ];
      }
      if (code == 'document') {
        return const <ReferenceRecord>[
          ReferenceRecord(
            code: 'READY',
            labelKey: 'documentStatusReady',
            tone: 'success',
            order: 1,
          ),
          ReferenceRecord(
            code: 'FAILED',
            labelKey: 'documentStatusFailed',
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
  testWidgets('download calls reportPdf and saveReportPdf', (tester) async {
    final api = _RecordingReportApi();
    List<int>? savedBytes;

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(api: api),
      messages: _messages,
      child: Scaffold(
        body: JobReportPage(
          jobId: 'job-1',
          onSavePdf: (bytes) async {
            savedBytes = bytes;
            return '/tmp/inspection-report.pdf';
          },
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('report-download-pdf')));
    await tester.pumpAndSettle();

    expect(api.pdfCalls, 1);
    expect(savedBytes, const <int>[0x25, 0x50, 0x44, 0x46]);
  });

  testWidgets('failed generation shows retry and calls retryReport', (
    tester,
  ) async {
    final api = _RecordingReportApi();
    const failed = ReportAdmin(
      reportId: 'rep-1',
      jobId: 'job-1',
      reportNumber: 'RPT-2026-0412',
      version: 2,
      generationStatus: 'FAILED',
      generationError: 'PDF renderer crashed',
      attempts: 3,
      reportReady: false,
      pdfReady: false,
      pdfDownloadEnabled: true,
      linkState: 'ACTIVE',
      consentState: 'GRANTED',
      publicUrl: null,
      finalizedAt: '',
      snapshotHash: 'hash',
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(report: failed, api: api),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );

    expect(
      find.byKey(const Key('report-generation-error-banner')),
      findsOneWidget,
    );
    expect(find.text('PDF renderer crashed'), findsWidgets);
    await tester.ensureVisible(
      find.byKey(const Key('report-retry-generation')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-retry-generation')));
    await tester.pumpAndSettle();
    expect(api.retryReportCalls, 1);
  });

  testWidgets(
    'send sheet lists only available channels and language options, calls sendDelivery, and retryDelivery works',
    (tester) async {
      final api = _RecordingReportApi();
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: _reportOverrides(
          deliveries: const <ReportDelivery>[_failedDelivery],
          api: api,
        ),
        messages: _messages,
        child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
      );

      // Retry delivery
      await tester.ensureVisible(
        find.byKey(const Key('report-retry-delivery-del-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-retry-delivery-del-1')));
      await tester.pumpAndSettle();
      expect(api.retryDeliveryCalls, 1);
      expect(api.lastRetryDeliveryId, 'del-1');

      // Send sheet
      await tester.ensureVisible(find.byKey(const Key('report-send-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-send-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('report-delivery-channel-email')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('report-delivery-channel-whatsapp')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('report-delivery-channel-sms')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const Key('report-delivery-channel-whatsapp')),
      );
      await tester.tap(find.byKey(const Key('report-delivery-language-ar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-send-submit')));
      await tester.pumpAndSettle();

      expect(api.sendCalls, 1);
      expect(api.lastSendChannel, 'WHATSAPP');
      expect(api.lastSendLanguage, 'ar');
    },
  );

  testWidgets(
    'send sheet blocks non-allowlisted recipient, allows listed channel',
    (tester) async {
    final api = _RecordingReportApi();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(
        api: api,
        readiness: const DeliveryReadiness(
          emailEnabled: true,
          smsEnabled: false,
          whatsappEnabled: true,
          allowlistEnforced: true,
          emailRecipientCount: 1,
          phoneRecipientCount: 2,
          emailRecipientAllowed: false,
          phoneRecipientAllowed: true,
        ),
      ),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );

    await tester.ensureVisible(find.byKey(const Key('report-send-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-send-button')));
    await tester.pumpAndSettle();

    // EMAIL is the default channel and its recipient is not allowlisted:
    // the served reason shows inline and submit is disabled.
    expect(
      find.byKey(const Key('report-send-recipient-blocked')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('report-send-submit')));
    await tester.pumpAndSettle();
    expect(api.sendCalls, 0);
    expect(find.byKey(const Key('report-send-sheet')), findsOneWidget);

    // WhatsApp recipient is allowlisted: banner clears and send proceeds.
      await tester.tap(
        find.byKey(const Key('report-delivery-channel-whatsapp')),
      );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('report-send-recipient-blocked')),
      findsNothing,
    );
    expect(find.text('Restricted to 2 approved recipients'), findsOneWidget);
    await tester.tap(find.byKey(const Key('report-send-submit')));
    await tester.pumpAndSettle();
    expect(api.sendCalls, 1);
    expect(api.lastSendChannel, 'WHATSAPP');
    },
  );

  testWidgets(
    'states: generating, no report yet, deliveries empty, deliveries error',
    (tester) async {
    const generating = ReportAdmin(
      reportId: 'rep-1',
      jobId: 'job-1',
      reportNumber: 'RPT-2026-0412',
      version: 2,
      generationStatus: 'PENDING',
      generationError: null,
      attempts: 1,
      reportReady: false,
      pdfReady: false,
      pdfDownloadEnabled: true,
      linkState: 'ACTIVE',
      consentState: 'GRANTED',
      publicUrl: null,
      finalizedAt: '',
      snapshotHash: 'hash',
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(
        report: generating,
        deliveriesBuilder: () => Future<List<ReportDelivery>>.error(
          const AppFailure(
            code: 'NETWORK',
            messageKey: 'commonLoadFailed',
            statusCode: 503,
          ),
        ),
      ),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );

    expect(find.byKey(const Key('report-generating-banner')), findsOneWidget);
    expect(find.byKey(const Key('report-download-pdf')), findsNothing);
    expect(find.byKey(const Key('report-deliveries-error')), findsOneWidget);
    },
  );

  testWidgets('no report yet shows empty state', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(
        reportBuilder: () => Future<ReportAdmin>.error(
          const AppFailure(
            code: 'NOT_FOUND',
            messageKey: 'reportUnavailable',
            statusCode: 404,
          ),
        ),
      ),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );
    expect(find.byKey(const Key('report-not-ready-empty')), findsOneWidget);
  });

  testWidgets(
    'route tests: record/publish -> report -> back, manage link, cold load, refresh',
    (tester) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _reportOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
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
    router.go('/workshop/jobs/job-1/report');
    await tester.pumpAndSettle();
    expect(find.byType(JobReportPage), findsOneWidget);
    expect(find.byKey(const Key('report-link-pill')), findsOneWidget);

    // Refresh
    router.refresh();
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1/report',
    );

    // Back -> record
    await tester.tap(find.byKey(const Key('report-back')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1',
    );

    // Publish -> Open report -> Back returns to publish
    router.go('/workshop/jobs/job-1/publish');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('publish-open-report')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-open-report')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1/report',
    );

    await tester.tap(find.byKey(const Key('report-back')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1/publish',
    );

    // Report -> Manage link routes to publish
    router.go('/workshop/jobs/job-1/report');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-manage-link')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1/publish',
    );
    },
  );

  testWidgets(
    'preview shows score, grade, findings, categories, and evidence sheet',
    (tester) async {
    final manyFindings = List<Map<String, dynamic>>.generate(
      7,
      (i) => <String, dynamic>{
        'jobItemId': 'item-$i',
        'itemCode': 'CHK-$i',
        'labelEn': 'Finding item $i',
        'resultCode': i == 0 ? 'DEFECT' : 'ATTENTION',
        'resultEn': i == 0 ? 'Defect' : 'Attention',
        if (i == 0) ...<String, dynamic>{
          'severityCode': 'SAFETY_CRITICAL',
          'severityEn': 'Safety critical',
          'evidenceCount': 1,
          'evidencePhotos': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'ev-photo-01', 'type': 'PHOTO'},
          ],
        },
        'note': 'Note for item $i',
      },
    );
    final richReport = ReportAdmin(
      reportId: _readyReport.reportId,
      jobId: _readyReport.jobId,
      reportNumber: _readyReport.reportNumber,
      version: _readyReport.version,
      generationStatus: _readyReport.generationStatus,
      generationError: _readyReport.generationError,
      attempts: _readyReport.attempts,
      reportReady: _readyReport.reportReady,
      pdfReady: _readyReport.pdfReady,
      pdfDownloadEnabled: _readyReport.pdfDownloadEnabled,
      linkState: _readyReport.linkState,
      consentState: _readyReport.consentState,
      publicUrl: _readyReport.publicUrl,
      finalizedAt: _readyReport.finalizedAt,
      snapshotHash: _readyReport.snapshotHash,
      content: <String, dynamic>{
        ..._readyReport.content!,
        'keyFindings': manyFindings,
      },
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(report: richReport),
      messages: _messages,
      child: const JobReportPage(jobId: 'job-1'),
    );

    expect(find.text('84'), findsOneWidget);
    expect(find.text('/ 100'), findsOneWidget);
    expect(find.byKey(const Key('report-preview-grade')), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
      expect(
        find.byKey(const Key('report-preview-safety-cap')),
        findsOneWidget,
      );
    expect(find.text('Brake pad thickness below 3mm'), findsOneWidget);
    expect(find.text('Brakes & Suspension'), findsOneWidget);
    expect(find.text('Engine & Electrical'), findsOneWidget);

    // First 5 findings shown + Show all toggle.
    expect(find.text('Finding item 0'), findsOneWidget);
    expect(find.text('Finding item 5'), findsNothing);
    await tester.ensureVisible(
      find.byKey(const Key('report-preview-show-all-findings')),
    );
    await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('report-preview-show-all-findings')),
      );
    await tester.pumpAndSettle();
    expect(find.text('Finding item 5'), findsOneWidget);
    expect(find.text('Finding item 6'), findsOneWidget);

    // Finding without evidence does not open sheet.
    await tester.ensureVisible(find.text('Finding item 1'));
    await tester.tap(find.text('Finding item 1'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewFindingDetails), findsNothing);

    // Finding with evidence opens ReviewFindingDetails in WsSheet.
    await tester.ensureVisible(find.text('Finding item 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finding item 0'));
    await tester.pumpAndSettle();
    expect(find.byType(WsSheet), findsOneWidget);
    expect(find.byType(ReviewFindingDetails), findsOneWidget);
    },
  );

  testWidgets(
    'no-content empty state shows WsEmpty with Download PDF when pdfReady',
    (tester) async {
    const noContent = ReportAdmin(
      reportId: 'rep-1',
      jobId: 'job-1',
      reportNumber: 'RPT-2026-0412',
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
      snapshotHash: '9f86d081884c7d659a2feaa0c55ad015',
      content: null,
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(report: noContent),
      messages: _messages,
      child: const JobReportPage(jobId: 'job-1'),
    );

    expect(find.byKey(const Key('report-preview-empty')), findsOneWidget);
    expect(find.text('Report content unavailable'), findsOneWidget);
    expect(
      find.byKey(const Key('report-preview-empty-download')),
      findsOneWidget,
    );
    },
  );

  testWidgets('exactly one Download action per width (1440 and 390)', (
    tester,
  ) async {
    for (final size in const <Size>[Size(1440, 900), Size(390, 844)]) {
      await pumpShot(
        tester,
        size: size,
        overrides: _reportOverrides(),
        messages: _messages,
        child: const JobReportPage(jobId: 'job-1'),
      );
      expect(find.text('Download PDF'), findsOneWidget);
      expect(find.byKey(const Key('report-download-pdf')), findsOneWidget);
      expect(find.byKey(const Key('report-pdf-card-download')), findsNothing);
      expect(find.byKey(const Key('report-preview-fullscreen')), findsNothing);
    }
  });

  testWidgets('phone order puts preview before status', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _reportOverrides(),
      messages: _messages,
      child: const JobReportPage(jobId: 'job-1'),
    );

    final previewTop = tester
        .getTopLeft(find.byKey(const Key('report-preview-surface')))
        .dy;
    final statusTop = tester
        .getTopLeft(find.byKey(const Key('report-card')))
        .dy;
    expect(previewTop, lessThan(statusTop));
  });

  testWidgets('no text is ellipsised in preview header', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _reportOverrides(),
      messages: _messages,
      child: const JobReportPage(jobId: 'job-1'),
    );

    final headerLtrTexts = tester.widgetList<WsLtrText>(
      find.descendant(
        of: find.byKey(const Key('report-preview-header')),
        matching: find.byType(WsLtrText),
      ),
    );
    expect(headerLtrTexts, isNotEmpty);
    for (final text in headerLtrTexts) {
      expect(text.overflow, TextOverflow.visible);
    }
    final reportNumText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('report-preview-header')),
        matching: find.textContaining('RPT-2026-0412'),
      ),
    );
    expect(reportNumText.overflow, isNot(TextOverflow.ellipsis));
  });

  testWidgets('RTL numbers are LTR-isolated', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _reportOverrides(),
      messages: _messages,
      child: const JobReportPage(jobId: 'job-1'),
    );

    final ltrWidgets = tester.widgetList<WsLtrText>(
      find.descendant(
        of: find.byKey(const Key('report-preview-surface')),
        matching: find.byType(WsLtrText),
      ),
    );
    final texts = ltrWidgets.map((w) => w.text).toList();
    expect(texts, contains('RPT-2026-0412'));
    expect(texts, contains('84'));
    expect(texts, contains('/ 100'));
    expect(texts, contains('92%'));
    expect(texts, contains('44 / 48'));
    expect(texts, contains('DXB 48210'));
    expect(texts, contains('JTMCY7AJ9N4******'));
  });

  testWidgets('one report card replaces the status, PDF and language cards', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );

    expect(find.byKey(const Key('report-card')), findsOneWidget);
    expect(find.byKey(const Key('report-sharing-card')), findsOneWidget);
    expect(find.byKey(const Key('report-status-card')), findsNothing);
    expect(find.byKey(const Key('report-pdf-card')), findsNothing);
    expect(find.byKey(const Key('report-language-card')), findsNothing);
    expect(find.byKey(const Key('report-download-pdf')), findsOneWidget);
  });

  testWidgets(
    'language switch re-renders the report independently of the UI locale',
    (tester) async {
      final api = _RecordingReportApi();
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        locale: const Locale('ar'),
        overrides: _reportOverrides(api: api),
        messages: _messages,
        child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
      );

      // The app chrome is Arabic, the report is English: the report content
      // follows the report language, never the UI locale.
      expect(find.text('Front brake pads'), findsOneWidget);
      expect(find.text('╪¬┘è┘ä ╪º┘ä┘ü╪▒╪º┘à┘ä ╪º┘ä╪ú┘à╪º┘à┘è'), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('report-language-ar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-language-ar')));
      await tester.pumpAndSettle();

      expect(find.text('╪¬┘è┘ä ╪º┘ä┘ü╪▒╪º┘à┘ä ╪º┘ä╪ú┘à╪º┘à┘è'), findsOneWidget);
      expect(find.text('╪º┘ä┘ü╪▒╪º┘à┘ä ┘ê╪º┘ä╪¬╪╣┘ä┘è┘é'), findsOneWidget);

      // Viewing in another language is not regenerating it: the confirm is
      // offered, and cancelling keeps the change view-only.
      expect(
        find.byKey(const Key('report-language-regenerate-confirm')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('report-language-regenerate-cancel')),
      );
      await tester.pumpAndSettle();
      expect(api.retryReportCalls, 0);
    },
  );

  testWidgets(
    'language change confirms and regenerates through retry with the language',
    (tester) async {
      final api = _RecordingReportApi();
      await pumpShot(
        tester,
        size: const Size(1440, 900),
        overrides: _reportOverrides(api: api),
        messages: _messages,
        child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
      );

      await tester.ensureVisible(find.byKey(const Key('report-language-ar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-language-ar')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('report-language-regenerate-confirm')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('report-language-regenerate-confirm-action')),
      );
      await tester.pumpAndSettle();
      expect(api.retryReportCalls, 1);
      expect(api.lastRetryLanguage, 'ar');

      // The report's own language is a no-op: no confirm, no server call.
      await tester.ensureVisible(find.byKey(const Key('report-language-en')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-language-en')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('report-language-regenerate-confirm')),
        findsNothing,
      );
      expect(api.retryReportCalls, 1);
    },
  );

  testWidgets('retry is disabled while generating and absent when ready', (
    tester,
  ) async {
    final api = _RecordingReportApi();
    const generating = ReportAdmin(
      reportId: 'rep-1',
      jobId: 'job-1',
      reportNumber: 'RPT-2026-0412',
      version: 2,
      generationStatus: 'PENDING',
      generationError: null,
      attempts: 1,
      reportReady: false,
      pdfReady: false,
      pdfDownloadEnabled: true,
      linkState: 'ACTIVE',
      consentState: 'GRANTED',
      publicUrl: null,
      finalizedAt: '',
      snapshotHash: 'hash',
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(report: generating, api: api),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );

    expect(find.byKey(const Key('report-generating-banner')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('report-retry-generation')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-retry-generation')));
    await tester.pumpAndSettle();
    expect(api.retryReportCalls, 0);

    // Fresh scope: a second pumpShot alone would keep the first overrides.
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(api: api),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );
    expect(find.byKey(const Key('report-retry-generation')), findsNothing);
  });

  testWidgets('sharing card toggles document visibility and PDF download', (
    tester,
  ) async {
    final api = _RecordingReportApi();
    const review = JobReview(
      jobId: 'job-1',
      status: 'APPROVED',
      itemsAssessed: 1,
      itemsTotal: 1,
      scorePreview: null,
      gradePreview: null,
      safetyCapPreview: null,
      findings: <ReviewFinding>[
        ReviewFinding(
          itemVersionId: 'item-1',
          stableCode: 'BRK-01',
          label: 'Front brake pads',
          resultCode: 'DEFECT',
          score: null,
          evidencePhotos: <dynamic>[],
          evidenceVideos: <dynamic>[],
          evidenceDocuments: <dynamic>[
            <String, dynamic>{
              'id': 'ev-doc-1',
              'type': 'DOCUMENT',
              'customerVisible': false,
            },
          ],
          signaturePresent: false,
          completedAt: null,
          issueValues: <String, dynamic>{},
        ),
      ],
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(api: api, review: review),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );

    expect(
      find.byKey(const Key('report-shared-documents-count')),
      findsOneWidget,
    );
    expect(find.textContaining('0/1'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('evidence-share-ev-doc-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('evidence-share-ev-doc-1')));
    await tester.pumpAndSettle();
    expect(api.shareCalls, 1);
    expect(api.lastShareEvidenceId, 'ev-doc-1');
    expect(api.lastShareVisible, true);

    await tester.ensureVisible(
      find.byKey(const Key('report-pdf-download-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-pdf-download-toggle')));
    await tester.pumpAndSettle();
    expect(api.pdfToggleCalls, 1);
    expect(api.lastPdfToggle, false);
  });

  testWidgets('previous documents stay collapsed until opened', (tester) async {
    const current = JobDocument(
      id: 'doc-1',
      documentTypeCode: 'PRIMARY',
      nameEn: 'Inspection report',
      nameAr: '╪¬┘é╪▒┘è╪▒ ╪º┘ä┘ü╪¡╪╡',
      language: 'en',
      status: 'READY',
      bytes: 2048,
      generatedAt: '2026-12-08T10:00:00Z',
      error: null,
      downloadUrl: null,
    );
    const legacy = JobDocument(
      id: 'doc-0',
      documentTypeCode: 'CERT',
      nameEn: 'Legacy battery certificate',
      nameAr: '╪┤┘ç╪º╪»╪⌐ ╪º┘ä╪¿╪╖╪º╪▒┘è╪⌐',
      language: 'en',
      status: 'FAILED',
      bytes: null,
      generatedAt: null,
      error: 'Renderer failed',
      downloadUrl: null,
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(documents: const <JobDocument>[current]),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );
    expect(find.byKey(const Key('report-previous-documents')), findsNothing);

    // Fresh scope: a second pumpShot alone would keep the first overrides.
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _reportOverrides(
        documents: const <JobDocument>[current, legacy],
      ),
      messages: _messages,
      child: const Scaffold(body: JobReportPage(jobId: 'job-1')),
    );
    expect(find.byKey(const Key('report-previous-documents')), findsOneWidget);
    expect(find.text('Legacy battery certificate'), findsNothing);

    await tester.ensureVisible(
      find.byKey(const Key('report-previous-documents')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-previous-documents')));
    await tester.pumpAndSettle();
    expect(find.text('Legacy battery certificate'), findsOneWidget);
    expect(find.text('Renderer failed'), findsNothing);
  });
}
