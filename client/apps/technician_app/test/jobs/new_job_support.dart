/// Shared harness for the JC-06 New Job tests: a fake technician API, real
/// bundled ARB strings, an in-memory Drift store and the two pump helpers.
/// Not a test file itself (no `_test.dart` suffix).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/local_jobs_section.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_models.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../support/fixtures.dart' as fixtures;

const AppFailure networkFailure = AppFailure(
  code: 'NETWORK',
  messageKey: 'error.network',
);

const AppFailure createDisabledFailure = AppFailure(
  code: 'JOB_CREATE_DISABLED',
  messageKey: 'error.job.createDisabled',
  statusCode: 403,
);

SelfServiceTemplate template(String id, {int items = 3}) => SelfServiceTemplate(
  versionId: id,
  templateId: 'tpl-$id',
  code: 'TPL-$id',
  scope: 'WORKSHOP',
  name: 'Full inspection $id',
  versionNo: 2,
  itemCount: items,
  items: const <Map<String, dynamic>>[],
);

class FakeTechnicianApi implements TechnicianApi {
  FakeTechnicianApi({
    this.templates = const <SelfServiceTemplate>[],
    this.templateError,
    this.createError,
    this.createGate,
  });

  List<SelfServiceTemplate> templates;
  Object? templateError;
  Object? createError;
  Completer<JobSummary>? createGate;
  int createCalls = 0;
  Map<String, dynamic>? lastRequest;
  String? lastKey;

  @override
  Future<List<SelfServiceTemplate>> availableTemplates() async {
    if (templateError != null) throw templateError!;
    return templates;
  }

  @override
  Future<JobSummary> createJob(
    Map<String, dynamic> request, {
    String? idempotencyKey,
  }) async {
    createCalls += 1;
    lastRequest = request;
    lastKey = idempotencyKey;
    if (createError != null) throw createError!;
    final gate = createGate;
    if (gate != null) return gate.future;
    return fixtures.jobSummary(
      id: 'job-created',
      reference: 'JOB-2026-0001',
      status: 'ASSIGNED',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

/// Real bundled ARB strings for [code] (en/ar/es/fr) - what production shows.
UiStrings stringsFor(String code) {
  final locale = bundledLocaleForCode(code);
  final english = locale.languageCode == 'en';
  final common = lookupCommonLocalizations(locale);
  final technician = lookupTechnicianLocalizations(locale);
  return technicianBundledUiStrings(
    common,
    technician,
    englishCommon: english
        ? common
        : lookupCommonLocalizations(const Locale('en')),
    englishTechnician: english
        ? technician
        : lookupTechnicianLocalizations(const Locale('en')),
  );
}

Future<OfflineStore> memoryStore() async {
  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  addTearDown(store.close);
  return store;
}

Future<void> pumpNewJob(
  WidgetTester tester, {
  required FakeTechnicianApi api,
  required OfflineStore store,
  bool online = true,
  bool rtl = false,
  Size size = const Size(390, 2400),
  double scale = 1,
}) async {
  // The default surface is deliberately tall: behaviour tests interact with
  // the whole form without fighting the scroll view. Golden tests pin real
  // device sizes instead.
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final localeCode = rtl ? 'ar' : 'en';

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianApiProvider.overrideWithValue(api),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
        technicianBundledLocaleProvider.overrideWith(
          () => BundledLocaleController(
            technicianUiMessageClient,
            initialCode: localeCode,
          ),
        ),
      ],
      child: UiStringsScope(
        strings: stringsFor(localeCode),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: Locale(localeCode),
          supportedLocales: bundledSupportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            CommonLocalizations.delegate,
            TechnicianLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          routerConfig: GoRouter(
            initialLocation: '/jobs/new',
            routes: [
              GoRoute(path: '/jobs/new', builder: (_, _) => const NewJobPage()),
              GoRoute(
                path: '/jobs',
                builder: (_, _) => const Scaffold(body: Text('BAY_PAGE')),
              ),
              GoRoute(
                path: '/jobs/:id',
                builder: (context, state) => Scaffold(
                  body: Text('JOB_PAGE ${state.pathParameters['id']}'),
                ),
              ),
            ],
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> pumpLocalJobs(
  WidgetTester tester, {
  required OfflineStore store,
  required FakeTechnicianApi api,
}) async {
  tester.view.physicalSize = const Size(390, 844) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianApiProvider.overrideWithValue(api),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: UiStringsScope(
        strings: stringsFor('en'),
        child: MaterialApp(
          theme: buildTorqueTheme(AppTheme.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: LocalJobsSection(onOpenJob: (_) {}),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

/// Scrolls the form's scroll view until [finder] is inside the viewport, taps
/// it and pumps one frame (never settles: a loading button animates forever).
Future<void> tapControl(WidgetTester tester, Finder finder) async {
  final scrollView = find.byType(SingleChildScrollView);
  if (scrollView.evaluate().isNotEmpty) {
    final viewport = tester.getRect(scrollView.first);
    final rect = tester.getRect(finder);
    if (rect.bottom > viewport.bottom || rect.top < viewport.top) {
      final delta = rect.bottom > viewport.bottom
          ? rect.bottom - viewport.bottom + 120
          : rect.top - viewport.top - 120;
      await tester.drag(scrollView.first, Offset(0, -delta));
      await tester.pumpAndSettle();
    }
  }
  await tester.tap(finder);
  await tester.pump();
}

Future<void> fillRequiredForm(
  WidgetTester tester, {
  bool consent = true,
}) async {
  await tapControl(tester, find.byKey(const Key('new-job-template-tplv-1')));
  await tester.enterText(
    find.byKey(const Key('new-job-customer-name')),
    'Ahmed',
  );
  await tester.enterText(
    find.byKey(const Key('new-job-customer-phone')),
    '+971502148890',
  );
  await tester.enterText(
    find.byKey(const Key('new-job-vehicle-make')),
    'Toyota',
  );
  await tester.enterText(
    find.byKey(const Key('new-job-vehicle-model')),
    'Land Cruiser',
  );
  await tester.enterText(find.byKey(const Key('new-job-vehicle-year')), '2024');
  await tester.enterText(
    find.byKey(const Key('new-job-vehicle-vin')),
    'JTMCB05J1M4123456',
  );
  await tester.enterText(
    find.byKey(const Key('new-job-vehicle-plate')),
    'DXB-12345',
  );
  await tester.enterText(find.byKey(const Key('new-job-odometer')), '45000');
  if (consent) {
    await tapControl(tester, find.byKey(const Key('new-job-consent-switch')));
  }
  await tester.pumpAndSettle();
}
