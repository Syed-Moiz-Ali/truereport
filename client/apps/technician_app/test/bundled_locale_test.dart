/// L2-03 offline-start proof: the technician app renders sign-in and the
/// signed-in shell from bundled ARB with NO manifest/bundle fetch (the
/// fetcher records + throws if ever called) and no backend reachable
/// (throwing API fake + airplane connectivity). Arabic is RTL, waived ar
/// keys fall back to English, language switches change labels only, and
/// switches persist + sync best-effort.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:technician_app/app.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/features/profile/inbox_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/fixtures.dart' as fixtures;

class _SignedOut extends AuthController {
  @override
  Future<Session?> build() async => null;
}

class _SignedInTechnician extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: User(
      id: 'tech-17',
      email: 'ahmed@workshop.ae',
      displayName: 'Ahmed Al Mansoori',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'Al Quoz Auto Care',
        role: Role.technician,
      ),
    ],
  );
}

class _RecordingTechnicianApi implements TechnicianApi {
  _RecordingTechnicianApi({this.throwOnSync = false});

  final bool throwOnSync;
  final List<String> setMeLanguageCalls = <String>[];

  @override
  Future<void> setMeLanguage(String code) async {
    setMeLanguageCalls.add(code);
    if (throwOnSync) throw StateError('sync boom');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

const List<ReferenceRecord> _statuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'ASSIGNED',
    labelKey: 'statusAssigned',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'IN_PROGRESS',
    labelKey: 'statusInProgress',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'COMPLETED',
    labelKey: 'statusCompleted',
    selectable: false,
    order: 3,
  ),
];

// ASSIGNED (not the IN_PROGRESS live hero): compact tiles render the
// served status label, which is exactly what the labels-only switch pins.
final JobSummary _bayJob = fixtures.jobSummary(
  id: 'job-1001',
  reference: 'JOB-10485',
  status: 'ASSIGNED',
  scheduledAt: '2026-12-01T15:30:00+04:00',
);

// The IN_PROGRESS focus job: renders as the live hero so _bayJob lands in
// the compact list with its status chip.
final JobSummary _liveJob = fixtures.jobSummary(
  id: 'job-live',
  reference: 'JOB-10480',
  status: 'IN_PROGRESS',
  scheduledAt: '2026-12-01T09:00:00+04:00',
);

Future<void> _pumpApp(
  WidgetTester tester, {
  required String localeCode,
  required bool signedIn,
  bool online = true,
  bool jobPageThrows = false,
  List<String>? fetchCalls,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
  addTearDown(store.close);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(
          () => signedIn ? _SignedInTechnician() : _SignedOut(),
        ),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
        bundledLocaleProvider(technicianUiMessageClient).overrideWith(
          () => BundledLocaleController(
            technicianUiMessageClient,
            initialCode: localeCode,
          ),
        ),
        // The recording fetcher throws if ever called: after L2-03 nothing
        // in the technician app may consult the remote bundle at startup.
        uiMessageFetcherProvider.overrideWithValue((path, query) async {
          fetchCalls?.add(path);
          throw StateError('manifest/bundle fetch must not happen');
        }),
        offlineStoreProvider.overrideWithValue(store),
        // No real HTTP anywhere in these pumps: every API method throws.
        technicianApiProvider.overrideWithValue(_RecordingTechnicianApi()),
        technicianJobPageProvider.overrideWith((ref, query) async {
          if (jobPageThrows) throw StateError('backend down');
          return JobSummaryPage(
            items: <JobSummary>[_bayJob],
            page: 0,
            size: query.size,
            total: 1,
            totalPages: 1,
          );
        }),
        statusesProvider('job').overrideWith((ref) async => _statuses),
        syncQueueStatusProvider.overrideWith(
          (ref) async =>
              const SyncQueueStatus(pending: 0, failed: 0, conflicts: 0),
        ),
        pendingOperationsProvider.overrideWith((ref) async => const []),
        technicianUnreadNotificationsCountProvider.overrideWithValue(0),
      ],
      child: const TechnicianApp(),
    ),
  );
  await tester.pumpAndSettle();
}

ProviderContainer _container({
  String locale = 'en',
  _RecordingTechnicianApi? api,
}) {
  return ProviderContainer(
    overrides: [
      bundledLocaleProvider(technicianUiMessageClient).overrideWith(
        () => BundledLocaleController(
          technicianUiMessageClient,
          initialCode: locale,
        ),
      ),
      if (api != null) ...[
        technicianApiProvider.overrideWithValue(api),
        // Mirrors technicianAppScope's sync wiring.
        bundledLanguageSyncProvider.overrideWith((ref) {
          final technicianApi = ref.read(technicianApiProvider);
          return (String code) async => technicianApi.setMeLanguage(code);
        }),
      ],
    ],
  );
}

Future<void> _pumpJobBoard(WidgetTester tester, String localeCode) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
  addTearDown(store.close);
  final checklist = fixtures.checklist(
    job: fixtures.jobSummary(status: 'IN_PROGRESS'),
    completed: 12,
  );
  final router = GoRouter(
    initialLocation: '/jobs/job-1',
    routes: [
      GoRoute(
        path: '/jobs/:id',
        builder: (_, state) =>
            TechnicianJobBoardPage(jobId: state.pathParameters['id']!),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        bundledLocaleProvider(technicianUiMessageClient).overrideWith(
          () => BundledLocaleController(
            technicianUiMessageClient,
            initialCode: localeCode,
          ),
        ),
        technicianChecklistProvider('job-1')
            .overrideWith((ref) async => checklist),
        vehiclePhotoProvider('job-1').overrideWith((ref) async => null),
        vehiclePhotoContentProvider('job-1')
            .overrideWith((ref) async => const <int>[]),
        enumsProvider('result').overrideWith(
          (ref) async => const <ReferenceRecord>[
            ReferenceRecord(code: 'PASS', labelKey: 'resultPass', order: 1),
            ReferenceRecord(code: 'FAIL', labelKey: 'resultFail', order: 2),
          ],
        ),
        pendingOperationsProvider.overrideWith((ref) async => const []),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: Consumer(
        builder: (context, ref, _) => UiStringsScope(
          strings: ref.watch(uiStringsProvider),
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
            builder: (context, child) => Directionality(
              textDirection: bundledIsRtlLocale(Locale(localeCode))
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('boot en renders sign-in with zero manifest/bundle fetches', (
    tester,
  ) async {
    final fetchCalls = <String>[];
    await _pumpApp(
      tester,
      localeCode: 'en',
      signedIn: false,
      fetchCalls: fetchCalls,
    );
    expect(find.byKey(const Key('signin_email_field')), findsOneWidget);
    expect(
      find.text(
        lookupTechnicianLocalizations(const Locale('en'))
            .technicianSignInHeadline,
      ),
      findsWidgets,
    );
    expect(fetchCalls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('boot ar is RTL with Arabic sign-in copy, zero fetches', (
    tester,
  ) async {
    final fetchCalls = <String>[];
    await _pumpApp(
      tester,
      localeCode: 'ar',
      signedIn: false,
      fetchCalls: fetchCalls,
    );
    expect(find.byKey(const Key('signin_email_field')), findsOneWidget);
    final element = tester.element(find.byKey(const Key('signin_email_field')));
    expect(Directionality.of(element), TextDirection.rtl);
    expect(
      find.text(
        lookupTechnicianLocalizations(const Locale('ar'))
            .technicianSignInHeadline,
      ),
      findsWidgets,
    );
    expect(fetchCalls, isEmpty);
  });

  testWidgets('airplane mode: signed-in shell renders ARB strings offline', (
    tester,
  ) async {
    final fetchCalls = <String>[];
    await _pumpApp(
      tester,
      localeCode: 'en',
      signedIn: true,
      online: false,
      jobPageThrows: true,
      fetchCalls: fetchCalls,
    );
    // Shell tabs render from the bundled catalog even though the jobs
    // request failed and no bundle was ever fetched.
    expect(
      find.text(
        lookupTechnicianLocalizations(const Locale('en')).technicianBayTitle,
      ),
      findsWidgets,
    );
    expect(
      find.text(
        lookupTechnicianLocalizations(const Locale('en')).technicianSyncOffline,
      ),
      findsWidgets,
    );
    expect(find.byKey(const Key('shell-tab-bay')), findsOneWidget);
    expect(fetchCalls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final code in bundledSupportedLanguageCodes) {
    testWidgets('sign-in $code renders generated strings', (tester) async {
      await _pumpApp(tester, localeCode: code, signedIn: false);
      expect(find.byKey(const Key('signin_email_field')), findsOneWidget);
      expect(
        find.text(
          lookupTechnicianLocalizations(Locale(code)).technicianSignInHeadline,
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('bay $code renders generated strings', (tester) async {
      await _pumpApp(tester, localeCode: code, signedIn: true);
      expect(find.byKey(const Key('shell-tab-bay')), findsOneWidget);
      expect(
        find.text(
          lookupTechnicianLocalizations(Locale(code)).technicianBayTitle,
        ),
        findsWidgets,
      );
      if (code == 'ar') {
        final element = tester.element(find.byKey(const Key('shell-tab-bay')));
        expect(Directionality.of(element), TextDirection.rtl);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('job board $code renders generated strings', (tester) async {
      await _pumpJobBoard(tester, code);
      expect(
        find.text(
          lookupTechnicianLocalizations(Locale(code)).technicianJobSections,
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('language switch changes labels only, never codes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    // Direct bay pump at a pinned now (bay_shots pattern) so the
    // IN_PROGRESS tile is deterministically on screen.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
    addTearDown(store.close);
    final pinnedNow = DateTime.utc(2026, 12, 1, 10, 0); // 14:00 Dubai

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offlineStoreProvider.overrideWithValue(store),
          technicianApiProvider.overrideWithValue(_RecordingTechnicianApi()),
          bundledLocaleProvider(technicianUiMessageClient).overrideWith(
            () => BundledLocaleController(
              technicianUiMessageClient,
              initialCode: 'en',
            ),
          ),
          technicianJobPageProvider.overrideWith(
            (ref, query) async => JobSummaryPage(
              items: <JobSummary>[_liveJob, _bayJob],
              page: 0,
              size: query.size,
              total: 2,
              totalPages: 1,
            ),
          ),
          statusesProvider('job').overrideWith((ref) async => _statuses),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          syncQueueStatusProvider.overrideWith(
            (ref) async =>
                const SyncQueueStatus(pending: 0, failed: 0, conflicts: 0),
          ),
          pendingOperationsProvider.overrideWith((ref) async => const []),
        ],
        child: Consumer(
          builder: (context, ref, _) => UiStringsScope(
            strings: ref.watch(uiStringsProvider),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTorqueTheme(AppTheme.light),
              locale: const Locale('en'),
              supportedLocales: bundledSupportedLocales,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                CommonLocalizations.delegate,
                TechnicianLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              home: Scaffold(body: TechnicianBayPage(now: pinnedNow)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final enStatus = lookupTechnicianLocalizations(const Locale('en'))
        .statusAssigned;
    final arStatus = lookupTechnicianLocalizations(const Locale('ar'))
        .statusAssigned;
    expect(find.text(enStatus), findsWidgets);
    expect(find.text('AUD-354626'), findsWidgets);

    final element = tester.element(find.byType(TechnicianBayPage));
    final widgetContainer = ProviderScope.containerOf(element);
    await widgetContainer
        .read(technicianBundledLocaleProvider.notifier)
        .setLanguage('ar');
    // Bounded pumps (not pumpAndSettle): the switch itself is awaited
    // above, so two frames are enough to render the Arabic labels.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Label re-rendered in Arabic; the served code/id did not move.
    expect(find.text(arStatus), findsWidgets);
    expect(find.text('AUD-354626'), findsWidgets);
    expect(_bayJob.status, 'ASSIGNED');
    expect(
      _statuses.singleWhere((r) => r.code == 'ASSIGNED').labelKey,
      'statusAssigned',
    );
    expect(tester.takeException(), isNull);
  });

  test(
    'uiStringsProvider ar fallback: scoreHint + detectedCount never blank',
    () {
      final container = _container(locale: 'ar');
      addTearDown(container.dispose);
      final strings = container.read(uiStringsProvider);
      final english = lookupTechnicianLocalizations(const Locale('en'));
      // technicianScoreHint is absent from technician/ar (waived
      // missing-in-locale): English template, args substituted.
      expect(
        strings(TechnicianKeys.technicianScoreHint, <String, Object?>{
          'min': '5',
          'max': '10',
        }),
        english.technicianScoreHint('5', '10'),
      );
      // technicianDetectedCount ar was ICU-invalid and omitted (waived):
      // English plural, never ''.
      expect(
        strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
          'count': 3,
        }),
        english.technicianDetectedCount(3),
      );
      expect(
        strings(TechnicianKeys.technicianDetectedCount, <String, Object?>{
          'count': 3,
        }),
        isNotEmpty,
      );
    },
  );

  test('notification.JOB_ASSIGNED resolves via raw flat path (en/ar)', () {
    // The inbox resolves server types through t.raw('notification.$type')
    // (inbox_format.dart:inboxTypeLabel) — parameterless technician keys.
    final en = _container(locale: 'en');
    addTearDown(en.dispose);
    final enStrings = en.read(uiStringsProvider);
    expect(
      inboxTypeLabel(enStrings, 'JOB_ASSIGNED'),
      lookupTechnicianLocalizations(const Locale('en')).notificationJOBASSIGNED,
    );
    expect(enStrings.raw('notification.JOB_ASSIGNED'), 'Inspection assigned');

    final ar = _container(locale: 'ar');
    addTearDown(ar.dispose);
    final arStrings = ar.read(uiStringsProvider);
    expect(
      inboxTypeLabel(arStrings, 'JOB_ASSIGNED'),
      lookupTechnicianLocalizations(const Locale('ar')).notificationJOBASSIGNED,
    );
    expect(inboxTypeLabel(arStrings, 'JOB_ASSIGNED'), isNotEmpty);
  });

  test(
    'language switch persists + syncs; throwing sync does not block',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final api = _RecordingTechnicianApi(throwOnSync: true);
      final container = _container(api: api);
      addTearDown(container.dispose);
      final controller = container.read(
        technicianBundledLocaleProvider.notifier,
      );
      await controller.setLanguage('es');
      expect(api.setMeLanguageCalls, <String>['es']);
      expect(container.read(technicianBundledLocaleProvider), 'es');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('bundled_ui_language_technician'), 'es');
    },
  );

  test('de is excluded: constant is en/ar/es/fr, de seeds to en', () {
    // Indirect date-init assertion (like L2-01/L2-02): technician main()
    // calls initializeDateFormatting for every code in
    // bundledSupportedLanguageCodes, so pinning the constant pins the
    // date-init list (no `de`, Q110).
    expect(bundledSupportedLanguageCodes, <String>['en', 'ar', 'es', 'fr']);
    expect(
      bundledSupportedLocales.map((locale) => locale.languageCode).toList(),
      bundledSupportedLanguageCodes,
    );
    expect(bundledSupportedLanguageCodes, isNot(contains('de')));
    final container = _container(locale: 'de');
    addTearDown(container.dispose);
    expect(container.read(technicianBundledLocaleProvider), 'en');
  });
}
