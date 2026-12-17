import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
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

const Map<String, String> _arMessages = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الفريق',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'jobsCountSummary': '{total} مهام · {review} بحاجة إلى مراجعة',
  'jobsQueueSubtitle': 'قائمة انتظار المهام',
  'newJob': 'مهمة جديدة',
  'search': 'بحث',
  'filterAll': 'الكل',
  'retry': 'تحديث',
  'retryAction': 'إعادة المحاولة',
  'commonLoadFailed': 'تعذر تحميل المهام.',
  'jobsNoJobsInView': 'لا توجد مهام في هذا العرض',
  'noResults': 'لا توجد نتائج مطابقة.',
  'jobsClearFilters': 'مسح الفلاتر',
  'jobsEmptyFirstUseTitle': 'لا توجد مهام بعد',
  'jobsEmptyFirstUseBody': 'أنشئ أول مهمة لبدء القائمة.',
  'jobsCreateCta': 'إنشاء مهمة',
  'jobsPageRange': '{start}–{end} من {total}',
  'commonPrevious': 'السابق',
  'commonNext': 'التالي',
  'unassigned': 'غير معين',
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
  'statusClosed': 'مغلقة',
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
  testWidgets('jobs_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_390.png'),
    );
  });

  testWidgets('jobs_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: _arMessages,
      overrides: workshopOverrides(activeLanguage: 'ar'),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_390_rtl.png'),
    );
  });

  testWidgets('jobs_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_390_200.png'),
    );
  });

  testWidgets('jobs_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_768.png'),
    );
  });

  testWidgets('jobs_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_1024.png'),
    );
  });

  testWidgets('jobs_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 960),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_1440.png'),
    );
  });

  testWidgets('jobs_loading', (tester) async {
    final pending = Completer<JobPage>();
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith((ref, key) => pending.future),
      ),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_loading.png'),
    );
  });

  testWidgets('jobs_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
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
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_empty.png'),
    );
  });

  testWidgets('jobs_no_results', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: workshopOverrides(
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
      child: const WorkshopAdminHomePage(
        section: WorkshopSection.jobs,
        jobsStatus: 'PENDING_REVIEW',
      ),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_no_results.png'),
    );
  });

  testWidgets('jobs_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: workshopOverrides(
        jobsOverride: cleanJobsProvider.overrideWith(
          (ref, key) => Future<JobPage>.error(Exception('offline')),
        ),
      ),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_error.png'),
    );
  });

  testWidgets('jobs_source_badges_1440', (tester) async {
    final base = fixturePendingJobs.items;
    await pumpShot(
      tester,
      size: const Size(1440, 960),
      messages: _enMessages,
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
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectLater(
      find.byType(WorkshopAdminHomePage),
      matchesGoldenFile('goldens/jobs_source_badges_1440.png'),
    );
  });
}
