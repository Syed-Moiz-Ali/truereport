import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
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
  'commonLoadFailed': 'تعذر تحميل المهمة.',
  'commonNotAvailable': '—',
  'retryAction': 'إعادة المحاولة',
  'jobDetailMoreActions': 'المزيد من الإجراءات',
  'jobsNotFound': 'هذه المهمة لم تعد موجودة.',
  'jobsRecordBackToJobs': 'العودة إلى المهام',
  'jobsRecordReviewAndDecide': 'مراجعة واتخاذ قرار',
  'jobsRecordSubmissions': 'الإرسالات',
  'jobsRecordRevision': 'المراجعة {number}',
  'jobsRecordAssessed': 'تم تقييم {assessed} / {total}',
  'jobsRecordReportAndLink': 'التقرير والرابط',
  'jobsRecordOpenReport': 'فتح التقرير',
  'jobsRecordDocuments': 'المستندات',
  'jobsRecordScore': '{score}/100',
  'jobsRecordStepOf': 'الخطوة {current} من {total} · {label}',
  'jobsRecordPhotoOne': '{count} صورة',
  'jobsRecordPhotoMany': '{count} صور',
  'jobsRecordVideoOne': '{count} فيديو',
  'jobsRecordVideoMany': '{count} مقاطع فيديو',
  'jobsRecordShowAll': 'عرض الكل {count}',
  'jobsAwaitingSubmission': 'بانتظار الإرسال',
  'jobsAwaitingSubmissionBody': 'لم يرسل الفني النتائج بعد.',
  'jobsNotScored': 'غير مقيم بعد',
  'jobsReviewStatus': 'المراجعة',
  'jobsPublicationStatus': 'النشر',
  'jobsVin': 'رقم الهيكل',
  'jobsOdometer': 'العداد',
  'jobsCustomer': 'العميل',
  'jobsTechnician': 'الفني',
  'scheduledAt': 'الموعد',
  'jobsFieldPreferredLanguage': 'اللغة المفضلة',
  'status': 'الحالة',
  'findings': 'النتائج',
  'jobsNoFindings': 'لا توجد نتائج',
  'jobsHistory': 'الجدول الزمني',
  'jobsLoadMore': 'تحميل المزيد',
  'unassigned': 'غير معين',
  'reportVersionLabel': 'إصدار التقرير',
  'dashAgoMinutes': 'منذ {count} د',
  'dashAgoHours': 'منذ {count} س',
  'dashAgoDays': 'منذ {count} ي',
  'statusDraft': 'مسودة',
  'statusScheduled': 'مجدولة',
  'statusAssigned': 'معينة',
  'statusInProgress': 'قيد التنفيذ',
  'statusPendingReview': 'بانتظار المراجعة',
  'statusApproved': 'معتمدة',
  'statusPublished': 'منشورة',
  'statusRejected': 'مرفوضة',
  'statusCancelled': 'ملغاة',
};

CleanJob _fixtureJob(String status, {String? cancelReason}) {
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
    vehicleVin: 'JTMHY7AJ9P4012345',
    vehicleMake: base.vehicleMake,
    vehicleModel: base.vehicleModel,
    vehicleYear: base.vehicleYear,
    vehiclePlate: base.vehiclePlate,
    odometerValue: 42500,
    odometerUnit: 'km',
    transmission: base.transmission,
    fuelType: base.fuelType,
    preferredLanguage: 'en',
    scheduledAt: base.scheduledAt,
    startedAt: base.startedAt,
    completedAt: base.completedAt,
    approvedAt: base.approvedAt,
    publishedAt: base.publishedAt,
    cancelledAt: base.cancelledAt,
    approvedBy: base.approvedBy,
    cancelledBy: base.cancelledBy,
    cancelReason: cancelReason,
    score: 84,
    gradeCode: 'B',
    safetyCapApplied: false,
    safetyCapReason: null,
    consentGranted: true,
    createdAt: base.createdAt,
    updatedAt: base.updatedAt,
    version: 1,
    allowedActions: status == 'REJECTED'
        ? const [JobAction(code: 'REOPEN', labelKey: 'actionReopen')]
        : const [
            JobAction(code: 'REVIEW'),
            JobAction(code: 'CANCEL', dangerous: true),
          ],
  );
}

List<Override> _recordShotOverrides({
  String activeLanguage = 'en',
  String status = 'PENDING_REVIEW',
  String? cancelReason,
  bool noReview = false,
  Override? jobOverride,
}) {
  return <Override>[
    ...workshopOverrides(activeLanguage: activeLanguage),
    jobOverride ??
        cleanJobProvider('job-1').overrideWith(
          (ref) async => _fixtureJob(status, cancelReason: cancelReason),
        ),
    jobReviewProvider('job-1').overrideWith(
      (ref) async => noReview
          ? const JobReview(
              jobId: 'job-1',
              status: 'IN_PROGRESS',
              itemsAssessed: 0,
              itemsTotal: 12,
              scorePreview: null,
              gradePreview: null,
              safetyCapPreview: null,
              findings: <ReviewFinding>[],
            )
          : const JobReview(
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
                    {'id': 'p1', 'type': 'PHOTO'},
                  ],
                  evidenceVideos: <dynamic>[],
                  signaturePresent: false,
                  completedAt: null,
                  issueValues: <String, dynamic>{},
                ),
                ReviewFinding(
                  itemVersionId: 'item-2',
                  stableCode: 'ENGINE_OIL',
                  label: 'Engine oil & filter',
                  resultCode: 'PASS',
                  score: 100,
                  evidencePhotos: <dynamic>[],
                  evidenceVideos: <dynamic>[],
                  signaturePresent: false,
                  completedAt: null,
                  issueValues: <String, dynamic>{},
                ),
              ],
            ),
    ),
    jobAssignmentsProvider('job-1').overrideWith(
      (ref) async => <JobAssignment>[
        JobAssignment(
          id: 'asg-1',
          technicianId: 'tech-1',
          assignedBy: 'Tariq Haddad',
          assignedAt: DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 3))
              .toIso8601String(),
          unassignedAt: null,
          reason: 'Initial dispatch',
        ),
      ],
    ),
    jobSubmissionsProvider('job-1').overrideWith(
      (ref) async => noReview
          ? const <SubmissionRevision>[]
          : <SubmissionRevision>[
              SubmissionRevision(
                revision: 1,
                hash: 'a1b2c3d4e5f6',
                submittedAt: DateTime.now()
                    .toUtc()
                    .subtract(const Duration(minutes: 15))
                    .toIso8601String(),
                score: 84,
                grade: 'B',
                findings: const [],
              ),
            ],
    ),
    jobHistoryPageProvider.overrideWith(
      (ref, query) async => query.page == 0
          ? <JobHistoryEvent>[
              JobHistoryEvent(
                fromStatus: 'IN_PROGRESS',
                toStatus: 'PENDING_REVIEW',
                actorName: 'Tariq Haddad',
                occurredAt: DateTime.now()
                    .toUtc()
                    .subtract(const Duration(minutes: 15))
                    .toIso8601String(),
                reason: null,
              ),
            ]
          : const <JobHistoryEvent>[],
    ),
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
        version: 1,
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
        snapshotHash: 'a1b2c3d4',
      ),
    ),
  ];
}

Widget _shellRecord({String jobId = 'job-1'}) => WorkshopAdminShell(
  location: '/workshop/jobs/$jobId',
  child: JobRecordPage(jobId: jobId),
);

void main() {
  testWidgets('record_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: _enMessages,
      overrides: _recordShotOverrides(),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_390.png'),
    );
  });

  testWidgets('record_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: _arMessages,
      overrides: _recordShotOverrides(activeLanguage: 'ar'),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_390_rtl.png'),
    );
  });

  testWidgets('record_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: _enMessages,
      overrides: _recordShotOverrides(),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_390_200.png'),
    );
  });

  testWidgets('record_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      messages: _enMessages,
      overrides: _recordShotOverrides(),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_768.png'),
    );
  });

  testWidgets('record_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      messages: _enMessages,
      overrides: _recordShotOverrides(),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_1024.png'),
    );
  });

  testWidgets('record_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 960),
      messages: _enMessages,
      overrides: _recordShotOverrides(),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_1440.png'),
    );
  });

  testWidgets('record_loading', (tester) async {
    final pending = Completer<CleanJob>();
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: _recordShotOverrides(
        jobOverride: cleanJobProvider('job-1').overrideWith((ref) => pending.future),
      ),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_loading.png'),
    );
  });

  testWidgets('record_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: _recordShotOverrides(
        jobOverride: cleanJobProvider('job-1').overrideWith(
          (ref) => Future<CleanJob>.error(Exception('offline')),
        ),
      ),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_error.png'),
    );
  });

  testWidgets('record_not_found', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: _recordShotOverrides(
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
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_not_found.png'),
    );
  });

  testWidgets('record_no_review', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: _recordShotOverrides(status: 'IN_PROGRESS', noReview: true),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_no_review.png'),
    );
  });

  testWidgets('record_rejected', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: _recordShotOverrides(
        status: 'REJECTED',
        cancelReason: 'Brake pad photo is out of focus.',
      ),
      child: _shellRecord(),
    );
    await expectLater(
      find.byType(WorkshopAdminShell),
      matchesGoldenFile('goldens/record_rejected.png'),
    );
  });

  testWidgets('record_390_status_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: _enMessages,
      overrides: _recordShotOverrides(),
      child: _shellRecord(),
    );
    final strip = find.byKey(const Key('record-status-strip'));
    await tester.scrollUntilVisible(
      strip,
      300,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(strip);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/record_390_status_sheet.png'),
    );
  });
}
