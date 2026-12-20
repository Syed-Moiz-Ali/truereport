import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/staff/staff_dossier_page.dart';
import 'package:workshop_admin_app/src/models.dart';

import 'overrides.dart';
import 'shot.dart';

const Map<String, String> transferMessages = <String, String>{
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
  'save': 'Save',
  'create': 'Create',
  'retryAction': 'Retry',
  'search': 'Search',
  'filterAll': 'All',
  'role': 'Role',
  'status': 'Status',
  'details': 'Details',
  'commonLoadFailed': 'Could not load.',
  'jobsClearFilters': 'Clear filters',
  'jobsChangeReason': 'Reason',
  'noTechnicians': 'No staff members yet.',
  'fullNameLabel': 'Full name',
  'fullNameHint': 'Full name',
  'emailLabel': 'Email',
  'technicianEmailHint': 'name@workshop.com',
  'temporaryPassword': 'Password',
  'confirmPasswordLabel': 'Confirm password',
  'passwordPolicy': '12-128 chars with upper, lower, digit, symbol.',
  'staffResetPassword': 'Reset password',
  'deactivate': 'Deactivate',
  'reactivate': 'Reactivate',
  'staffTitle': 'Staff',
  'staffCountSummary': '{count} members · {active} active',
  'staffNoResults': 'No staff match these filters',
  'staffAdd': 'Add staff',
  'staffAccess': 'Access',
  'staffCredentials': 'Credentials',
  'staffLifecycle': 'Lifecycle',
  'staffSelfNote': 'You cannot deactivate your own account.',
  'roleTechnician': 'Technician',
  'roleWorkshopAdmin': 'Workshop Admin',
  'statusActive': 'Active',
  'statusDisabled': 'Disabled',
  'transfer': 'Transfer',
  'wsBranch': 'Branch',
  'field.reason': 'Reason',
  'commonReasonRequired': 'A reason is required.',
  'assignedJobs': 'Assigned jobs',
  'dashStaffOpen': '{count} open',
  'dashGroupCountInBay': '{count} in progress',
  'dashGroupCountPending': '{count} pending review',
  'dashUpdatedAgo': 'Updated {relative}',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'dashStaffEmpty': 'No open assignments',
  'dashDecisionWaiting': '{count} are waiting for your decision',
  'auditHistory': 'Audit history',
  'jobsHistory': 'Job activity',
  'offlineBanner': 'Offline. Work will be saved on this phone.',
  'contentSaved': 'Content saved',
  'actionFailed': 'Action failed',
  'done': 'Done',
  'empty.search': 'No results',
  'validation.requiredField': 'This field is required.',
};

const Map<String, String> transferMessagesAr = <String, String>{
  'staffTab': 'الفريق',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'commonBack': 'رجوع',
  'cancel': 'إلغاء',
  'retryAction': 'إعادة المحاولة',
  'commonLoadFailed': 'تعذر التحميل.',
  'staffTitle': 'الفريق',
  'staffCountSummary': '{count} أعضاء · {active} نشط',
  'staffAdd': 'إضافة عضو',
  'staffAccess': 'الوصول',
  'staffCredentials': 'بيانات الدخول',
  'staffLifecycle': 'دورة الحساب',
  'staffSelfNote': 'لا يمكنك تعطيل حسابك.',
  'staffResetPassword': 'إعادة تعيين كلمة المرور',
  'roleTechnician': 'فني',
  'roleWorkshopAdmin': 'مدير الورشة',
  'statusActive': 'نشط',
  'statusDisabled': 'معطل',
  'transfer': 'التحويل',
  'wsBranch': 'الفرع',
  'field.reason': 'السبب',
  'commonReasonRequired': 'السبب مطلوب.',
  'assignedJobs': 'المهام المسندة',
  'dashStaffOpen': '{count} مفتوحة',
  'dashGroupCountInBay': '{count} قيد التنفيذ',
  'dashGroupCountPending': '{count} بانتظار المراجعة',
  'dashUpdatedAgo': 'آخر تحديث {relative}',
  'dashAgoMinutes': 'قبل {count} دقيقة',
  'dashAgoHours': 'قبل {count} ساعة',
  'dashAgoDays': 'قبل {count} يوم',
  'dashStaffEmpty': 'لا توجد مهام مفتوحة',
  'dashDecisionWaiting': '{count} بانتظار قرارك',
  'auditHistory': 'سجل التدقيق',
  'jobsHistory': 'نشاط المهام',
  'offlineBanner': 'دون اتصال. سيُحفظ العمل على هذا الجهاز.',
  'contentSaved': 'تم الحفظ',
  'actionFailed': 'فشل الإجراء',
  'done': 'تم',
  'empty.search': 'لا نتائج',
  'validation.requiredField': 'هذا الحقل مطلوب.',
};

const List<StaffMember> transferMembers = <StaffMember>[
  StaffMember(
    userId: 'tech-1',
    displayName: 'Tariq Hassan',
    emailMasked: 't***@alrashid.ae',
    role: 'TECHNICIAN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'admin-1',
    displayName: 'Nora Al Mansoor',
    emailMasked: 'n***@alrashid.ae',
    role: 'WORKSHOP_ADMIN',
    status: 'ACTIVE',
  ),
];

const TransferSummary fixtureTransferSummary = TransferSummary(
  userId: 'tech-1',
  displayName: 'Tariq Hassan',
  currentWorkshopId: 'ws-1',
  currentWorkshopName: 'Al Rashid Motors — Dubai',
  openJobs: 2,
  inProgressJobs: 1,
  pendingReviewJobs: 1,
  lastActivityAt: '2026-12-19T10:00:00',
);

const TransferSummary fixtureTransferQuietSummary = TransferSummary(
  userId: 'tech-1',
  displayName: 'Tariq Hassan',
  currentWorkshopId: 'ws-1',
  currentWorkshopName: 'Al Rashid Motors — Dubai',
  openJobs: 0,
  inProgressJobs: 0,
  pendingReviewJobs: 0,
);

const List<TransferBranch> fixtureTransferBranches = <TransferBranch>[
  TransferBranch(id: 'ws-1', name: 'Al Rashid Motors — Dubai'),
  TransferBranch(id: 'branch-2', name: 'Al Rashid Motors — Marina'),
];

class TransferApi implements AdminApi {
  TransferApi({
    TransferSummary? summary,
    List<TransferBranch>? branches,
    this.summaryBuilder,
    this.transferError,
  }) : summary = summary ?? fixtureTransferSummary,
       branches = branches ?? fixtureTransferBranches;

  final TransferSummary summary;
  final List<TransferBranch> branches;
  final Future<TransferSummary> Function()? summaryBuilder;
  final Object? transferError;
  final List<({String userId, String workshopId, String reason})> calls =
      <({String userId, String workshopId, String reason})>[];

  @override
  Future<List<TransferBranch>> transferBranches() async => branches;

  @override
  Future<TransferSummary> transferSummary(String userId) =>
      summaryBuilder?.call() ?? Future<TransferSummary>.value(summary);

  @override
  Future<PlatformAccount> transferStaff(
    String userId,
    String workshopId,
    String reason,
  ) async {
    calls.add((userId: userId, workshopId: workshopId, reason: reason));
    if (transferError != null) throw transferError!;
    return const PlatformAccount(
      userId: 'tech-1',
      displayName: 'Tariq Hassan',
      email: 't@alrashid.ae',
      emailMasked: 't***@alrashid.ae',
      role: 'TECHNICIAN',
      status: 'ACTIVE',
      workshopId: 'branch-2',
      primary: true,
      invitationExpiresAt: null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Future<TransferApi> pumpTransferDossier(
  WidgetTester tester, {
  String memberId = 'tech-1',
  TransferApi? api,
  Size size = const Size(1440, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Map<String, String>? messages,
}) async {
  final transferApi = api ?? TransferApi();
  await pumpShot(
    tester,
    size: size,
    locale: locale,
    textScale: textScale,
    messages: messages ?? transferMessages,
    overrides: <Override>[
      ...workshopOverrides(
        workshopSettingsOverride: workshopSettingsProvider.overrideWith(
          (ref) async => const WorkshopSettings(technicianCreateJobs: true),
        ),
      ),
      adminApiProvider.overrideWithValue(transferApi),
      staffProvider.overrideWith((ref) async => transferMembers),
      enumsProvider.overrideWith((ref, code) async => const []),
      statusesProvider.overrideWith((ref, code) async => const []),
    ],
    child: WorkshopAdminShell(
      location: '/workshop/staff/$memberId',
      child: StaffDossierPage(memberId: memberId),
    ),
  );
  return transferApi;
}

Future<void> openTransferSheet(WidgetTester tester) async {
  final button = find.byKey(const Key('staff-transfer-tech-1'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}
