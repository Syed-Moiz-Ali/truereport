import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/reports/job_report_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _enMessages = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'commonBack': 'Back',
  'cancel': 'Cancel',
  'commonYes': 'Yes',
  'commonNo': 'No',
  'commonNotAvailable': '—',
  'retryAction': 'Retry',
  'status': 'Status',
  'pdfDownload': 'PDF download',
  'downloadPdf': 'Download PDF',
  'report': 'Report',
  'reportUnavailable': 'Report not available yet.',
  'reportVersionLabel': 'Report version',
  'jobsPublicationStatus': 'Publication',
  'jobsRecordCustomerLink': 'Customer link',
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
  'deliveryRestricted': 'Restricted to {count} approved recipients',
  'deliveryRecipientBlocked': 'This recipient is not on the approved list. Add them in server configuration before sending.',
  'channelEmail': 'Email',
  'channelSms': 'SMS',
  'channelWhatsapp': 'WhatsApp',
  'deliveryConsentHint': 'Delivery uses the customer contact on file.',
  'deliveryPdfAttached': 'PDF attached',
  'retryDelivery': 'Retry delivery',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'statusPublished': 'Published',
  'pubActive': 'Active',
  'delSent': 'Sent',
  'delFailed': 'Failed',
  'jobsShare': 'Share',
  'jobsDocumentLanguage': 'Language',
  'jobsDocumentGeneratedAt': 'Generated',
  'jobsRecordDocuments': 'Documents',
  'jobsDocumentsTitle': 'Documents',
  'documentStatusReady': 'Ready',
  'documentStatusFailed': 'Failed',
};

const Map<String, String> _arMessages = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الفريق',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'commonBack': 'رجوع',
  'cancel': 'إلغاء',
  'commonYes': 'نعم',
  'commonNo': 'لا',
  'commonNotAvailable': '—',
  'retryAction': 'إعادة المحاولة',
  'status': 'الحالة',
  'pdfDownload': 'تنزيل PDF',
  'downloadPdf': 'تنزيل PDF',
  'report': 'التقرير',
  'reportUnavailable': 'التقرير غير متاح بعد.',
  'reportVersionLabel': 'إصدار التقرير',
  'jobsPublicationStatus': 'النشر',
  'jobsRecordCustomerLink': 'رابط العميل',
  'jobsFieldPreferredLanguage': 'اللغة المفضلة',
  'consentPublicLink': 'موافقة العميل على الرابط العام',
  'consentGranted': 'تمت الموافقة',
  'consentNotGranted': 'لم تُسجل موافقة الرابط العام.',
  'jobsReportTitle': 'التقرير',
  'jobsReportStatus': 'حالة التقرير',
  'jobsReportAttempts': 'المحاولات',
  'jobsReportDeliveries': 'عمليات الإرسال',
  'jobsReportNoDeliveries': 'لا توجد عمليات إرسال بعد',
  'jobsReportSend': 'إرسال التقرير',
  'jobsReportRetryGeneration': 'إعادة إنشاء التقرير',
  'jobsReportPreview': 'معاينة',
  'jobsReportContentUnavailable': 'محتوى التقرير غير متاح',
  'jobsReportSummaryNote': 'ملف PDF هو مستند العميل؛ هذا ملخص فقط.',
  'jobsReportShowAllFindings': 'عرض الكل ({count})',
  'jobsReportVerification': 'رمز التحقق',
  'jobsVehicle': 'المركبة',
  'vehiclePlate': 'اللوحة',
  'vehicleVin': 'رقم الهيكل',
  'odometer': 'عداد المسافات',
  'jobsCustomer': 'العميل',
  'jobsTechnician': 'الفني',
  'workshop': 'الورشة',
  'scope': 'نطاق الفحص',
  'coverage': 'التغطية',
  'keyFindings': 'أبرز النتائج',
  'categories': 'الفئات',
  'jobsChecklistPassed': 'سليم',
  'technicianResultAttention': 'يحتاج انتباه',
  'technicianResultDefect': 'عطل',
  'reportSafetyCapApplied': 'تم تطبيق حد السلامة',
  'jobsReportStatusReady': 'جاهز',
  'jobsReportStatusPending': 'قيد الإنشاء',
  'jobsReportStatusFailed': 'فشل',
  'sendReportTitle': 'إرسال التقرير',
  'deliveryChannel': 'القناة',
  'deliveryLanguage': 'اللغة',
  'channelEmail': 'البريد الإلكتروني',
  'channelSms': 'رسالة نصية',
  'channelWhatsapp': 'واتساب',
  'deliveryConsentHint': 'يتم الإرسال إلى بيانات العميل المسجلة.',
  'deliveryPdfAttached': 'PDF مرفق',
  'retryDelivery': 'إعادة الإرسال',
  'dashAgoMinutes': 'منذ {count} د',
  'dashAgoHours': 'منذ {count} س',
  'dashAgoDays': 'منذ {count} ي',
  'statusPublished': 'منشورة',
  'pubActive': 'نشط',
  'delSent': 'تم الإرسال',
  'delFailed': 'فشل',
  'jobsShare': 'مشاركة',
  'jobsDocumentLanguage': 'اللغة',
  'jobsDocumentGeneratedAt': 'تم الإنشاء',
  'jobsRecordDocuments': 'المستندات',
  'jobsDocumentsTitle': 'المستندات',
  'documentStatusReady': 'جاهز',
  'documentStatusFailed': 'فشل',
};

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
  finalizedAt: '',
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
        'labelAr': 'تيل الفرامل الأمامي',
        'resultCode': 'DEFECT',
        'resultEn': 'Defect',
        'resultAr': 'عطل',
        'severityCode': 'SAFETY_CRITICAL',
        'severityEn': 'Safety critical',
        'severityAr': 'حرج للسلامة',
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
        'labelAr': 'حالة البطارية',
        'resultCode': 'ATTENTION',
        'resultEn': 'Attention',
        'resultAr': 'يحتاج انتباه',
        'severityCode': 'MODERATE',
        'severityEn': 'Moderate',
        'severityAr': 'متوسط',
        'note': '12.1V resting voltage',
        'evidenceCount': 1,
        'evidencePhotos': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'ev-photo-02', 'type': 'PHOTO'},
        ],
      },
      <String, dynamic>{
        'jobItemId': 'item-3',
        'itemCode': 'CLM-02',
        'labelEn': 'Cabin air filter',
        'labelAr': 'فلتر هواء المقصورة',
        'resultCode': 'ATTENTION',
        'resultEn': 'Attention',
        'resultAr': 'يحتاج انتباه',
        'severityCode': 'MINOR',
        'severityEn': 'Minor',
        'severityAr': 'طفيف',
        'note': 'Light dust accumulation',
      },
    ],
    'categories': <Map<String, dynamic>>[
      <String, dynamic>{
        'labelEn': 'Brakes & Suspension',
        'labelAr': 'الفرامل والتعليق',
        'passedCount': 10,
        'attentionCount': 0,
        'defectCount': 1,
      },
      <String, dynamic>{
        'labelEn': 'Engine & Electrical',
        'labelAr': 'المحرك والكهرباء',
        'passedCount': 16,
        'attentionCount': 1,
        'defectCount': 0,
      },
      <String, dynamic>{
        'labelEn': 'Interior & Climate',
        'labelAr': 'المقصورة والتكييف',
        'passedCount': 15,
        'attentionCount': 1,
        'defectCount': 0,
      },
    ],
  },
);

const ReportDelivery _sentDelivery = ReportDelivery(
  id: 'del-sent',
  channel: 'EMAIL',
  recipientMasked: 'k***@example.com',
  language: 'en',
  status: 'SENT',
  attempts: 1,
  maxAttempts: 3,
  pdfAttached: true,
  linkState: 'ACTIVE',
  lastErrorCode: null,
  lastErrorMessage: null,
  nextAttemptAt: '',
  createdAt: '2026-12-08T10:00:00Z',
  updatedAt: '2026-12-08T10:01:00Z',
  attemptHistory: <ReportDeliveryAttempt>[],
);

const ReportDelivery _failedDelivery = ReportDelivery(
  id: 'del-failed',
  channel: 'WHATSAPP',
  recipientMasked: '+971***2233',
  language: 'ar',
  status: 'FAILED',
  attempts: 2,
  maxAttempts: 3,
  pdfAttached: true,
  linkState: 'ACTIVE',
  lastErrorCode: 'GATEWAY_ERROR',
  lastErrorMessage: 'WhatsApp template rejected',
  nextAttemptAt: '',
  createdAt: '2026-12-08T10:00:00Z',
  updatedAt: '2026-12-08T10:02:00Z',
  attemptHistory: <ReportDeliveryAttempt>[],
);

List<Override> _shotOverrides({
  ReportAdmin report = _readyReport,
  List<ReportDelivery> deliveries = const <ReportDelivery>[_sentDelivery],
  DeliveryReadiness? readiness,
}) {
  return <Override>[
    ...workshopOverrides(),
    cleanJobProvider.overrideWith(
      (ref, id) async =>
          fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
    ),
    jobReviewProvider.overrideWith(
      (ref, id) async => const JobReview(
        jobId: 'job-1',
        status: 'APPROVED',
        itemsAssessed: 2,
        itemsTotal: 2,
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
                'customerVisible': true,
              },
            ],
            signaturePresent: false,
            completedAt: null,
            issueValues: <String, dynamic>{},
          ),
        ],
      ),
    ),
    jobDocumentsProvider.overrideWith(
      (ref, id) async => const <JobDocument>[
        JobDocument(
          id: 'doc-1',
          documentTypeCode: 'PRIMARY',
          nameEn: 'Inspection report',
          nameAr: 'تقرير الفحص',
          language: 'en',
          status: 'READY',
          bytes: 2048,
          generatedAt: '2026-12-08T10:00:00Z',
          error: null,
          downloadUrl: null,
        ),
        JobDocument(
          id: 'doc-0',
          documentTypeCode: 'CERT',
          nameEn: 'Legacy certificate',
          nameAr: 'شهادة قديمة',
          language: 'en',
          status: 'FAILED',
          bytes: null,
          generatedAt: null,
          error: 'Renderer failed',
          downloadUrl: null,
        ),
      ],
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
    reportProvider.overrideWith((ref, id) async => report),
    reportDeliveriesProvider.overrideWith((ref, id) async => deliveries),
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
            code: 'SENT',
            labelKey: 'delSent',
            tone: 'success',
            order: 1,
          ),
          ReferenceRecord(
            code: 'FAILED',
            labelKey: 'delFailed',
            tone: 'danger',
            order: 2,
          ),
        ];
      }
      return fixtureJobStatuses;
    }),
  ];
}

Widget _shellHost() => const WorkshopAdminShell(
  location: '/workshop/jobs/job-1/report',
  child: JobReportPage(jobId: 'job-1'),
);

void main() {
  testWidgets('report_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_390.png'),
    );
  });

  testWidgets('report_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _shotOverrides(),
      messages: _arMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_390_rtl.png'),
    );
  });

  testWidgets('report_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_390_200.png'),
    );
  });

  testWidgets('report_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_768.png'),
    );
  });

  testWidgets('report_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_1024.png'),
    );
  });

  testWidgets('report_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_1440.png'),
    );
  });

  testWidgets('report_loading', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: <Override>[
        ...workshopOverrides(),
        reportProvider.overrideWith(
          (ref, id) => Completer<ReportAdmin>().future,
        ),
      ],
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_loading.png'),
    );
  });

  testWidgets('report_generating', (tester) async {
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
      overrides: _shotOverrides(report: generating, deliveries: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_generating.png'),
    );
  });

  testWidgets('report_failed', (tester) async {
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
      overrides: _shotOverrides(report: failed, deliveries: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_failed.png'),
    );
  });

  testWidgets('report_deliveries_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(deliveries: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_deliveries_empty.png'),
    );
  });

  testWidgets('report_send_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-send-button')));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_send_sheet.png'),
    );
  });

  testWidgets('report_send_blocked_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(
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
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-send-button')));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_send_blocked_390.png'),
    );
  });

  testWidgets('report_preview_no_content', (tester) async {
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
      finalizedAt: '',
      snapshotHash: '9f86d081884c7d659a2feaa0c55ad015',
      content: null,
    );
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(report: noContent),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_preview_no_content.png'),
    );
  });

  testWidgets('report_delivery_failed', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(deliveries: const [_failedDelivery]),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_delivery_failed.png'),
    );
  });

  Future<void> scrollToCards(WidgetTester tester, Key target) async {
    await tester.scrollUntilVisible(
      find.byKey(target),
      400,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('report_cards_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _shotOverrides(),
      messages: _arMessages,
      child: _shellHost(),
    );
    await scrollToCards(tester, const Key('report-sharing-card'));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_cards_390_rtl.png'),
    );
  });

  testWidgets('report_cards_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    // The summary card at 200%: language chips wrap, fact rows never clip.
    await scrollToCards(tester, const Key('report-card'));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_cards_390_200.png'),
    );
  });
}
