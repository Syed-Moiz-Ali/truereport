import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/governance/config_health_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/live_region_probe.dart';
import '../support/overrides.dart';
import 'checklist_test.dart';

final Map<String, String> w6TestMessages = <String, String>{
  ...checklistTestMessages,
  'filter.all': 'All',
  'status.healthy': 'Healthy',
  'checklist.health.allHealthyTitle': 'All configuration checks pass',
  'checklist.health.allHealthyBody': 'Your catalog is consistent and ready.',
  'checklist.health.totalChecks': 'Total checks',
  'checklist.health.issuesFound': 'Issues found',
  'checklist.health.issuesOne': '{count} issue found',
  'checklist.health.issuesMany': '{count} issues found',
  'checklist.health.affectedCount': '{count} affected',
  'button.health.review': 'Fix',
};

final ConfigHealth w6UnhealthyFixture = ConfigHealth.fromJson(
  const <String, dynamic>{
    'healthy': false,
    'checks': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'SAFETY_EVIDENCE',
        'severity': 'ERROR',
        'tone': 'danger',
        'entityType': 'ITEM',
        'messageEn': '2 safety items are missing photo evidence rules.',
        'messageAr': '2 safety items are missing photo evidence rules.',
        'affected': 2,
        'references': <String>['ENG_OIL', 'BRK_PAD', 'TYRE_TREAD', 'SUSP_ARM'],
      },
      <String, dynamic>{
        'code': 'RETIRED_OPTIONS',
        'severity': 'WARN',
        'tone': 'warning',
        'entityType': 'OPTION_SET',
        'messageEn': '1 option set uses a retired value.',
        'messageAr': '1 option set uses a retired value.',
        'affected': 1,
        'references': <String>['FLUID_GRADE'],
      },
      <String, dynamic>{
        'code': 'CUSTOM_UNKNOWN',
        'severity': 'INFO',
        'tone': 'neutral',
        'entityType': 'UNKNOWN_TYPE',
        'messageEn': 'Informational notice.',
        'messageAr': 'Informational notice.',
        'affected': 1,
        'references': <String>[],
      },
    ],
  },
);

final ConfigHealth w6HealthyFixture = ConfigHealth.fromJson(
  const <String, dynamic>{
    'healthy': true,
    'checks': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'PUBLISHED_ITEMS',
        'severity': 'OK',
        'tone': 'success',
        'entityType': 'ITEM',
        'messageEn': 'All active templates reference published items.',
        'messageAr': 'All active templates reference published items.',
        'affected': 0,
        'references': <String>[],
      },
    ],
  },
);

class _RecordingW6Api implements PlatformConfigApi {
  _RecordingW6Api({ConfigHealth? health})
    : health = health ?? w6UnhealthyFixture;

  ConfigHealth health;

  @override
  Future<ConfigHealth> configHealth() async {
    return health;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpW6Router(
  WidgetTester tester, {
  required Size size,
  required _RecordingW6Api api,
  required String initialLocation,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/checklist/health',
        builder: (_, state) => inShell(
          '/checklist/items',
          ConfigHealthPage(
            initialEntity: state.uri.queryParameters['entity'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/checklist/items',
        builder: (_, _) => const Scaffold(body: Text('ITEMS_ROUTE')),
      ),
      GoRoute(
        path: '/checklist/option-sets',
        builder: (_, _) => const Scaffold(body: Text('OPTION_SETS_ROUTE')),
      ),
      GoRoute(
        path: '/checklist/templates',
        builder: (_, _) => const Scaffold(body: Text('TEMPLATES_ROUTE')),
      ),
      GoRoute(
        path: '/profile/languages',
        builder: (_, _) => const Scaffold(body: Text('LANGUAGES_ROUTE')),
      ),
      GoRoute(
        path: '/checklist/categories',
        builder: (_, _) => const Scaffold(body: Text('CATEGORIES_ROUTE')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: platformBaseOverrides(
        messages: w6TestMessages,
        extra: [
          platformConfigApiProvider.overrideWithValue(api),
          configHealthProvider.overrideWith((_) => api.configHealth()),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(w6TestMessages),
        child: MaterialApp.router(
          locale: locale,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets(
    'config health: healthy, unhealthy groups, entity filter, refs +N, and Fix routes',
    (tester) async {
      expect(healthEntityRoute('ITEM'), '/checklist/items');
      expect(healthEntityRoute('OPTION_SET'), '/checklist/option-sets');
      expect(healthEntityRoute('TEMPLATE'), '/checklist/templates');
      expect(
        healthEntityRoute('LANGUAGE'),
        isNull,
        reason: 'the Languages module was removed (L5-01)',
      );
      expect(
        healthEntityRoute('DOCUMENT_TYPE'),
        isNull,
        reason: 'the Document Types module was removed (R4-01)',
      );
      expect(healthEntityRoute('CATEGORY'), '/checklist/categories');
      expect(healthEntityRoute('UNKNOWN'), isNull);

      // Healthy state
      await _pumpW6Router(
        tester,
        size: const Size(1440, 900),
        api: _RecordingW6Api(health: w6HealthyFixture),
        initialLocation: '/checklist/health',
      );
      expect(
        find.byKey(const Key('config-health-all-healthy')),
        findsOneWidget,
      );

      // Unhealthy state
      final router = await _pumpW6Router(
        tester,
        size: const Size(1440, 900),
        api: _RecordingW6Api(),
        initialLocation: '/checklist/health',
      );
      expect(
        find.byKey(const Key('health-check-card-SAFETY_EVIDENCE')),
        findsOneWidget,
      );
      expect(find.text('+1'), findsOneWidget);
      expect(
        find.byKey(const Key('health-fix-SAFETY_EVIDENCE')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('health-fix-CUSTOM_UNKNOWN')), findsNothing);

      // Entity filter updates ?entity=
      await tester.tap(find.byKey(const Key('config-health-entity-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OPTION_SET').last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('health-check-card-RETIRED_OPTIONS')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('health-check-card-SAFETY_EVIDENCE')),
        findsNothing,
      );
      expect(
        router.routeInformationProvider.value.uri.queryParameters['entity'],
        'OPTION_SET',
      );

      // Fix routes to owning screen
      await tester.tap(find.byKey(const Key('health-fix-RETIRED_OPTIONS')));
      await tester.pumpAndSettle();
      expect(find.text('OPTION_SETS_ROUTE'), findsOneWidget);
    },
  );

  testWidgets('config health issue count is a live region and announces once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final api = _RecordingW6Api();
    await _pumpW6Router(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/checklist/health',
    );
    final probe = LiveRegionProbe(tester)..start();

    expectLiveRegion(
      tester,
      find.byKey(const Key('config-health-issue-count')),
      '3 issues',
    );

    api.health = ConfigHealth.fromJson(const <String, dynamic>{
      'healthy': false,
      'checks': <Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'SAFETY_EVIDENCE',
          'severity': 'ERROR',
          'tone': 'danger',
          'entityType': 'ITEM',
          'messageEn': '2 safety items are missing photo evidence rules.',
          'messageAr': '2 safety items are missing photo evidence rules.',
          'affected': 2,
          'references': <String>[],
        },
      ],
    });
    ProviderScope.containerOf(tester.element(find.byType(ConfigHealthPage)))
        .invalidate(configHealthProvider);
    await tester.pumpAndSettle();

    expect(probe.take(), <String>['1 issue']);
    handle.dispose();
  });
}
