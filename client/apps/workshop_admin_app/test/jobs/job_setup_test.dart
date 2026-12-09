import 'dart:async';

import 'package:core/core.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/jobs/setup/job_setup_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

class _RecordingSetupApi implements AdminApi {
  int createCalls = 0;
  NewCleanJob? lastCreate;
  Completer<CleanJob>? createCompleter;
  Object? createError;

  int updateCalls = 0;
  String? lastUpdateJobId;
  UpdateCleanJob? lastUpdate;
  Object? updateError;

  @override
  Future<CleanJob> createCleanJob(NewCleanJob body) async {
    createCalls++;
    lastCreate = body;
    if (createCompleter != null) {
      return createCompleter!.future;
    }
    if (createError != null) {
      throw createError!;
    }
    return fixturePendingJobs.items.first.copyWith(id: 'created-job-99');
  }

  @override
  Future<CleanJob> updateCleanJob(String id, UpdateCleanJob body) async {
    updateCalls++;
    lastUpdateJobId = id;
    lastUpdate = body;
    if (updateError != null) {
      throw updateError!;
    }
    return fixturePendingJobs.items.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

const Map<String, String> _messages = <String, String>{
  'commonBack': 'Back',
  'commonYes': 'Yes',
  'retryAction': 'Retry',
  'save': 'Save',
  'assign': 'Assign',
  'requiredField': 'This field is required.',
  'jobsValidationPhoneRequired': 'Phone number is required.',
  'jobsValidationEmailInvalid': 'Enter a valid email address.',
  'jobsValidationVin': 'VIN must be 17 characters.',
  'jobsDurationInvalid': 'Duration must be a positive number.',
  'jobsScheduleRequired': 'Scheduled time must be in the future.',
  'jobsCreated': 'Job created.',
  'jobsNoVersion': 'Job version missing; reload.',
  'jobsConflictReload': 'This job changed elsewhere. Reload to continue.',
  'jobsNotFound': 'Job not found.',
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
  'jobsTemplatesEmpty': 'No templates available.',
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

List<Override> _setupOverrides({
  AdminApi? api,
  CleanJob? job,
  Future<CleanJob> Function()? jobBuilder,
}) {
  return <Override>[
    ...workshopOverrides(),
    if (api != null) adminApiProvider.overrideWithValue(api),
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
      (ref, id) => jobBuilder != null
          ? jobBuilder()
          : Future<CleanJob>.value(
              job ?? fixturePendingJobs.items.first.copyWith(id: id),
            ),
    ),
  ];
}

Future<void> _fillValidCreateFields(WidgetTester tester) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('setup-customer-name')),
      matching: find.byType(TextField),
    ),
    'Khalid Al Mansoor',
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('setup-customer-phone')),
      matching: find.byType(TextField),
    ),
    '+971501234567',
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('setup-customer-email')),
      matching: find.byType(TextField),
    ),
    'khalid@example.com',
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
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('setup-vehicle-year')),
      matching: find.byType(TextField),
    ),
    '2022',
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('setup-vehicle-plate')),
      matching: find.byType(TextField),
    ),
    'DXB 48210',
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('setup-vehicle-vin')),
      matching: find.byType(TextField),
    ),
    'JTMCY7AJ9N4001234',
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('setup-vehicle-odometer')),
      matching: find.byType(TextField),
    ),
    '48200',
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('required validation blocks submit, focuses field, and validates email', (
    tester,
  ) async {
    final api = _RecordingSetupApi();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _setupOverrides(api: api),
      messages: _messages,
      child: const Scaffold(body: JobSetupPage()),
    );

    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();

    expect(api.createCalls, 0);
    expect(find.byKey(const Key('setup-error-banner')), findsOneWidget);
    expect(find.text('This field is required.'), findsWidgets);
    final nameField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('setup-customer-name')),
        matching: find.byType(TextField),
      ),
    );
    expect(nameField.focusNode?.hasFocus, isTrue);

    // Fill name & phone, enter invalid email -> email validation blocks submit.
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-customer-name')),
        matching: find.byType(TextField),
      ),
      'Khalid',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-customer-phone')),
        matching: find.byType(TextField),
      ),
      '+971501234567',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-customer-email')),
        matching: find.byType(TextField),
      ),
      'not-an-email',
    );
    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();

    expect(api.createCalls, 0);
    expect(find.text('Enter a valid email address.'), findsWidgets);
  });

  testWidgets('template required, technician optional, consent & UTC schedule on create', (
    tester,
  ) async {
    final api = _RecordingSetupApi();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _setupOverrides(api: api),
    );
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = container.read(adminRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_messages),
          child: MaterialApp.router(
            theme: wsTheme(),
            routerConfig: router,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
          ),
        ),
      ),
    );

    router.go('/workshop/jobs/new');
    await tester.pumpAndSettle();
    expect(find.byType(JobSetupPage), findsOneWidget);

    await _fillValidCreateFields(tester);

    // Submit without template -> blocked.
    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    expect(api.createCalls, 0);

    // Pick template tv-1, leave technician unassigned, toggle consent, schedule via sheet.
    await tester.ensureVisible(find.byKey(const Key('setup-template-tv-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-template-tv-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('setup-consent-switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-consent-switch')));
    await tester.pumpAndSettle();

    // Open schedule sheet and apply future time + duration.
    await tester.ensureVisible(find.byKey(const Key('setup-schedule-later')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-schedule-later')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('setup-schedule-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-schedule-sheet')),
        matching: find.byType(TextField),
      ),
      '60',
    );
    await tester.tap(find.byKey(const Key('setup-schedule-apply')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();

    expect(api.createCalls, 1);
    expect(api.lastCreate!.idempotencyKey, isNotEmpty);
    expect(api.lastCreate!.templateVersionId, 'tv-1');
    expect(api.lastCreate!.assignedTechnicianId, isNull);
    expect(api.lastCreate!.consentGranted, isTrue);
    expect(api.lastCreate!.durationMinutes, 60);
    expect(api.lastCreate!.scheduledAt, endsWith('Z'));
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/created-job-99',
    );
  });

  testWidgets('busy disables submit and prevents duplicate create', (tester) async {
    final completer = Completer<CleanJob>();
    final api = _RecordingSetupApi()..createCompleter = completer;

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _setupOverrides(api: api),
      messages: _messages,
      child: const Scaffold(body: JobSetupPage()),
    );
    await _fillValidCreateFields(tester);
    await tester.ensureVisible(find.byKey(const Key('setup-template-tv-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-template-tv-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pump();

    expect(api.createCalls, 1);
    completer.complete(fixturePendingJobs.items.first);
    await tester.pumpAndSettle();
  });

  testWidgets('edit sends only UpdateCleanJob fields with version, read-only template/tech, 409 copy', (
    tester,
  ) async {
    final api = _RecordingSetupApi();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _setupOverrides(api: api),
    );
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = container.read(adminRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_messages),
          child: MaterialApp.router(
            theme: wsTheme(),
            routerConfig: router,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
          ),
        ),
      ),
    );

    router.go('/workshop/jobs/job-1/edit');
    await tester.pumpAndSettle();
    expect(find.byType(JobSetupPage), findsOneWidget);
    expect(find.byKey(const Key('setup-template-tv-1')), findsNothing);
    expect(find.byKey(const Key('setup-edit-assign')), findsOneWidget);
    expect(find.byKey(const Key('setup-edit-reschedule')), findsOneWidget);

    // 409 conflict copy
    api.updateError = const AppFailure(
      statusCode: 409,
      code: 'VERSION_CONFLICT',
      messageKey: 'jobsConflictReload',
    );
    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('setup-error-banner')), findsOneWidget);
    expect(
      find.text('This job changed elsewhere. Reload to continue.'),
      findsOneWidget,
    );

    // Successful save routes to /workshop/jobs/job-1
    api.updateError = null;
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();

    expect(api.updateCalls, 2);
    expect(api.lastUpdateJobId, 'job-1');
    expect(
      api.lastUpdate!.version,
      fixturePendingJobs.items.first.version,
    );
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1',
    );
  });

  testWidgets('cold load and back for /new and /:id/edit', (tester) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _setupOverrides(),
    );
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = container.read(adminRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_messages),
          child: MaterialApp.router(
            theme: wsTheme(),
            routerConfig: router,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
          ),
        ),
      ),
    );

    router.go('/workshop/jobs/new');
    await tester.pumpAndSettle();
    expect(find.byType(JobSetupPage), findsOneWidget);
    await tester.tap(find.byKey(const Key('setup-back')));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/workshop/jobs');

    router.go('/workshop/jobs/job-1/edit');
    await tester.pumpAndSettle();
    expect(find.byType(JobSetupPage), findsOneWidget);
    await tester.tap(find.byKey(const Key('setup-back')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/jobs/job-1',
    );
  });

  testWidgets('optional VIN, year and odometer: minimal create saves nulls and invalid values block', (
    tester,
  ) async {
    final api = _RecordingSetupApi();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _setupOverrides(api: api),
      messages: _messages,
      child: const Scaffold(body: JobSetupPage()),
    );

    // Labels: make/model/plate have '*', VIN/year/odometer do not, VIN has helper.
    expect(find.text('Vehicle make *'), findsOneWidget);
    expect(find.text('Vehicle model *'), findsOneWidget);
    expect(find.text('Plate *'), findsOneWidget);
    expect(find.text('Vehicle year'), findsOneWidget);
    expect(find.text('VIN'), findsOneWidget);
    expect(find.text('Odometer'), findsOneWidget);
    expect(find.text('Optional - 17 characters if entered'), findsOneWidget);

    // Fill only required fields: name, phone, make, model, plate, template.
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-customer-name')),
        matching: find.byType(TextField),
      ),
      'Khalid Al Mansoor',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-customer-phone')),
        matching: find.byType(TextField),
      ),
      '+971501234567',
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
      'Camry',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-plate')),
        matching: find.byType(TextField),
      ),
      'DXB 48210',
    );
    await tester.ensureVisible(find.byKey(const Key('setup-template-tv-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-template-tv-1')));
    await tester.pumpAndSettle();

    // Non-empty invalid VIN blocks with VIN message.
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-vin')),
        matching: find.byType(TextField),
      ),
      'SHORTVIN',
    );
    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    expect(api.createCalls, 0);
    expect(find.text('VIN must be 17 characters.'), findsWidgets);

    // Clear VIN; invalid year (1800) blocks.
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-vin')),
        matching: find.byType(TextField),
      ),
      '',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-year')),
        matching: find.byType(TextField),
      ),
      '1800',
    );
    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    expect(api.createCalls, 0);
    expect(find.text('This field is required.'), findsWidgets);

    // Clear year; invalid odometer (-1) blocks.
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-year')),
        matching: find.byType(TextField),
      ),
      '',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-odometer')),
        matching: find.byType(TextField),
      ),
      '-1',
    );
    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    expect(api.createCalls, 0);
    expect(find.text('This field is required.'), findsWidgets);

    // Clear odometer; minimal create succeeds with null VIN, year, odometer.
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('setup-vehicle-odometer')),
        matching: find.byType(TextField),
      ),
      '',
    );
    await tester.ensureVisible(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setup-submit-button')));
    await tester.pumpAndSettle();

    expect(api.createCalls, 1);
    expect(api.lastCreate!.vehicleMake, 'Toyota');
    expect(api.lastCreate!.vehicleModel, 'Camry');
    expect(api.lastCreate!.vehiclePlate, 'DXB 48210');
    expect(api.lastCreate!.vehicleVin, isNull);
    expect(api.lastCreate!.vehicleYear, isNull);
    expect(api.lastCreate!.odometerValue, isNull);
  });
}
