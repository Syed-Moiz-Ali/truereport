import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/jobs/publish/job_publish_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

final Uint8List _qrFixtureBytes = File(
  'test/support/fixtures/qr_abc123.png',
).readAsBytesSync();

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
  'copyLink': 'Copy link',
  'consentGranted': 'Granted',
  'consentNotGranted': 'Public-link consent is not recorded.',
  'jobsConsentGrant': 'Record consent',
  'jobsNotEditable': 'This job cannot be edited in its current status.',
  'jobsRecordAssessed': '{assessed} / {total} assessed',
  'jobsRecordScore': '{score}/100',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'statusApproved': 'Approved',
  'statusPublished': 'Published',
  'pubActive': 'Active',
  'pubRevoked': 'Revoked',
  'docReady': 'Ready',
  'docFailed': 'Failed',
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
  'commonReasonRequired': 'السبب مطلوب.',
  'retryAction': 'إعادة المحاولة',
  'refresh': 'تحديث',
  'checklist': 'قائمة التحقق',
  'status': 'الحالة',
  'pdfDownload': 'تنزيل PDF',
  'reportTitle': 'التقرير',
  'reportVersionLabel': 'إصدار التقرير',
  'jobsPublicationStatus': 'النشر',
  'jobsPublishTitle': 'النشر',
  'jobsPublishReady': 'جاهز للنشر',
  'jobsPublishBlocked': 'النشر محجوب حتى تجتاز جميع الفحوصات:',
  'jobsPublishCopyLink': 'نسخ الرابط',
  'jobsPublishOpenQr': 'عرض رمز QR',
  'jobsPublishDocuments': 'المستندات',
  'jobsPublishRetryDocument': 'إعادة المحاولة',
  'jobsPublishOpenReport': 'فتح التقرير',
  'jobsPublishScanHint': 'امسح الرمز لفتح تقرير العميل',
  'jobsQrUnavailable': 'رمز QR غير متاح',
  'jobsReportStatusReady': 'جاهز',
  'jobsReportStatusPending': 'قيد الإنشاء',
  'jobsReportStatusFailed': 'فشل',
  'jobsChecklistNotReady': 'غير جاهز',
  'jobsPublicLinkTitle': 'الرابط العام',
  'jobsQrTitle': 'رمز QR',
  'jobsRotateToken': 'تدوير الرمز',
  'jobsUnpublish': 'إلغاء النشر',
  'jobsUnpublishReason': 'سبب إلغاء النشر',
  'jobsRevoke': 'إلغاء الصلاحية',
  'jobsRevokeReason': 'سبب الإلغاء',
  'jobsRevocationReason': 'سبب الإلغاء',
  'jobsRevokedAt': 'تم الإلغاء',
  'jobsDocumentsEmpty': 'لا توجد مستندات بعد',
  'jobsDocsGeneratedAfterPublish': 'تُنشأ المستندات بعد النشر.',
  'copyLink': 'نسخ الرابط',
  'consentGranted': 'تمت الموافقة',
  'consentNotGranted': 'لم تُسجل موافقة الرابط العام.',
  'jobsConsentGrant': 'تسجيل الموافقة',
  'jobsNotEditable': 'لا يمكن تعديل هذه المهمة في حالتها الحالية.',
  'jobsRecordAssessed': '{assessed} / {total} تم تقييمها',
  'jobsRecordScore': '{score}/100',
  'dashAgoMinutes': 'منذ {count} د',
  'dashAgoHours': 'منذ {count} س',
  'dashAgoDays': 'منذ {count} ي',
  'statusApproved': 'معتمدة',
  'statusPublished': 'منشورة',
  'pubActive': 'نشط',
  'pubRevoked': 'ملغى',
  'docReady': 'جاهز',
  'docFailed': 'فشل',
};

PublishChecklist _checklist({required bool ready}) => PublishChecklist(
  jobId: 'job-1',
  ready: ready,
  items: <ChecklistEntry>[
    const ChecklistEntry(
      code: 'CONSENT_GRANTED',
      passed: true,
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
  consentGranted: true,
  signaturePresent: ready,
  documentsReady: ready,
  allowedActions: const <JobAction>[
    JobAction(code: 'PUBLISH', tone: 'success'),
  ],
);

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

const List<JobDocument> _readyDocs = <JobDocument>[
  JobDocument(
    id: 'doc-1',
    documentTypeCode: 'REPORT_PDF',
    nameEn: 'Customer Inspection Report',
    nameAr: 'تقرير الفحص للعميل',
    language: 'en',
    status: 'READY',
    bytes: 245760,
    generatedAt: null,
    error: null,
    downloadUrl: 'https://truereport.app/docs/report.pdf',
  ),
];

List<Override> _shotOverrides({
  CleanJob? job,
  PublishChecklist? checklist,
  PublicLink? link,
  List<JobDocument> docs = _readyDocs,
  List<int>? qrBytes,
}) {
  final target =
      job ?? fixturePendingJobs.items.first.copyWith(status: 'APPROVED');
  return <Override>[
    ...workshopOverrides(),
    cleanJobProvider.overrideWith((ref, id) async => target),
    publishChecklistProvider.overrideWith(
      (ref, id) async => checklist ?? _checklist(ready: true),
    ),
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
    jobQrProvider.overrideWith((ref, id) async => qrBytes ?? _qrFixtureBytes),
    jobDocumentsProvider.overrideWith((ref, id) async => docs),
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
      if (code == 'document') {
        return const <ReferenceRecord>[
          ReferenceRecord(
            code: 'READY',
            labelKey: 'docReady',
            tone: 'success',
            order: 1,
          ),
          ReferenceRecord(
            code: 'FAILED',
            labelKey: 'docFailed',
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
  location: '/workshop/jobs/job-1/publish',
  child: JobPublishPage(jobId: 'job-1'),
);

void main() {
  testWidgets('publish_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(docs: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_390.png'),
    );
  });

  testWidgets('publish_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _shotOverrides(docs: const []),
      messages: _arMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_390_rtl.png'),
    );
  });

  testWidgets('publish_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: _shotOverrides(docs: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_390_200.png'),
    );
  });

  testWidgets('publish_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: _shotOverrides(docs: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_768.png'),
    );
  });

  testWidgets('publish_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: _shotOverrides(docs: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_1024.png'),
    );
  });

  testWidgets('publish_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(docs: const []),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_1440.png'),
    );
  });

  testWidgets('publish_loading', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: <Override>[
        ...workshopOverrides(),
        cleanJobProvider.overrideWith((ref, id) => Completer<CleanJob>().future),
      ],
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_loading.png'),
    );
  });

  testWidgets('publish_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: <Override>[
        ...workshopOverrides(),
        cleanJobProvider.overrideWith(
          (ref, id) => Future<CleanJob>.error(
            const AppFailure(
              code: 'NETWORK',
              messageKey: 'commonLoadFailed',
              statusCode: 503,
            ),
          ),
        ),
      ],
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_error.png'),
    );
  });

  testWidgets('publish_not_ready', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        checklist: _checklist(ready: false),
        docs: const [],
      ),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_not_ready.png'),
    );
  });

  testWidgets('publish_published', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        link: _activeLink,
      ),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_published.png'),
    );
  });

  testWidgets('publish_revoked', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        link: _activeLink.copyWith(
          status: 'REVOKED',
          revocationReason: 'Customer requested replacement link',
        ),
      ),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_revoked.png'),
    );
  });

  testWidgets('publish_documents_failed', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        link: _activeLink,
        docs: const <JobDocument>[
          JobDocument(
            id: 'doc-failed',
            documentTypeCode: 'REPORT_PDF',
            nameEn: 'Customer Inspection Report',
            nameAr: 'تقرير الفحص',
            language: 'en',
            status: 'FAILED',
            bytes: null,
            generatedAt: null,
            error: 'Renderer timeout after 30s',
            downloadUrl: null,
          ),
        ],
      ),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_documents_failed.png'),
    );
  });

  testWidgets('publish_qr_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        link: _activeLink,
      ),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-open-qr-button')));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_qr_sheet.png'),
    );
  });

  testWidgets('publish_revoke_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        link: _activeLink,
      ),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-revoke-button')));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_revoke_sheet.png'),
    );
  });

  testWidgets('publish_qr_unavailable', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        job: fixturePendingJobs.items.first.copyWith(status: 'PUBLISHED'),
        link: _activeLink,
        qrBytes: const <int>[],
      ),
      messages: _enMessages,
      child: _shellHost(),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/publish_qr_unavailable.png'),
    );
  });
}
