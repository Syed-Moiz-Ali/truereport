import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';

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
  'jobsQueueTitle': 'Jobs',
  'jobsSearchHint': 'Search by reference, customer, or vehicle',
  'jobsAllStatuses': 'All',
  'newJob': 'New job',
  'search': 'Search',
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
  'statusRejected': 'Rejected',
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
  'search': 'بحث',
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
  'error': 'تعذر تحميل البيانات',
  'retry': 'إعادة المحاولة',
};

void main() {
  testWidgets('shell_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/shell_390.png');
  });

  testWidgets('shell_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/shell_768.png');
  });

  testWidgets('shell_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectShot(tester, 'goldens/shell_1024.png');
  });

  testWidgets('shell_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 960),
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.jobs),
    );
    await expectShot(tester, 'goldens/shell_1440.png');
  });

  testWidgets('shell_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: _arMessages,
      overrides: workshopOverrides(activeLanguage: 'ar'),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/shell_390_rtl.png');
  });

  // L2-02: bundled-ARB locale goldens (real es/ar strings, not test maps).
  testWidgets('signin_390_es', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('es'),
      size: const Size(390, 844),
      overrides: workshopOverrides(activeLanguage: 'es', signedOut: true),
      child: const WorkshopLoginPage(),
    );
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('es')).signInTitle,
      ),
      findsWidgets,
    );
    await expectShot(tester, 'goldens/signin_390_es.png');
  });

  testWidgets('signin_390_ar', (tester) async {
    await pumpShot(
      tester,
      bundled: true,
      locale: const Locale('ar'),
      size: const Size(390, 844),
      overrides: workshopOverrides(activeLanguage: 'ar', signedOut: true),
      child: const WorkshopLoginPage(),
    );
    expect(
      find.text(
        lookupWorkshopAdminLocalizations(const Locale('ar')).signInTitle,
      ),
      findsWidgets,
    );
    await expectShot(tester, 'goldens/signin_390_ar.png');
  });

  testWidgets('shell_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: _enMessages,
      overrides: workshopOverrides(),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/shell_390_200.png');
  });

  testWidgets('shell_1024_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      locale: const Locale('ar'),
      messages: _arMessages,
      overrides: workshopOverrides(activeLanguage: 'ar'),
      child: const WorkshopAdminHomePage(section: WorkshopSection.overview),
    );
    await expectShot(tester, 'goldens/shell_1024_rtl.png');
  });
}
