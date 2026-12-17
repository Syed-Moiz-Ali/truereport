import 'package:workshop_admin_app/src/features/settings/billing/billing_models.dart';

/// Fixed, non-relative dates so billing goldens are stable on any run day.
final DateTime billingPeriodStart = DateTime(2026, 12, 1);
final DateTime billingPeriodEnd = DateTime(2026, 12, 31);
final DateTime billingTrialEnd = DateTime(2026, 12, 24);

BillingSummary billingSummaryFixture({
  String status = 'ACTIVE',
  bool blocked = false,
  DateTime? trialEndsAt,
  DateTime? graceEndsAt,
  int seatsUsed = 3,
  int jobsUsed = 42,
}) {
  return BillingSummary(
    organisationId: 'org-1',
    status: status,
    currentPeriodStart: billingPeriodStart,
    currentPeriodEnd: billingPeriodEnd,
    trialEndsAt: trialEndsAt,
    graceEndsAt: graceEndsAt,
    blocked: blocked,
    plan: const BillingPlan(
      id: 'plan-1',
      code: 'GROWTH',
      name: 'Growth',
      priceMinor: 44900,
      currency: 'AED',
      vatRateBps: 500,
      includedSeats: 25,
      includedBranches: 5,
      includedJobsMonthly: 1000,
      storageSoftBytes: 53687091200,
      deliveriesSoftMonthly: 2500,
    ),
    usage: BillingUsage(
      seatsUsed: seatsUsed,
      jobsUsed: jobsUsed,
      deliveriesSent: 12,
      storageBytes: 1048576,
      jobsOverage: 0,
      estimatedOverageMinor: 0,
    ),
  );
}

BillingInvoicePage billingInvoicesFixture({bool empty = false}) {
  if (empty) {
    return const BillingInvoicePage(
      items: <BillingInvoice>[],
      total: 0,
      page: 0,
      size: 20,
    );
  }
  return BillingInvoicePage(
    items: <BillingInvoice>[
      BillingInvoice(
        id: 'inv-1',
        number: 'INV-2026-000123',
        status: 'ISSUED',
        totalMinor: 15645,
        vatMinor: 745,
        currency: 'AED',
        periodStart: billingPeriodStart,
        periodEnd: billingPeriodEnd,
        issuedAt: billingPeriodStart,
        dueAt: billingPeriodEnd,
        paidAt: null,
        createdAt: billingPeriodStart,
      ),
      BillingInvoice(
        id: 'inv-2',
        number: 'INV-2026-000122',
        status: 'PAID',
        totalMinor: 14900,
        vatMinor: 710,
        currency: 'AED',
        periodStart: DateTime(2026, 11, 1),
        periodEnd: DateTime(2026, 11, 30),
        issuedAt: DateTime(2026, 11, 1),
        dueAt: DateTime(2026, 11, 30),
        paidAt: DateTime(2026, 11, 20),
        createdAt: DateTime(2026, 11, 1),
      ),
      BillingInvoice(
        id: 'inv-3',
        number: null,
        status: 'DRAFT',
        totalMinor: 46345,
        vatMinor: 2207,
        currency: 'AED',
        periodStart: billingPeriodStart,
        periodEnd: billingPeriodEnd,
        issuedAt: null,
        dueAt: null,
        paidAt: null,
        createdAt: billingPeriodStart,
      ),
    ],
    total: 3,
    page: 0,
    size: 20,
  );
}

/// English copy for the keys the billing screen resolves (bundled-mode maps in
/// widget tests; the golden harness passes these instead of the ARB).
const Map<String, String> billingMessagesEn = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'workshopAdminTitle': 'Workshop Admin',
  'wsCapacity': 'Capacity',
  'progress': 'Progress',
  'wsStaff': 'Staff',
  'jobsDocumentsTitle': 'Documents',
  'jobsDocumentsEmpty': 'No documents yet',
  'downloadPdf': 'Download PDF',
  'pdfBytesSaved': 'PDF saved',
  'actionFailed': 'Action failed',
  'commonLoadFailed': 'Could not load. Try again.',
  'retry': 'Retry',
  'commonBack': 'Back',
  'lockedByPlatform': 'Locked by platform',
  'active': 'Active',
  'unhealthy': 'Issues found',
  'blocked': 'Blocked',
  'disabled': 'Disabled',
  'draft': 'Draft',
  'pendingApproval': 'Pending approval',
  'finalized': 'Finalized',
  'statusCancelled': 'Cancelled',
};

const Map<String, String> billingMessagesAr = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الموظفون',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'workshopAdminTitle': 'مدير الورشة',
  'wsCapacity': 'السعة',
  'progress': 'التقدم',
  'wsStaff': 'الموظفون',
  'jobsDocumentsTitle': 'المستندات',
  'jobsDocumentsEmpty': 'لا مستندات بعد',
  'downloadPdf': 'تنزيل PDF',
  'pdfBytesSaved': 'تم حفظ PDF',
  'actionFailed': 'فشل الإجراء',
  'commonLoadFailed': 'تعذر التحميل. حاول مجدداً.',
  'retry': 'إعادة المحاولة',
  'commonBack': 'رجوع',
  'lockedByPlatform': 'مقفل من المنصة',
  'active': 'نشط',
  'unhealthy': 'توجد مشكلات',
  'blocked': 'محظور',
  'disabled': 'معطل',
  'draft': 'مسودة',
  'pendingApproval': 'بانتظار الموافقة',
  'finalized': 'نهائي',
  'statusCancelled': 'ملغاة',
};
