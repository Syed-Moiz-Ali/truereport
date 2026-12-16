import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/audit/audit_page.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/live_region_probe.dart';
import '../support/overrides.dart';
import '../support/shot.dart';

final Map<String, String> w8bTestMessages = <String, String>{
  ...platformShellMessages,
  'button.close': 'Close',
  'button.retry': 'Retry',
  'button.cancel': 'Cancel',
  'button.previous': 'Previous',
  'button.next': 'Next',
  'state.error': 'Something went wrong',
  'status.healthy': 'Healthy',
  'button.clearFilters': 'Clear filters',
  'field.reason': 'Reason',
  'page.audit.title': 'Audit log',
  'auditExportButton': 'Export',
  'auditExportedToast': 'Downloaded {filename}',
  'auditExportEmpty': 'Nothing to export',
  'auditTotalEvents': '{count} events',
  'auditEmptyTitle': 'No events match these filters',
  'auditEmptyBody': 'Try clearing the filters to see more events.',
  'auditDateRangeError': 'To date must be on or after From date.',
  'auditDateClear': 'Clear date',
  'auditAnyDate': 'Any date',
  'auditAllActions': 'All actions',
  'auditAllTypes': 'All types',
  'auditAllRoles': 'All roles',
  'auditMetadata': 'Metadata',
  'auditDetailId': 'ID',
  'auditSort': 'Sort',
  'filter.audit.search': 'Search audit events',
  'filter.audit.action': 'Action',
  'filter.audit.entityType': 'Entity type',
  'filter.audit.actor': 'Actor',
  'filter.audit.dateFrom': 'From date',
  'filter.audit.dateTo': 'To date',
  'filter.audit.newestFirst': 'Newest first',
  'filter.audit.oldestFirst': 'Oldest first',
  'button.audit.exportCsv': 'Export CSV',
  'button.audit.exportJson': 'Export JSON',
  'table.audit.entity': 'Entity',
  'table.audit.actor': 'Actor',
  'table.audit.occurredAt': 'When',
  'pagination.pageInfo': 'Page {page} of {pages} · {total} events',
  'translationReviewFilters': 'Filters',
  'translationReviewApply': 'Apply',
  'translationReviewReset': 'Reset',
};

PlatformAuditEvent _event(Map<String, dynamic> json) =>
    PlatformAuditEvent.fromJson(json);

final List<PlatformAuditEvent> w8bEvents = <PlatformAuditEvent>[
  _event(const <String, dynamic>{
    'id': 'aud-1',
    'action': 'WORKSHOP_CREATED',
    'entityType': 'WORKSHOP',
    'entityId': 'ws-1',
    'actorRole': 'PLATFORM_ADMIN',
    'actorUserId': 'user-123456789',
    'workshopId': 'ws-1',
    'occurredAt': '2026-12-02T18:50:00Z',
    'reasonCode': 'ONBOARDING',
    'metadataJson': '{"name":"Al Rashid Motors"}',
  }),
  _event(const <String, dynamic>{
    'id': 'aud-2',
    'action': 'ITEM_PUBLISHED',
    'entityType': 'ITEM',
    'entityId': '12345678-1234-1234-1234-123456789abc',
    'actorRole': 'PLATFORM_ADMIN',
    'actorUserId': 'user-abcdef123',
    'occurredAt': '2026-12-10T05:41:00Z',
    'reasonCode': '',
    'metadataJson': 'plain text metadata',
  }),
  _event(const <String, dynamic>{
    'id': 'aud-3',
    'action': 'WORKSHOP_CREATED',
    'entityType': 'WORKSHOP',
    'entityId': 'ws-2',
    'actorRole': 'WORKSHOP_ADMIN',
    'occurredAt': '2026-12-01T10:00:00Z',
    'reasonCode': 'MANUAL_CORRECTION',
    'metadataJson': '{"count":3,"ok":true}',
  }),
];

List<PlatformAuditEvent> _generatedEvents(int count) => <PlatformAuditEvent>[
  for (var i = 1; i <= count; i++)
    _event(<String, dynamic>{
      'id': 'aud-gen-$i',
      'action': 'WORKSHOP_CREATED',
      'entityType': 'WORKSHOP',
      'entityId': 'gen-$i',
      'actorRole': 'PLATFORM_ADMIN',
      'occurredAt':
          '2026-12-${(i % 28 + 1).toString().padLeft(2, '0')}T10:00:00Z',
      'reasonCode': '',
      'metadataJson': '',
    }),
];

typedef PageCall = ({
  String action,
  String entityType,
  String actor,
  String dateFrom,
  String dateTo,
  String search,
  String sort,
  int page,
  int size,
});
typedef ExportCall = ({
  String format,
  String? action,
  String? entityType,
  String? actor,
  String? dateFrom,
  String? dateTo,
  String? search,
  String? sort,
});

class RecordingAuditApi implements PlatformConfigApi {
  RecordingAuditApi({List<PlatformAuditEvent>? events})
    : universe = events ?? w8bEvents;

  List<PlatformAuditEvent> universe;
  bool pageError = false;
  Completer<AuditEventPage>? pageCompleter;

  final List<PageCall> pageCalls = <PageCall>[];
  final List<ExportCall> exportCalls = <ExportCall>[];

  bool _matches(
    PlatformAuditEvent e, {
    required String action,
    required String entityType,
    required String actor,
    required String dateFrom,
    required String dateTo,
    required String search,
  }) {
    bool contains(String haystack, String needle) =>
        haystack.toLowerCase().contains(needle.toLowerCase());
    if (action.isNotEmpty && e.action.toLowerCase() != action.toLowerCase()) {
      return false;
    }
    if (entityType.isNotEmpty &&
        e.entityType.toLowerCase() != entityType.toLowerCase()) {
      return false;
    }
    if (actor.isNotEmpty) {
      final needle = actor.trim().toLowerCase();
      final actorId = (e.actorUserId ?? '').toLowerCase();
      final role = e.actorRole.toLowerCase();
      if (!actorId.contains(needle) && !role.contains(needle)) return false;
    }
    if (dateFrom.isNotEmpty && e.occurredAt.compareTo(dateFrom) < 0) {
      return false;
    }
    if (dateTo.isNotEmpty) {
      var end = dateTo;
      if (end.length == 10) end = '${end}T23:59:59.999999';
      if (e.occurredAt.compareTo(end) > 0) return false;
    }
    if (search.isNotEmpty) {
      return contains(e.action, search) ||
          contains(e.entityType, search) ||
          contains(e.entityId, search) ||
          contains(e.actorRole, search) ||
          contains(e.actorUserId ?? '', search);
    }
    return true;
  }

  @override
  Future<AuditEventPage> auditEventsPage({
    String? action,
    String? entityType,
    String? actor,
    String? dateFrom,
    String? dateTo,
    String? search,
    String sort = 'occurredAt,desc',
    int page = 0,
    int size = 25,
  }) async {
    pageCalls.add((
      action: action ?? '',
      entityType: entityType ?? '',
      actor: actor ?? '',
      dateFrom: dateFrom ?? '',
      dateTo: dateTo ?? '',
      search: search ?? '',
      sort: sort,
      page: page,
      size: size,
    ));
    final completer = pageCompleter;
    if (completer != null) return completer.future;
    if (pageError) throw StateError('audit boom');
    var filtered = universe
        .where(
          (e) => _matches(
            e,
            action: action ?? '',
            entityType: entityType ?? '',
            actor: actor ?? '',
            dateFrom: dateFrom ?? '',
            dateTo: dateTo ?? '',
            search: search ?? '',
          ),
        )
        .toList(growable: false);
    filtered = List<PlatformAuditEvent>.from(filtered);
    if (sort == 'occurredAt,asc') {
      filtered.sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    } else {
      filtered.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    }
    final start = page * size;
    final slice = start >= filtered.length
        ? const <PlatformAuditEvent>[]
        : filtered.sublist(
            start,
            start + size > filtered.length ? filtered.length : start + size,
          );
    return AuditEventPage(
      items: slice,
      total: filtered.length,
      page: page,
      size: size,
    );
  }

  @override
  Future<List<int>> exportAuditEvents({
    required String format,
    String? action,
    String? entityType,
    String? actor,
    String? dateFrom,
    String? dateTo,
    String? search,
    String sort = 'occurredAt,desc',
  }) async {
    exportCalls.add((
      format: format,
      action: action,
      entityType: entityType,
      actor: actor,
      dateFrom: dateFrom,
      dateTo: dateTo,
      search: search,
      sort: sort,
    ));
    return <int>[1, 2, 3];
  }

  @override
  Future<List<PlatformAuditEvent>> auditEvents() async => universe;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

List<Override> w8bOverrides({
  RecordingAuditApi? api,
  List<Override> extra = const <Override>[],
}) {
  return platformBaseOverrides(
    messages: w8bTestMessages,
    extra: <Override>[
      platformConfigApiProvider.overrideWithValue(api ?? RecordingAuditApi()),
      ...extra,
    ],
  );
}

Future<void> _pumpAudit(
  WidgetTester tester, {
  RecordingAuditApi? api,
  Size size = const Size(1440, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  String? initialQuery,
  String? initialAction,
  String? initialEntity,
  String? initialRole,
  String? initialFrom,
  String? initialTo,
  String? initialSort,
  String? initialPage,
  List<Override> extra = const <Override>[],
}) {
  return pumpShot(
    tester,
    size: size,
    locale: locale,
    textScale: textScale,
    messages: w8bTestMessages,
    overrides: w8bOverrides(api: api, extra: extra),
    child: AuditLogPage(
      initialQuery: initialQuery,
      initialAction: initialAction,
      initialEntity: initialEntity,
      initialRole: initialRole,
      initialFrom: initialFrom,
      initialTo: initialTo,
      initialSort: initialSort,
      initialPage: initialPage,
    ),
  );
}

Future<GoRouter> _pumpAuditRouter(
  WidgetTester tester, {
  required RecordingAuditApi api,
  required String initialUri,
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final router = GoRouter(
    initialLocation: initialUri,
    routes: <RouteBase>[
      GoRoute(
        path: '/audit-log',
        builder: (context, state) => inShell(
          '/audit-log',
          AuditLogPage(
            initialQuery: state.uri.queryParameters['q'],
            initialAction: state.uri.queryParameters['action'],
            initialEntity: state.uri.queryParameters['entity'],
            initialRole: state.uri.queryParameters['role'],
            initialFrom: state.uri.queryParameters['from'],
            initialTo: state.uri.queryParameters['to'],
            initialSort: state.uri.queryParameters['sort'],
            initialPage: state.uri.queryParameters['page'],
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: w8bOverrides(api: api),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(w8bTestMessages),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: platformTheme(),
          routerConfig: router,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const <Locale>[Locale('en')],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

String _uri(GoRouter router) =>
    router.routeInformationProvider.value.uri.toString();

void _cleanupExportFiles() {
  for (final name in <String>['audit-events.csv', 'audit-events.json']) {
    final file = File(name);
    if (file.existsSync()) file.deleteSync();
  }
}

void main() {
  testWidgets(
    'table renders humanized actions, localized times and subtitle total',
    (tester) async {
      final api = RecordingAuditApi();
      await _pumpAudit(tester, api: api);

      expect(find.text('3 events'), findsOneWidget);
      expect(find.text('Workshop created'), findsWidgets);
      expect(find.text('Item published'), findsOneWidget);
      expect(find.textContaining('Dec 2, 2026'), findsWidgets);
      expect(find.byKey(const Key('audit-row-aud-1')), findsOneWidget);
      expect(find.byKey(const Key('audit-row-aud-2')), findsOneWidget);
    },
  );

  testWidgets('row opens detail with parsed metadata and actor ids', (
    tester,
  ) async {
    await _pumpAudit(tester);

    await tester.tap(find.byKey(const Key('audit-row-aud-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('audit-detail-sheet')), findsOneWidget);
    expect(find.text('Al Rashid Motors'), findsOneWidget);
    expect(find.textContaining('user-123'), findsOneWidget);
    expect(find.text('2026-12-02T18:50:00Z'), findsOneWidget);
    expect(find.textContaining('ws-1'), findsWidgets);
    // Reason shows the humanized label only, and the workshop row is not
    // duplicated when workshopId equals the entity id (aud-1: both ws-1).
    expect(find.text('Onboarding'), findsWidgets);
    expect(find.text('ONBOARDING'), findsNothing);
    expect(find.text('ws-1'), findsNothing);
    expect(find.byKey(const Key('audit-detail-close')), findsOneWidget);
  });

  testWidgets('raw metadata falls back to the mono block', (tester) async {
    await _pumpAudit(tester);

    await tester.tap(find.byKey(const Key('audit-row-aud-2')));
    await tester.pumpAndSettle();

    expect(find.text('plain text metadata'), findsOneWidget);
  });

  testWidgets(
    'action/entity/role selects send served codes; options stay constant',
    (tester) async {
      final api = RecordingAuditApi();
      await _pumpAudit(tester, api: api);

      await tester.tap(find.byKey(const Key('audit-filter-action')));
      await tester.pumpAndSettle();
      expect(find.text('Workshop created'), findsWidgets);
      expect(find.text('Item published'), findsWidgets);
      await tester.tap(find.text('Workshop created').last);
      await tester.pumpAndSettle();
      expect(api.pageCalls.last.action, 'WORKSHOP_CREATED');
      expect(find.text('Item published'), findsNothing);

      // Options derive from the unfiltered page: still complete while filtered.
      await tester.tap(find.byKey(const Key('audit-filter-action')));
      await tester.pumpAndSettle();
      expect(find.text('Item published'), findsWidgets);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('audit-filter-entity')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workshop').last);
      await tester.pumpAndSettle();
      expect(api.pageCalls.last.entityType, 'WORKSHOP');

      await tester.tap(find.byKey(const Key('audit-filter-role')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Platform Admin').last);
      await tester.pumpAndSettle();
      expect(api.pageCalls.last.actor, 'PLATFORM_ADMIN');

      final optionsCalls = api.pageCalls
          .where((call) => call.size == 100)
          .length;
      expect(optionsCalls, 1);
    },
  );

  testWidgets('date range from deep link sends ISO dates to the API', (
    tester,
  ) async {
    final api = RecordingAuditApi();
    await _pumpAudit(
      tester,
      api: api,
      initialFrom: '2026-12-02',
      initialTo: '2026-12-09',
    );
    expect(api.pageCalls.last.dateFrom, '2026-12-02');
    expect(api.pageCalls.last.dateTo, '2026-12-09');
    expect(find.textContaining('Dec 2, 2026'), findsWidgets);
  });

  testWidgets('to before from is rejected inline and not queried', (
    tester,
  ) async {
    final api = RecordingAuditApi();
    await _pumpAudit(tester, api: api, initialFrom: '2026-12-10');

    final callsBefore = api.pageCalls.length;
    await tester.tap(find.byKey(const Key('audit-filter-to')));
    await tester.pumpAndSettle();
    // Calendar for the current month: tap day 5, then OK.
    await tester.tap(find.text('5').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('audit-date-range-error')), findsOneWidget);
    expect(find.text('To date must be on or after From date.'), findsOneWidget);
    expect(api.pageCalls.length, callsBefore);
  });

  testWidgets('clear all resets filters and search', (tester) async {
    final api = RecordingAuditApi();
    await _pumpAudit(
      tester,
      api: api,
      initialAction: 'WORKSHOP_CREATED',
      initialQuery: 'workshop',
    );
    expect(api.pageCalls.last.action, 'WORKSHOP_CREATED');

    await tester.tap(find.byKey(const Key('audit-clear-filters')));
    await tester.pumpAndSettle();

    expect(api.pageCalls.last.action, '');
    expect(api.pageCalls.last.search, '');
    expect(find.text('Item published'), findsOneWidget);
  });

  testWidgets('URL deep link and back delivery round-trip page and filters', (
    tester,
  ) async {
    final api = RecordingAuditApi(events: _generatedEvents(30));
    final router = await _pumpAuditRouter(
      tester,
      api: api,
      initialUri: '/audit-log?page=1',
    );
    // Deep link page=1 is the 0-based second page.
    expect(api.pageCalls.last.page, 1);
    expect(find.textContaining('Page 2 of 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('audit-page-prev')));
    await tester.pumpAndSettle();
    expect(_uri(router), isNot(contains('page=')));
    expect(find.textContaining('Page 1 of 2'), findsOneWidget);

    router.go('/audit-log?page=1&action=WORKSHOP_CREATED');
    await tester.pumpAndSettle();
    expect(find.textContaining('Page 2 of 2'), findsOneWidget);
    expect(api.pageCalls.last.action, 'WORKSHOP_CREATED');
  });

  testWidgets('pagination boundaries disable prev and next at the ends', (
    tester,
  ) async {
    final api = RecordingAuditApi(events: _generatedEvents(30));
    await _pumpAudit(tester, api: api);

    expect(find.text('Page 1 of 2 · 30 events'), findsOneWidget);
    var prev = tester.widgetList<PtIconButton>(find.byType(PtIconButton));
    final prevBtn = tester.widget<PtIconButton>(
      find.byKey(const Key('audit-page-prev')),
    );
    final nextBtn = tester.widget<PtIconButton>(
      find.byKey(const Key('audit-page-next')),
    );
    expect(prevBtn.onPressed, isNull);
    expect(nextBtn.onPressed, isNotNull);
    expect(prev.length, greaterThan(0));

    await tester.ensureVisible(find.byKey(const Key('audit-page-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('audit-page-next')));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 2 · 30 events'), findsOneWidget);
    expect(
      tester
          .widget<PtIconButton>(find.byKey(const Key('audit-page-next')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<PtIconButton>(find.byKey(const Key('audit-page-prev')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'export menu sends csv with current filters and toasts filename',
    (tester) async {
      addTearDown(_cleanupExportFiles);
      final api = RecordingAuditApi();
      await _pumpAudit(tester, api: api, initialAction: 'WORKSHOP_CREATED');

      await tester.tap(find.byKey(const Key('audit-export')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('audit-export-csv')));
      await tester.pumpAndSettle();

      expect(api.exportCalls.length, 1);
      expect(api.exportCalls.single.format, 'csv');
      expect(api.exportCalls.single.action, 'WORKSHOP_CREATED');
      expect(find.text('Downloaded audit-events.csv'), findsOneWidget);
    },
  );

  testWidgets('export json uses the same filtered query', (tester) async {
    addTearDown(_cleanupExportFiles);
    final api = RecordingAuditApi();
    await _pumpAudit(tester, api: api, initialEntity: 'ITEM');

    await tester.tap(find.byKey(const Key('audit-export')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('audit-export-json')));
    await tester.pumpAndSettle();

    expect(api.exportCalls.single.format, 'json');
    expect(api.exportCalls.single.entityType, 'ITEM');
    expect(find.text('Downloaded audit-events.json'), findsOneWidget);
  });

  testWidgets('export with zero rows toasts without calling the API', (
    tester,
  ) async {
    final api = RecordingAuditApi(events: const <PlatformAuditEvent>[]);
    await _pumpAudit(tester, api: api);

    await tester.tap(find.byKey(const Key('audit-export')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('audit-export-csv')));
    await tester.pumpAndSettle();

    expect(api.exportCalls, isEmpty);
    expect(find.text('Nothing to export'), findsOneWidget);
  });

  testWidgets('phone filters sheet stages selects and applies on Apply', (
    tester,
  ) async {
    final api = RecordingAuditApi();
    await _pumpAudit(tester, api: api, size: const Size(390, 844));

    expect(find.byKey(const Key('audit-filter-action')), findsNothing);
    await tester.tap(find.byKey(const Key('audit-filters-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('audit-filter-action')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Item published').last);
    await tester.pumpAndSettle();
    expect(api.pageCalls.last.action, isNot('ITEM_PUBLISHED'));

    await tester.tap(find.byKey(const Key('audit-filters-apply')));
    await tester.pumpAndSettle();
    expect(api.pageCalls.last.action, 'ITEM_PUBLISHED');
    expect(
      find.descendant(
        of: find.byKey(const Key('audit-filters-button')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('loading shows the skeleton and error shows retry', (
    tester,
  ) async {
    final loadingApi = RecordingAuditApi(events: _generatedEvents(3))
      ..pageCompleter = Completer<AuditEventPage>();
    await _pumpAudit(tester, api: loadingApi);
    expect(find.byKey(const Key('audit-loading')), findsOneWidget);

    final errorApi = RecordingAuditApi()..pageError = true;
    await _pumpAudit(tester, api: errorApi);
    expect(find.byKey(const Key('audit-error')), findsOneWidget);
    expect(find.text('Retry'), findsWidgets);
  });

  testWidgets('phone pager clears the floating export pill', (tester) async {
    final api = RecordingAuditApi(events: _generatedEvents(30));
    await _pumpAudit(tester, api: api, size: const Size(390, 844));

    final nextFinder = find.byKey(const Key('audit-page-next'));
    await tester.scrollUntilVisible(
      nextFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final nextRect = tester.getRect(nextFinder);
    final pillRect = tester.getRect(find.byType(PtFloatingAction));
    expect(nextRect.overlaps(pillRect), isFalse);

    await tester.tap(nextFinder);
    await tester.pumpAndSettle();
    expect(find.textContaining('Page 2 of 2'), findsOneWidget);
  });

  testWidgets('phone, RTL and 200% render cleanly', (tester) async {
    await _pumpAudit(tester, size: const Size(390, 844));
    expect(tester.takeException(), isNull);

    await _pumpAudit(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(PtFloatingAction), findsOneWidget);
  });

  testWidgets('audit total is a live region and announces once when filtered', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pumpAudit(tester);
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(
      tester,
      find.byKey(const Key('audit-total-events')),
      '3 events',
    );

    await tester.enterText(find.byKey(const Key('audit-search')), 'WORKSHOP');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    // Two of the three events are workshop events.
    expect(probe.take(), <String>['2 events']);
    handle.dispose();
  });
}
