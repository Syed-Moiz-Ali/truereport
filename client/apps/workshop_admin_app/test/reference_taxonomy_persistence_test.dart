/// M1-10/W-G8: the workshop app must persist the reference taxonomy
/// (statuses, enums, content types) instead of keeping it in memory only.
///
/// Covers the app wiring (scope overrides the store with
/// [SharedPreferencesReferenceStore]) and the cache contract that wiring
/// unlocks: cold start serves persisted values while offline, a server
/// refresh rewrites them, and an empty/corrupt store never crashes.
library;

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';

/// Cache key the repository uses for live job statuses, plus the store's
/// `reference_data.` prefix.
const String _statusCacheKey = 'reference_data.statuses:job:live';

const List<Map<String, dynamic>> _persisted = <Map<String, dynamic>>[
  <String, dynamic>{
    'code': 'SCHEDULED',
    'labelKey': 'statusScheduled',
    'tone': 'info',
    'order': 2,
  },
];

const List<Map<String, dynamic>> _fresh = <Map<String, dynamic>>[
  ..._persisted,
  <String, dynamic>{
    'code': 'IN_PROGRESS',
    'labelKey': 'statusInProgress',
    'tone': 'info',
    'order': 4,
  },
];

class _FakeReferenceApi extends ApiClient {
  _FakeReferenceApi()
    : super(
        config: const ApiConfig(baseUrl: 'http://test', environment: 'test'),
      );

  Object? failure;
  ApiResponse? response;
  final List<String?> sentEtags = <String?>[];

  @override
  Future<ApiResponse> getConditional(
    String path, {
    String? etag,
    Map<String, dynamic>? query,
  }) async {
    sentEtags.add(etag);
    final Object? error = failure;
    if (error != null) throw error;
    return response!;
  }
}

ProviderContainer _container(_FakeReferenceApi api) {
  final container = ProviderContainer(
    // Riverpod 3 retries failed providers by default; these tests assert the
    // first-surfaced error, so disable retry.
    retry: (count, error) => null,
    overrides: [
      referenceApiProvider.overrideWithValue(api),
      referenceStoreProvider.overrideWithValue(
        SharedPreferencesReferenceStore(),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  const ApiFailure offline = ApiFailure(
    code: 'OFFLINE',
    messageKey: 'error.generic',
  );

  testWidgets('workshopAppScope persists the reference store', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    late ReferenceStore store;
    await tester.pumpWidget(
      workshopAppScope(
        child: Consumer(
          builder: (context, ref, child) {
            store = ref.watch(referenceStoreProvider);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(store, isA<SharedPreferencesReferenceStore>());
  });

  test('cold start serves the persisted taxonomy while offline', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _statusCacheKey: encodeCacheEntry('etag-persisted', _persisted),
    });
    final api = _FakeReferenceApi()..failure = offline;
    final container = _container(api);

    final records = await container.read(statusesProvider('job').future);
    expect(records.map((record) => record.code), <String>['SCHEDULED']);
    // Nothing was fetched conditionally from memory on a cold start.
    expect(api.sentEtags, <String?>[null]);
  });

  test('server refresh rewrites the persisted taxonomy', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _statusCacheKey: encodeCacheEntry('etag-old', _persisted),
    });
    final api = _FakeReferenceApi()
      ..response = const ApiResponse(
        statusCode: 200,
        etag: 'etag-new',
        data: _fresh,
      );
    final container = _container(api);

    final records = await container.read(statusesProvider('job').future);
    expect(records.map((record) => record.code), <String>[
      'SCHEDULED',
      'IN_PROGRESS',
    ]);

    final prefs = await SharedPreferences.getInstance();
    final cached = decodeCacheEntry(prefs.getString(_statusCacheKey)!);
    expect(cached?.etag, 'etag-new');
    expect(cached?.data, hasLength(2));
  });

  test(
    'corrupt stored JSON is ignored and the server value is persisted',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        _statusCacheKey: '{not-json',
      });
      final api = _FakeReferenceApi()
        ..response = const ApiResponse(
          statusCode: 200,
          etag: 'etag-new',
          data: _fresh,
        );
      final container = _container(api);

      final records = await container.read(statusesProvider('job').future);
      expect(records, hasLength(2));

      final prefs = await SharedPreferences.getInstance();
      expect(
        decodeCacheEntry(prefs.getString(_statusCacheKey)!)?.etag,
        'etag-new',
      );
    },
  );

  for (final MapEntry<String, Map<String, Object>> scenario
      in <String, Map<String, Object>>{
        'empty store': <String, Object>{},
        'corrupt store': <String, Object>{_statusCacheKey: '{not-json'},
      }.entries) {
    test('${scenario.key} + offline: error surfaces, defaults stay', () async {
      SharedPreferences.setMockInitialValues(scenario.value);
      final api = _FakeReferenceApi()..failure = offline;
      final container = _container(api);

      await expectLater(
        container.read(statusesProvider('job').future),
        throwsA(same(offline)),
      );
      // No taxonomy: the UI keeps its humanized-code/neutral-tone defaults.
      final records = container.read(statusesProvider('job')).value;
      expect(records, isNull);
      expect(referenceStatusText(records, 'IN_PROGRESS'), 'In Progress');
      expect(
        referenceStatusTone(records, 'IN_PROGRESS'),
        WorkshopStatusTone.neutral,
      );
    });
  }
}
