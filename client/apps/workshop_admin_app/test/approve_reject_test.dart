/// QA-E3: the reject tap works headless. The old harness tap opened no
/// dialog; the rebuilt UI is inline (reason note + Reject button, no dialog
/// by design): tapping Reject with an empty reason marks the note field
/// invalid next to the field and never calls the API.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/approve_job_page.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

class _ThrowingAdminApi implements AdminApi {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

const CleanJob _job = CleanJob(
  id: 'job-1',
  reference: 'JOB-B4-001',
  status: 'PENDING_REVIEW',
  reviewStatus: '',
  publicationStatus: '',
  templateVersionId: 'tv-1',
  templateNameEn: 'Inspection',
  templateNameAr: '',
  templateVersionNo: 1,
  assignedTechnicianId: null,
  assignedTechnicianName: null,
  customerName: 'QA Customer',
  customerPhone: null,
  customerEmail: null,
  vehicleVin: 'VINB4001',
  vehicleMake: 'Toyota',
  vehicleModel: 'Yaris',
  vehicleYear: 2022,
  vehiclePlate: 'B4-001',
  odometerValue: null,
  odometerUnit: null,
  transmission: null,
  fuelType: null,
  preferredLanguage: null,
  scheduledAt: null,
  startedAt: null,
  completedAt: null,
  approvedAt: null,
  publishedAt: null,
  cancelledAt: null,
  approvedBy: null,
  cancelledBy: null,
  cancelReason: null,
  score: null,
  gradeCode: null,
  safetyCapApplied: false,
  safetyCapReason: null,
  consentGranted: true,
  createdAt: null,
  updatedAt: null,
  version: 3,
);

const JobReview _review = JobReview(
  jobId: 'job-1',
  status: 'PENDING_REVIEW',
  itemsAssessed: 30,
  itemsTotal: 30,
  scorePreview: 95,
  gradePreview: 'A',
  safetyCapPreview: null,
  findings: <ReviewFinding>[],
);

void main() {
  setUpAll(() {
    setRemoteEnglish(const <String, String>{
      'commonReasonRequired': 'Reason is required',
    });
  });
  tearDownAll(clearRemoteEnglish);

  testWidgets('Reject with an empty reason marks the note, no API call', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminApiProvider.overrideWithValue(_ThrowingAdminApi()),
          cleanJobProvider.overrideWith((ref, id) async => _job),
          jobReviewProvider.overrideWith((ref, id) async => _review),
          enumsProvider.overrideWith(
            (ref, code) async => const <ReferenceRecord>[],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ApproveIssuePage(jobId: 'job-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('jobs-reject-button')), findsOneWidget);
    // No validation before the tap.
    expect(find.text('Reason is required'), findsNothing);

    await tester.tap(find.byKey(const Key('jobs-reject-button')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Inline validation next to the field; the throwing API proves no call
    // was attempted (any call would surface as an unhandled async error).
    expect(find.text('Reason is required'), findsOneWidget);
  });
}
