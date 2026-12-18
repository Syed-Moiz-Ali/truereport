import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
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
  'dashNeedsYou': 'Needs you',
  'dashFloorLabel': 'On the floor',
  'dashUpdatedAgo': 'Updated {relative}',
  'dashNoData': 'No data',
  'dashNoScoredJobs': 'No scored jobs yet',
  'dashLastDays': 'Last {count} days',
  'dashRange7': '7D',
  'dashRange14': '14D',
  'dashRange30': '30D',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'dashViewAll': 'View all',
  'dashPendingReviews': 'Pending reviews',
  'jobsStatusRejected': 'Rejected',
  'dashDocumentsFailed': 'Documents failed',
  'dashActiveLinks': 'Active public links',
  'dashNothingWaiting': 'Nothing waiting for you',
  'dashboardToday': 'Today',
  'dashFlowCreated': 'Created',
  'dashFlowPublished': 'Published',
  'statusInProgress': 'In progress',
  'statusAssigned': 'Assigned',
  'statusPendingReview': 'Pending review',
  'statusApproved': 'Approved',
  'statusPublished': 'Published',
  'dashFlowTitle': 'Job flow',
  'dashFlowSubtitle': 'Created and published per day',
  'dashFlowEmpty': 'No activity in this range',
  'dashPreviousPeriod': 'vs {count} previous',
  'dashTurnaround': 'Average turnaround',
  'dashScoredJobs': '{count} scored jobs',
  'dashQuality': 'Average score',
  'dashQualityValue': '{score} / 100',
  'dashSafetyCapped': '{count} safety-capped',
  'dashStaffTitle': 'Staff',
  'dashStaffTechnicians': '{count} technicians',
  'dashWithOpenJobs': '{count} with open jobs',
  'dashStaffOpen': '{count} open',
  'dashStaffCompleted': '{count} done',
  'dashStaffEmpty': 'No open assignments',
  'dashCustomersTitle': 'Customers',
  'dashCustomersServed': 'Served',
  'dashCustomersRepeat': 'Repeat',
  'dashCustomersEmpty': 'No customers in this range',
  'dashReportsTitle': 'Reports & delivery',
  'dashReportVersions': 'Report versions',
  'dashPublishedReports': 'Published reports',
  'dashDocumentsReady': 'Documents ready',
  'dashDocumentsTotal': '{ready}/{total} ready',
  'dashRevokedLinks': 'Revoked links',
  'dashExports': 'Exports',
  'dashActivityTitle': 'Recent activity',
  'dashActivityEmpty': 'No activity yet',
  'dashFloorEmpty': 'Floor is empty',
  'dashFloorEmptyBody': 'Create your first inspection job to get started.',
  'dashboardNextUp': 'Next up',
  'signUpSubtitle': 'Start inspecting vehicles with TrueReport\u2019s precision diagnostic suite.',
  'jobsCreateCta': 'Create job',
  'jobsEmptyFirstUseBody': 'Create the first job to start the queue.',
  'invite': 'Invite',
  'staffSubtitle': 'Your workshop team and accounts.',
  'createTemplate': 'Create template',
  'templatesSubtitle': 'Reusable inspection checklists.',
  'close': 'Close',
  'error': 'Could not load data',
  'retry': 'Retry',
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
  'dashNeedsYou': 'يحتاج إليك',
  'dashFloorLabel': 'في الورشة',
  'dashUpdatedAgo': 'تحديث {relative}',
  'dashNoData': 'لا توجد بيانات',
  'dashNoScoredJobs': 'لا توجد مهام مقيمة بعد',
  'dashLastDays': 'آخر {count} أيام',
  'dashRange7': '7 أيام',
  'dashRange14': '14 يوماً',
  'dashRange30': '30 يوماً',
  'dashAgoMinutes': 'منذ {count} د',
  'dashAgoHours': 'منذ {count} س',
  'dashAgoDays': 'منذ {count} ي',
  'dashViewAll': 'عرض الكل',
  'dashPendingReviews': 'بانتظار المراجعة',
  'jobsStatusRejected': 'مرفوض',
  'dashDocumentsFailed': 'مستندات فشلت',
  'dashActiveLinks': 'روابط عامة نشطة',
  'dashNothingWaiting': 'لا توجد مهام بانتظارك',
  'dashboardToday': 'اليوم',
  'dashFlowCreated': 'تم الإنشاء',
  'dashFlowPublished': 'تم النشر',
  'statusInProgress': 'قيد التنفيذ',
  'statusAssigned': 'معين',
  'statusPendingReview': 'بانتظار المراجعة',
  'statusApproved': 'معتمد',
  'statusPublished': 'منشور',
  'dashFlowTitle': 'تدفق المهام',
  'dashFlowSubtitle': 'الإنشاء والنشر يومياً',
  'dashFlowEmpty': 'لا يوجد نشاط في هذا النطاق',
  'dashPreviousPeriod': 'مقابل {count} سابقاً',
  'dashTurnaround': 'متوسط الإنجاز',
  'dashScoredJobs': '{count} مهام مقيمة',
  'dashQuality': 'متوسط التقييم',
  'dashQualityValue': '{score} / 100',
  'dashSafetyCapped': '{count} مقيدة بالسلامة',
  'dashStaffTitle': 'الفريق',
  'dashStaffTechnicians': '{count} فنيين',
  'dashWithOpenJobs': '{count} بمهام مفتوحة',
  'dashStaffOpen': '{count} مفتوحة',
  'dashStaffCompleted': '{count} منجزة',
  'dashStaffEmpty': 'لا توجد مهام مفتوحة',
  'dashCustomersTitle': 'العملاء',
  'dashCustomersServed': 'تمت خدمتهم',
  'dashCustomersRepeat': 'متكررون',
  'dashCustomersEmpty': 'لا يوجد عملاء في هذا النطاق',
  'dashReportsTitle': 'التقارير والتسليم',
  'dashReportVersions': 'إصدارات التقارير',
  'dashPublishedReports': 'تقارير منشورة',
  'dashDocumentsReady': 'مستندات جاهزة',
  'dashDocumentsTotal': '{ready}/{total} جاهز',
  'dashRevokedLinks': 'روابط ملغاة',
  'dashExports': 'الصادرات',
  'dashActivityTitle': 'النشاط الأخير',
  'dashActivityEmpty': 'لا يوجد نشاط بعد',
  'dashFloorEmpty': 'لا توجد مهام بعد',
  'dashFloorEmptyBody': 'أنشئ أول مهمة فحص للبدء.',
  'dashboardNextUp': 'التالي',
  'signUpSubtitle':
      'ابدأ بفحص المركبات مع جناح التشخيص الدقيق الخاص بـ TrueReport.',
  'jobsCreateCta': 'إنشاء مهمة',
  'jobsEmptyFirstUseBody': 'أنشئ أول مهمة لبدء قائمة الانتظار.',
  'invite': 'دعوة',
  'staffSubtitle': 'فريق ورشتك وحساباتها.',
  'createTemplate': 'إنشاء قالب',
  'templatesSubtitle': 'قوائم فحص قابلة لإعادة الاستخدام.',
  'close': 'إغلاق',
  'error': 'تعذر تحميل البيانات',
  'retry': 'إعادة المحاولة',
};

void main() {
  for (final entry in const <int, Size>{
    390: Size(390, 844),
    768: Size(768, 1024),
    1024: Size(1024, 900),
    1440: Size(1440, 960),
  }.entries) {
    testWidgets('overview_${entry.key}', (tester) async {
      await pumpShot(
        tester,
        size: entry.value,
        messages: _enMessages,
        overrides: workshopOverrides(),
        child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
      );
      await expectShot(tester, 'goldens/overview_${entry.key}.png');
    });
  }

  // L2-02: bundled-ARB Arabic overview at desktop width (real ar strings,
  // not the hand-written _arMessages map above).
  testWidgets('overview_1440_ar', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('ar'),
      size: const Size(1440, 960),
      overrides: workshopOverrides(activeLanguage: 'ar'),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('ar')).dashNeedsYou,
      ),
      findsWidgets,
    );
    await expectShot(tester, 'goldens/overview_1440_ar.png');
  });

  testWidgets('overview_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: _arMessages,
      overrides: workshopOverrides(activeLanguage: 'ar'),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/overview_390_rtl.png');
  });

  testWidgets('overview_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/overview_390_200.png');
  });

  testWidgets('overview_loading', (tester) async {
    final completer = Completer<CleanJobCounts>();
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: workshopOverrides(
        countsOverride: cleanJobCountsProvider.overrideWith(
          (ref) => completer.future,
        ),
      ),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/overview_loading.png');
  });

  testWidgets('overview_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: workshopOverrides(counts: fixtureEmptyCounts),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/overview_empty.png');
  });

  testWidgets('overview_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      messages: _enMessages,
      overrides: workshopOverrides(
        countsOverride: cleanJobCountsProvider.overrideWith((ref) async {
          throw Exception('network error');
        }),
      ),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/overview_error.png');
  });
}
