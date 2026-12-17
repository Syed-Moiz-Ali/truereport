/// JC-06: New Job form behaviour tests - template picker, Drift prefetch,
/// validation, consent gate, online create navigation, offline queued,
/// blocked/empty/error states, duplicate-submit guard, and the bay local-jobs
/// section (state badges + rejected retry through the sync engine).
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../support/fixtures.dart' as fixtures;
import 'new_job_support.dart';

void main() {
  testWidgets('form renders templates, fields and consent (EN)', (
    tester,
  ) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(
      templates: [template('tplv-1'), template('tplv-2', items: 12)],
    );
    await pumpNewJob(tester, api: api, store: store);

    expect(find.text('Create job'), findsWidgets);
    expect(find.text('Full inspection tplv-1'), findsOneWidget);
    expect(find.text('Full inspection tplv-2'), findsOneWidget);
    expect(find.text('12 required'), findsOneWidget);
    for (final field in const [
      'new-job-customer-name',
      'new-job-customer-phone',
      'new-job-customer-email',
      'new-job-vehicle-make',
      'new-job-vehicle-model',
      'new-job-vehicle-year',
      'new-job-vehicle-vin',
      'new-job-vehicle-plate',
      'new-job-odometer',
      'new-job-consent-switch',
      'new-job-submit',
    ]) {
      expect(find.byKey(Key(field)), findsOneWidget, reason: field);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('form renders Arabic in RTL', (tester) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(templates: [template('tplv-1')]);
    await pumpNewJob(tester, api: api, store: store, rtl: true);

    expect(find.text('إنشاء وظيفة'), findsWidgets);
    expect(find.text('Full inspection tplv-1'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(NewJobPage))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('template details are prefetched into Drift', (tester) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(
      templates: [template('tplv-1'), template('tplv-2')],
    );
    await pumpNewJob(tester, api: api, store: store);
    await tester.pumpAndSettle();

    final cached = await store.loadSelfServiceTemplates();
    expect(cached, hasLength(2));
    expect(cached.first['versionId'], 'tplv-1');
  });

  testWidgets('consent is required before submit', (tester) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(templates: [template('tplv-1')]);
    await pumpNewJob(tester, api: api, store: store);

    await fillRequiredForm(tester, consent: false);
    await tapControl(tester, find.byKey(const Key('new-job-submit')));
    await tester.pumpAndSettle();

    expect(api.createCalls, 0);
    expect(find.text('Required'), findsWidgets);
  });

  testWidgets('online create sends the request and opens the job', (
    tester,
  ) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(templates: [template('tplv-1')]);
    await pumpNewJob(tester, api: api, store: store);

    await fillRequiredForm(tester);
    expect(
      tester
          .widget<Switch>(find.byKey(const Key('new-job-consent-switch')))
          .value,
      isTrue,
    );
    await tapControl(tester, find.byKey(const Key('new-job-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Required'), findsNothing);
    expect(api.createCalls, 1);
    expect(api.lastRequest!['templateVersionId'], 'tplv-1');
    expect(api.lastRequest!['consentGranted'], isTrue);
    expect(api.lastRequest!['vehicleYear'], 2024);
    expect(api.lastRequest!.containsKey('assignedTechnicianId'), isFalse);
    expect(find.text('JOB_PAGE job-created'), findsOneWidget);
  });

  testWidgets('offline create is queued as a LOCAL job', (tester) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(
      templates: [template('tplv-1')],
      createError: networkFailure,
    );
    await pumpNewJob(tester, api: api, store: store, online: false);

    await fillRequiredForm(tester);
    await tapControl(tester, find.byKey(const Key('new-job-submit')));
    await tester.pumpAndSettle();

    expect(find.text('BAY_PAGE'), findsOneWidget);
    expect(find.text('Saved on this phone'), findsWidgets);
    final jobs = await store.localJobs();
    expect(jobs, hasLength(1));
    expect(jobs.single.state, LocalJobState.local);
  });

  testWidgets('submitting twice only creates once', (tester) async {
    final store = await memoryStore();
    final gate = Completer<JobSummary>();
    final api = FakeTechnicianApi(
      templates: [template('tplv-1')],
      createGate: gate,
    );
    await pumpNewJob(tester, api: api, store: store);
    await fillRequiredForm(tester);

    await tapControl(tester, find.byKey(const Key('new-job-submit')));
    await tester.tap(find.byKey(const Key('new-job-submit')));
    await tester.pump();
    expect(api.createCalls, 1);
    gate.complete(
      fixtures.jobSummary(
        id: 'job-created',
        reference: 'JOB-2026-0001',
        status: 'ASSIGNED',
      ),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('empty template list explains how to get access', (tester) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi();
    await pumpNewJob(tester, api: api, store: store);

    expect(find.byKey(const Key('new-job-templates-empty')), findsOneWidget);
    expect(find.text('Contact your workshop admin.'), findsOneWidget);
  });

  testWidgets('template load error offers a retry', (tester) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(templateError: Exception('boom'));
    await pumpNewJob(tester, api: api, store: store);

    expect(find.byKey(const Key('new-job-templates-error')), findsOneWidget);
    final retry = find.descendant(
      of: find.byKey(const Key('new-job-templates-error')),
      matching: find.text('Retry'),
    );
    expect(retry, findsOneWidget);
    api.templateError = null;
    api.templates = [template('tplv-1')];
    await tapControl(tester, retry);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('new-job-template-tplv-1')), findsOneWidget);
  });

  testWidgets('JOB_CREATE_DISABLED shows the blocked state and disables', (
    tester,
  ) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi(templateError: createDisabledFailure);
    await pumpNewJob(tester, api: api, store: store);

    expect(find.byKey(const Key('new-job-blocked')), findsOneWidget);
    expect(find.text('Contact your workshop admin.'), findsOneWidget);
    final submit = tester.widget<TorqueButton>(
      find.byKey(const Key('new-job-submit')),
    );
    expect(submit.onPressed, isNull);
  });

  testWidgets('local jobs section shows state badges', (tester) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi();
    await store.createLocalJob({
      'vehicleMake': 'Toyota',
      'vehicleModel': 'Land Cruiser',
      'vehiclePlate': 'DXB-1',
      'customerName': 'Ahmed',
    }, localId: 'local-queued');
    await store.createLocalJob({
      'vehicleMake': 'Nissan',
      'vehicleModel': 'Patrol',
    }, localId: 'local-synced');
    await store.markLocalJobSynced(
      localId: 'local-synced',
      serverJobId: 'server-1',
      serverReference: 'JOB-2026-0002',
    );
    await pumpLocalJobs(tester, store: store, api: api);

    expect(find.text('Toyota Land Cruiser'), findsOneWidget);
    expect(find.text('Nissan Patrol'), findsOneWidget);
    expect(find.text('Queued'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);
  });

  testWidgets('rejected local job shows the reason and retries via sync', (
    tester,
  ) async {
    final store = await memoryStore();
    final api = FakeTechnicianApi();
    await store.createLocalJob({
      'vehicleMake': 'Toyota',
      'vehicleModel': 'Land Cruiser',
    }, localId: 'local-rejected');
    await store.markLocalJobRejected(
      localId: 'local-rejected',
      reason: 'JOB_CREATE_DISABLED',
    );
    await pumpLocalJobs(tester, store: store, api: api);

    expect(find.text('Job rejected'), findsOneWidget);
    expect(find.textContaining('JOB_CREATE_DISABLED'), findsOneWidget);
    await tapControl(
      tester,
      find.byKey(const Key('local-job-retry-local-rejected')),
    );
    await tester.pumpAndSettle();

    expect(api.createCalls, 1);
    final job = await store.localJob('local-rejected');
    expect(job!.state, LocalJobState.synced);
    expect(job.serverJobId, 'job-created');
  });

  testWidgets('bay board lists a queued local job above the queue', (
    tester,
  ) async {
    final store = await memoryStore();
    await store.createLocalJob({
      'vehicleMake': 'Toyota',
      'vehicleModel': 'Land Cruiser',
    }, localId: 'local-bay');
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offlineStoreProvider.overrideWithValue(store),
          technicianApiProvider.overrideWithValue(FakeTechnicianApi()),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianJobPageProvider.overrideWith(
            (ref, q) async => const JobSummaryPage(
              items: <JobSummary>[],
              page: 0,
              size: 20,
              total: 0,
              totalPages: 1,
            ),
          ),
          statusesProvider('job')
              .overrideWith((ref) async => const <ReferenceRecord>[]),
          syncQueueStatusProvider.overrideWith(
            (ref) async =>
                const SyncQueueStatus(pending: 1, failed: 0, conflicts: 0),
          ),
        ],
        child: UiStringsScope(
          strings: stringsFor('en'),
          child: MaterialApp(
            theme: buildTorqueTheme(AppTheme.light),
            home: const Scaffold(body: TechnicianBayPage()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.text('Toyota Land Cruiser'), findsOneWidget);
    expect(find.text('Queued'), findsOneWidget);
  });
}
