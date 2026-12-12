import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/jobs/setup/job_setup_page.dart';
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
  'commonYes': 'Yes',
  'retryAction': 'Retry',
  'save': 'Save',
  'assign': 'Assign',
  'requiredField': 'This field is required.',
  'jobsReschedule': 'Reschedule',
  'jobsPickDateTime': 'Pick date',
  'jobsClearSchedule': 'Clear schedule',
  'jobsSetupTitle': 'New job',
  'jobsSetupEditTitle': 'Edit job',
  'jobsSetupCustomer': 'Customer',
  'jobsSetupVehicle': 'Vehicle',
  'jobsSetupInspection': 'Inspection',
  'jobsSetupAssignment': 'Assignment & schedule',
  'jobsSetupReview': 'Review',
  'jobsSetupCreate': 'Create job',
  'jobsSetupSave': 'Save changes',
  'jobsSetupStartNow': 'Start immediately',
  'jobsSetupScheduled': 'Scheduled',
  'jobsSetupSummary': 'Job summary',
  'customerName': 'Customer name',
  'fullNameHint': 'Full name',
  'customerPhone': 'Customer phone',
  'contactPhone': 'Phone',
  'customerEmail': 'Customer email',
  'email': 'Email',
  'vehicleMake': 'Vehicle make',
  'vehicleModel': 'Vehicle model',
  'vehicleYear': 'Vehicle year',
  'vehiclePlate': 'Plate',
  'vehicleVin': 'VIN',
  'jobsSetupVinHelper': 'Optional - 17 characters if entered',
  'jobsFieldOdometer': 'Odometer',
  'jobsFieldOdometerUnit': 'Odometer unit',
  'jobsFieldTransmission': 'Transmission',
  'jobsFieldFuelType': 'Fuel type',
  'jobsTemplatesAvailable': 'Select template',
  'technicianItemsCount': '{count} items',
  'jobsSelectTechnician': 'Technician',
  'jobsAssignLater': 'Unassigned',
  'jobsWhenTitle': 'Schedule',
  'jobsDurationMinutes': 'Duration (min)',
  'jobsFieldPreferredLanguage': 'Preferred language',
  'consentPublicLink': 'Customer consent for public link',
  'consentGranted': 'Granted',
  'consentNotGranted': 'Not recorded',
  'jobsCustomer': 'Customer',
  'jobsVehicle': 'Vehicle',
  'jobsTechnician': 'Technician',
  'statusDraft': 'Draft',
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
  'commonYes': 'نعم',
  'retryAction': 'إعادة المحاولة',
  'save': 'حفظ',
  'assign': 'تعيين',
  'requiredField': 'هذا الحقل مطلوب.',
  'jobsReschedule': 'إعادة الجدولة',
  'jobsSetupTitle': 'مهمة جديدة',
  'jobsSetupEditTitle': 'تعديل المهمة',
  'jobsSetupCustomer': 'العميل',
  'jobsSetupVehicle': 'المركبة',
  'jobsSetupInspection': 'الفحص',
  'jobsSetupAssignment': 'التعيين والجدولة',
  'jobsSetupReview': 'مراجعة',
  'jobsSetupCreate': 'إنشاء المهمة',
  'jobsSetupSave': 'حفظ التغييرات',
  'jobsSetupStartNow': 'البدء فوراً',
  'jobsSetupScheduled': 'مجدولة',
  'jobsSetupSummary': 'ملخص المهمة',
  'customerName': 'اسم العميل',
  'fullNameHint': 'الاسم الكامل',
  'customerPhone': 'هاتف العميل',
  'contactPhone': 'الهاتف',
  'customerEmail': 'البريد الإلكتروني',
  'email': 'البريد الإلكتروني',
  'vehicleMake': 'الشركة المصنعة',
  'vehicleModel': 'الطراز',
  'vehicleYear': 'سنة الصنع',
  'vehiclePlate': 'اللوحة',
  'vehicleVin': 'رقم الهيكل',
  'jobsSetupVinHelper': 'اختياري - 17 حرفاً في حال الإدخال',
  'jobsFieldOdometer': 'عداد المسافات',
  'jobsFieldOdometerUnit': 'وحدة العداد',
  'jobsFieldTransmission': 'ناقل الحركة',
  'jobsFieldFuelType': 'نوع الوقود',
  'jobsTemplatesAvailable': 'اختر القالب',
  'technicianItemsCount': '{count} عنصر',
  'jobsSelectTechnician': 'الفني',
  'jobsAssignLater': 'غير معيّن',
  'jobsWhenTitle': 'الجدولة',
  'jobsDurationMinutes': 'المدة (دقيقة)',
  'jobsFieldPreferredLanguage': 'اللغة المفضلة',
  'consentPublicLink': 'موافقة العميل على الرابط العام',
  'consentGranted': 'تمت الموافقة',
  'consentNotGranted': 'غير مسجلة',
  'jobsCustomer': 'العميل',
  'jobsVehicle': 'المركبة',
  'jobsTechnician': 'الفني',
  'statusDraft': 'مسودة',
};

const List<AvailableTemplate> _templates = <AvailableTemplate>[
  AvailableTemplate(
    versionId: 'tv-1',
    templateId: 't-1',
    code: 'PRE_PURCHASE',
    scope: TemplateScope.workshop,
    name: '50-Point Pre-Purchase',
    versionNo: 3,
    itemCount: 50,
  ),
  AvailableTemplate(
    versionId: 'tv-2',
    templateId: 't-2',
    code: 'ANNUAL_SAFETY',
    scope: TemplateScope.platform,
    name: 'Annual Safety Check',
    versionNo: 1,
    itemCount: 30,
  ),
];

const List<StaffMember> _staff = <StaffMember>[
  StaffMember(
    userId: 'tech-1',
    displayName: 'Tariq Hassan',
    emailMasked: 't***@alrashid.ae',
    role: 'TECHNICIAN',
    status: 'ACTIVE',
  ),
];

List<Override> _shotOverrides() => <Override>[
  ...workshopOverrides(),
  availableTemplatesProvider.overrideWith((ref) async => _templates),
  staffProvider.overrideWith((ref) async => _staff),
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
  cleanJobProvider.overrideWith(
    (ref, id) async => fixturePendingJobs.items.first.copyWith(id: id),
  ),
];

Widget _shellHost({String? jobId, DateTime Function()? now}) => WorkshopAdminShell(
  location: jobId == null ? '/workshop/jobs/new' : '/workshop/jobs/$jobId/edit',
  child: JobSetupPage(jobId: jobId, now: now),
);

void main() {
  testWidgets('setup_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_390.png'),
    );
  });

  testWidgets('setup_390_rtl', (tester) async {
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
      matchesGoldenFile('goldens/setup_390_rtl.png'),
    );
  });

  testWidgets('setup_390_200', (tester) async {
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
      matchesGoldenFile('goldens/setup_390_200.png'),
    );
  });

  testWidgets('setup_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_768.png'),
    );
  });

  testWidgets('setup_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_1024.png'),
    );
  });

  testWidgets('setup_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_1440.png'),
    );
  });

  testWidgets('setup_create', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-customer-name')),
        matching: find.byType(TextField),
      ),
      'Khalid Al Mansoor',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-make')),
        matching: find.byType(TextField),
      ),
      'Toyota',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-model')),
        matching: find.byType(TextField),
      ),
      'Land Cruiser',
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_create.png'),
    );
  });

  testWidgets('setup_edit', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(jobId: 'job-1'),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_edit.png'),
    );
  });

  testWidgets('setup_validation', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_validation.png'),
    );
  });

  testWidgets('setup_template_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-template-picker-button')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_template_sheet.png'),
    );
  });

  testWidgets('setup_schedule_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(now: () => DateTime.utc(2026, 12, 8, 10, 0)),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-schedule-later')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/setup_schedule_sheet.png'),
    );
  });
}
