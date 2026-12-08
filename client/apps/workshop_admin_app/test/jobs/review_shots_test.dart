import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/jobs/review/job_review_page.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

class _ConflictApi implements AdminApi {
  @override
  Future<CleanJob> approveJob(
    String jobId, {
    String? reason,
    String? safetyCapReason,
    int? version,
  }) async {
    throw const AppFailure(
      code: 'JOB_VERSION_CONFLICT',
      messageKey: 'jobsConflictReload',
      statusCode: 409,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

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
  'commonLoadFailed': 'Could not load job.',
  'commonNotAvailable': '—',
  'retryAction': 'Retry',
  'refresh': 'Refresh',
  'jobsRecordReviewAndDecide': 'Review & decide',
  'jobsRecordAssessed': '{assessed} / {total} assessed',
  'jobsRecordScore': '{score}/100',
  'jobsRecordPhotoOne': '{count} photo',
  'jobsRecordPhotoMany': '{count} photos',
  'jobsRecordVideoOne': '{count} video',
  'jobsRecordVideoMany': '{count} videos',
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
  'jobsSafetyCapPreview': 'Safety cap preview',
  'consentPublicLink': 'Customer consent for public link',
  'consentGranted': 'Granted',
  'consentNotGranted': 'Public-link consent is not recorded.',
  'jobsConsentGrant': 'Record consent',
  'findings': 'Findings',
  'jobsNoFindings': 'No findings',
  'statusPendingReview': 'Pending review',
  'statusApproved': 'Approved',
  'findingPass': 'Pass',
  'findingFail': 'Fail',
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
  'commonLoadFailed': 'تعذر تحميل المهمة.',
  'commonNotAvailable': '—',
  'retryAction': 'إعادة المحاولة',
  'refresh': 'تحديث',
  'jobsRecordReviewAndDecide': 'مراجعة واعتماد',
  'jobsRecordAssessed': '{assessed} / {total} تم تقييمها',
  'jobsRecordScore': '{score}/100',
  'jobsRecordPhotoOne': '{count} صورة',
  'jobsRecordPhotoMany': '{count} صور',
  'jobsRecordVideoOne': '{count} فيديو',
  'jobsRecordVideoMany': '{count} مقاطع فيديو',
  'jobsReviewTitle': 'المراجعة',
  'jobsReviewApprove': 'اعتماد',
  'jobsReviewReject': 'رفض',
  'jobsReviewReasonRequired': 'سبب الرفض مطلوب.',
  'jobsReviewApproveBody':
      'الاعتماد ينقل هذه المهمة إلى معتمدة لتصبح جاهزة للنشر للعميل.',
  'jobsReviewNoOutcomes': 'لا توجد قرارات مراجعة متاحة لهذه المهمة حالياً.',
  'jobsReviewComment': 'تعليق',
  'jobsApproveReasonOptional': 'سبب الاعتماد (اختياري)',
  'jobsRejectReason': 'سبب الرفض',
  'jobsRejectHint':
      'سجل سبباً وملاحظات على البنود. يمكن للمسؤول إعادة فتح المهمة للتصحيح.',
  'jobsItemChanges': 'إضافة ملاحظات على البنود',
  'reviewAndFinalize': 'المراجعة والقرار',
  'jobsNotScored': 'لم يتم التقييم بعد',
  'jobsNotEditable': 'لا يمكن تعديل هذه المهمة في حالتها الحالية.',
  'jobsNoVersion': 'أعد تحميل المهمة قبل إرسال القرار.',
  'jobsConflictReload': 'تم تحديث هذه المهمة من مكان آخر. أعد التحميل للمتابعة.',
  'jobsSafetyCapPreview': 'معاينة حد السلامة',
  'consentPublicLink': 'موافقة العميل على الرابط العام',
  'consentGranted': 'تمت الموافقة',
  'consentNotGranted': 'لم تُسجل موافقة الرابط العام.',
  'jobsConsentGrant': 'تسجيل الموافقة',
  'findings': 'النتائج',
  'jobsNoFindings': 'لا توجد نتائج',
  'statusPendingReview': 'بانتظار المراجعة',
  'statusApproved': 'معتمدة',
  'findingPass': 'ناجح',
  'findingFail': 'راسب',
};

const JobReview _fixtureReview = JobReview(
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
      issueValues: <String, dynamic>{},
    ),
    ReviewFinding(
      itemVersionId: 'iv-2',
      stableCode: 'ENGINE_OIL',
      label: 'Engine oil & filter',
      resultCode: 'PASS',
      score: 100,
      evidencePhotos: <dynamic>[],
      evidenceVideos: <dynamic>[],
      signaturePresent: true,
      completedAt: '2026-12-08T09:35:00Z',
      issueValues: <String, dynamic>{},
    ),
  ],
  allowedActions: <JobAction>[
    JobAction(code: 'APPROVE', tone: 'success'),
    JobAction(code: 'REJECT', tone: 'danger', dangerous: true),
  ],
);

List<Override> _shotOverrides({
  CleanJob? job,
  JobReview review = _fixtureReview,
  AdminApi? api,
}) {
  final target = job ?? fixturePendingJobs.items.first;
  return <Override>[
    ...workshopOverrides(),
    if (api != null) adminApiProvider.overrideWithValue(api),
    cleanJobProvider.overrideWith((ref, id) async => target),
    jobReviewProvider.overrideWith((ref, id) async => review),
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

Widget _shellHost() => const WorkshopAdminShell(
  location: '/workshop/jobs/job-1/review',
  child: JobReviewPage(jobId: 'job-1'),
);

void main() {
  testWidgets('review_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_390.png'),
    );
  });

  testWidgets('review_390_rtl', (tester) async {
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
      matchesGoldenFile('goldens/review_390_rtl.png'),
    );
  });

  testWidgets('review_390_200', (tester) async {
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
      matchesGoldenFile('goldens/review_390_200.png'),
    );
  });

  testWidgets('review_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_768.png'),
    );
  });

  testWidgets('review_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_1024.png'),
    );
  });

  testWidgets('review_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_1440.png'),
    );
  });

  testWidgets('review_loading', (tester) async {
    final pending = Completer<CleanJob>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: <Override>[
        ...workshopOverrides(),
        cleanJobProvider.overrideWith((ref, id) => pending.future),
        jobReviewProvider.overrideWith((ref, id) => Completer<JobReview>().future),
      ],
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_loading.png'),
    );
  });

  testWidgets('review_error', (tester) async {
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
      matchesGoldenFile('goldens/review_error.png'),
    );
  });

  testWidgets('review_read_only', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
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
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_read_only.png'),
    );
  });

  testWidgets('review_consent_missing', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        job: fixturePendingJobs.items.first.copyWith(consentGranted: false),
      ),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_consent_missing.png'),
    );
  });

  testWidgets('review_conflict', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(api: _ConflictApi()),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.tap(find.byKey(const Key('jobs-approve-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-sheet-approve-confirm')));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_conflict.png'),
    );
  });

  testWidgets('review_reject_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.tap(find.byKey(const Key('jobs-reject-button')));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_reject_sheet.png'),
    );
  });

  testWidgets('review_390_reject_feedback', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.tap(find.byKey(const Key('jobs-reject-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-sheet-feedback-toggle')));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_390_reject_feedback.png'),
    );
  });

  testWidgets('review_1440_decision', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/review_1440_decision.png'),
    );
  });
}
