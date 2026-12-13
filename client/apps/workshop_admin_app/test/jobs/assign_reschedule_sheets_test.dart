import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/assign/assign_sheet.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reschedule_sheet.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

/// FULLTEST F3/F4 (workshop jobs): assign + reschedule sheet state
/// coverage — selection defaults, version guard, error surfacing,
/// reason/duration validation, and successful pops with payloads.
const Map<String, String> _messages = <String, String>{
  'assignTechnicianTitle': 'Assign technician',
  'assignTechnicianSubtitle': 'Choose who takes this job',
  'jobsAssignmentReason': 'Reason (optional)',
  'assign': 'Assign',
  'reassign': 'Reassign',
  'cancel': 'Cancel',
  'jobsNoVersion': 'This job has no version yet — reload before assigning.',
  'noTechnicians': 'No active technicians available.',
  'commonLoadFailed': 'Could not load technicians.',
  'jobsAlreadyAssigned': 'Already assigned to this technician.',
  'jobsReschedule': 'Reschedule job',
  'jobsScheduleLater': 'Schedule for later',
  'jobsDurationMinutes': 'Duration (minutes)',
  'jobsChangeReason': 'Reason for change',
  'requiredField': 'Required',
  'save': 'Save',
  'jobsScheduleRequired': 'Choose a future date and time.',
  'jobsDurationInvalid': 'Enter a valid duration.',
};

class _AssignApi implements AdminApi {
  int assignCalls = 0;
  String? lastTechnicianId;
  String? lastReason;
  int? lastVersion;
  Object? failure;

  @override
  Future<CleanJob> assignCleanJob(
    String jobId,
    String technicianId,
    String? reason, {
    int? version,
  }) async {
    assignCalls++;
    lastTechnicianId = technicianId;
    lastReason = reason;
    lastVersion = version;
    if (failure != null) throw failure!;
    return fixturePendingJobs.items.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called',
  );
}

const List<StaffMember> _techs = <StaffMember>[
  StaffMember(
    userId: 'tech-1',
    displayName: 'Tessa One',
    emailMasked: 't***@truereport.test',
    role: 'TECHNICIAN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'tech-2',
    displayName: 'Tom Two',
    emailMasked: 't***@truereport.test',
    role: 'TECHNICIAN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'boss-1',
    displayName: 'Ada Admin',
    emailMasked: 'a***@truereport.test',
    role: 'WORKSHOP_ADMIN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'tech-off',
    displayName: 'Off Duty',
    emailMasked: 'o***@truereport.test',
    role: 'TECHNICIAN',
    status: 'DISABLED',
  ),
];

CleanJob _job({String? assigned, int? version = 1, String? scheduledAt}) {
  final base = fixturePendingJobs.items.first;
  return CleanJob(
    id: base.id,
    reference: base.reference,
    status: base.status,
    reviewStatus: base.reviewStatus,
    publicationStatus: base.publicationStatus,
    templateVersionId: base.templateVersionId,
    templateName: base.templateName,
    templateVersionNo: base.templateVersionNo,
    assignedTechnicianId: assigned,
    assignedTechnicianName: assigned == null ? null : 'Tessa One',
    customerName: base.customerName,
    customerPhone: base.customerPhone,
    customerEmail: base.customerEmail,
    vehicleVin: base.vehicleVin,
    vehicleMake: base.vehicleMake,
    vehicleModel: base.vehicleModel,
    vehicleYear: base.vehicleYear,
    vehiclePlate: base.vehiclePlate,
    odometerValue: base.odometerValue,
    odometerUnit: base.odometerUnit,
    transmission: base.transmission,
    fuelType: base.fuelType,
    preferredLanguage: base.preferredLanguage,
    scheduledAt: scheduledAt,
    startedAt: base.startedAt,
    completedAt: base.completedAt,
    approvedAt: base.approvedAt,
    publishedAt: base.publishedAt,
    cancelledAt: base.cancelledAt,
    approvedBy: base.approvedBy,
    cancelledBy: base.cancelledBy,
    cancelReason: base.cancelReason,
    score: base.score,
    gradeCode: base.gradeCode,
    safetyCapApplied: base.safetyCapApplied,
    safetyCapReason: base.safetyCapReason,
    consentGranted: base.consentGranted,
    createdAt: base.createdAt,
    updatedAt: base.updatedAt,
    version: version,
    allowedActions: base.allowedActions,
  );
}

List<Override> _overrides(
  _AssignApi api, {
  List<StaffMember> staff = _techs,
  Object? staffError,
}) {
  return <Override>[
    ...workshopOverrides(),
    adminApiProvider.overrideWithValue(api),
    staffProvider.overrideWith((ref) async {
      if (staffError != null) throw staffError;
      return staff;
    }),
  ];
}

Future<void> _openAssign(
  WidgetTester tester, {
  required _AssignApi api,
  required CleanJob job,
  required void Function(bool?) onResult,
  List<StaffMember> staff = _techs,
  Object? staffError,
}) async {
  await pumpShot(
    tester,
    overrides: _overrides(api, staff: staff, staffError: staffError),
    messages: _messages,
    child: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            key: const Key('open-assign'),
            onPressed: () async {
              onResult(await showAssignSheet(context, job: job));
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-assign')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('assign defaults to first active technician and submits reason', (
    tester,
  ) async {
    final api = _AssignApi();
    bool? result;
    await _openAssign(
      tester,
      api: api,
      job: _job(),
      onResult: (v) => result = v,
    );

    expect(find.byKey(const Key('job-assign-sheet')), findsOneWidget);
    expect(find.text('Tessa One'), findsOneWidget);
    expect(find.text('Tom Two'), findsOneWidget);
    expect(
      find.text('Ada Admin'),
      findsNothing,
      reason: 'admins are not assignable',
    );
    expect(
      find.text('Off Duty'),
      findsNothing,
      reason: 'disabled techs are filtered out',
    );

    await tester.enterText(find.byKey(const Key('assign-reason')), 'Fulltest');
    await tester.tap(find.byKey(const Key('assign-confirm')));
    await tester.pumpAndSettle();

    expect(api.assignCalls, 1);
    expect(api.lastTechnicianId, 'tech-1');
    expect(api.lastReason, 'Fulltest');
    expect(api.lastVersion, 1);
    expect(result, isTrue);
  });

  testWidgets('assign can pick another technician', (tester) async {
    final api = _AssignApi();
    bool? result;
    await _openAssign(
      tester,
      api: api,
      job: _job(),
      onResult: (v) => result = v,
    );

    await tester.tap(find.byKey(const Key('assign-tech-tech-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('assign-confirm')));
    await tester.pumpAndSettle();

    expect(api.lastTechnicianId, 'tech-2');
    expect(api.lastReason, isNull);
    expect(result, isTrue);
  });

  testWidgets('assign refuses without version', (tester) async {
    final api = _AssignApi();
    await _openAssign(
      tester,
      api: api,
      job: _job(version: null),
      onResult: (_) {},
    );
    expect(find.text('This job has no version yet — reload before assigning.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('assign-confirm')));
    await tester.pumpAndSettle();
    expect(api.assignCalls, 0);
  });

  testWidgets('assign confirm disabled when already assigned to default', (
    tester,
  ) async {
    final api = _AssignApi();
    bool? result;
    await _openAssign(
      tester,
      api: api,
      job: _job(assigned: 'tech-1'),
      onResult: (v) => result = v,
    );
    await tester.tap(find.byKey(const Key('assign-confirm')));
    await tester.pumpAndSettle();
    expect(api.assignCalls, 0);
    expect(result, isNull);
  });

  testWidgets('assign surfaces staff load failure inline', (tester) async {
    final api = _AssignApi();
    await _openAssign(
      tester,
      api: api,
      job: _job(),
      onResult: (_) {},
      staffError: Exception('boom'),
    );
    expect(find.text('Could not load technicians.'), findsOneWidget);
  });

  testWidgets('assign surfaces API error inline and stays open', (tester) async {
    final failing = _AssignApi()
      ..failure = const AppFailure(
        code: 'JOB_ALREADY_ASSIGNED',
        messageKey: 'error.job.alreadyAssigned',
      );
    await _openAssign(tester, api: failing, job: _job(), onResult: (_) {});
    await tester.tap(find.byKey(const Key('assign-confirm')));
    await tester.pumpAndSettle();
    expect(failing.assignCalls, 1);
    expect(find.text('Already assigned to this technician.'), findsOneWidget);
    expect(find.byKey(const Key('job-assign-sheet')), findsOneWidget,
        reason: 'sheet stays open on failure');
  });

  testWidgets('reschedule validates schedule, duration and reason then pops', (
    tester,
  ) async {
    ({DateTime start, int duration, String reason})? result;
    final future = DateTime.now()
        .add(const Duration(days: 3))
        .toIso8601String();
    await pumpShot(
      tester,
      overrides: workshopOverrides(),
      messages: _messages,
      child: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: const Key('open-reschedule'),
              onPressed: () async {
                result = await showRescheduleSheet(
                  context,
                  _job(scheduledAt: future),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-reschedule')));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    // Duration prefilled from job (60); clear it → duration error on save.
    await tester.enterText(fields.first, '');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid duration.'), findsOneWidget);

    await tester.enterText(fields.first, '90');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsOneWidget, reason: 'reason is required');

    await tester.enterText(fields.at(1), 'Customer asked');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.duration, 90);
    expect(result!.reason, 'Customer asked');
    expect(result!.start.isAfter(DateTime.now()), isTrue);
  });

  testWidgets('reschedule without a schedule demands one before saving', (
    tester,
  ) async {
    await pumpShot(
      tester,
      overrides: workshopOverrides(),
      messages: _messages,
      child: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: const Key('open-reschedule-2'),
              onPressed: () async {
                await showRescheduleSheet(context, _job(scheduledAt: null));
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-reschedule-2')));
    await tester.pumpAndSettle();
    expect(find.text('Schedule for later'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a future date and time.'), findsOneWidget);
  });
}
