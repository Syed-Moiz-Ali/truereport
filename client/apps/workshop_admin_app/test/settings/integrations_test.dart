import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integrations_page.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';

const Map<String, String> _en = <String, String>{
  'staffCredentials': 'Credentials',
  'jobsPublicToken': 'Token',
  'delivery': 'Delivery',
  'telemetryIngestionKey': 'Telemetry Ingestion Key',
  'create': 'Create',
  'noData': 'No data yet',
  'commonLoadFailed': 'Could not load. Try again.',
  'retry': 'Retry',
  'linkRevoked': 'Revoked',
  'status.active': 'Active',
  'status.disabled': 'Disabled',
  'readOnlyVersion': 'Read-only version',
  'jobsRevokedAt': 'Revoked at',
  'jobsRevoke': 'Revoke',
  'actionFailed': 'Action failed',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'button.cancel': 'Cancel',
  'button.close': 'Close',
  'button.copy': 'Copy',
  'button.delete': 'Delete',
  'button.back': 'Back',
  'field.displayName': 'Display name',
  'validation.requiredField': 'This field is required.',
  'staffAccess': 'Access',
  'wsBranch': 'Branch',
  'jobsPickDateTime': 'Pick date & time',
  'notAvailable': 'Not available',
  'copied': 'Copied to clipboard',
  'technicianWarnings': 'Warnings',
  'temporaryPassword': 'Temporary password',
  'empty.title': 'No data yet',
  'status.blocked': 'Blocked',
};

Session _session(Role orgRole) => Session(
  accessToken: 'token',
  refreshToken: 'refresh',
  user: fixtureSession.user,
  memberships: const <Membership>[
    Membership(
      workshopId: 'ws-1',
      workshopName: 'Dubai Branch',
      role: Role.workshopAdmin,
    ),
  ],
  organisations: <OrganisationMembership>[
    OrganisationMembership(id: 'org-1', name: 'Al Rashid Group', role: orgRole),
  ],
  activeOrganisationId: 'org-1',
  activeWorkshopId: 'ws-1',
);

OrgApiKey _key({
  String id = 'key-1',
  String name = 'Report exporter',
  List<String> scopes = const <String>['jobs:read'],
  String? workshopId,
  DateTime? expiresAt,
  DateTime? revokedAt,
  DateTime? lastUsedAt,
}) => OrgApiKey(
  id: id,
  name: name,
  prefix: 'tr_abcd1234',
  scopes: scopes,
  workshopId: workshopId,
  expiresAt: expiresAt,
  revokedAt: revokedAt,
  lastUsedAt: lastUsedAt,
  createdAt: DateTime.utc(2026, 12, 1),
);

class _RecordingIntegrationsApi implements AdminApi {
  List<OrgApiKey> keys = <OrgApiKey>[];
  Object? listError;
  Object? createError;
  Object? revokeError;
  CreatedOrgApiKey created = CreatedOrgApiKey(
    apiKey: _key(id: 'key-new'),
    secret: 'tr_secret_value_shown_once',
  );
  final List<OrgApiKey> createdRequests = <OrgApiKey>[];
  final List<String> revoked = <String>[];
  final List<Map<String, Object?>> createCalls = <Map<String, Object?>>[];

  @override
  Future<List<OrgApiKey>> apiKeys() async {
    if (listError != null) throw listError!;
    return keys;
  }

  @override
  Future<List<OrgWebhook>> webhooks() async => const <OrgWebhook>[];

  @override
  Future<CreatedOrgApiKey> createApiKey({
    required String name,
    required List<String> scopes,
    String? workshopId,
    DateTime? expiresAt,
  }) async {
    createCalls.add(<String, Object?>{
      'name': name,
      'scopes': scopes,
      'workshopId': workshopId,
      'expiresAt': expiresAt,
    });
    if (createError != null) throw createError!;
    created = CreatedOrgApiKey(
      apiKey: _key(id: 'key-new', name: name, scopes: scopes),
      secret: 'tr_secret_value_shown_once',
    );
    keys = <OrgApiKey>[...keys, created.apiKey];
    return created;
  }

  @override
  Future<OrgApiKey> revokeApiKey(String id) async {
    if (revokeError != null) throw revokeError!;
    revoked.add(id);
    final target = keys.firstWhere((key) => key.id == id);
    final updated = _key(
      id: target.id,
      name: target.name,
      scopes: target.scopes,
      revokedAt: DateTime.utc(2026, 12, 17),
    );
    keys = <OrgApiKey>[for (final key in keys) key.id == id ? updated : key];
    return updated;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required _RecordingIntegrationsApi api,
  Session? session,
  Size size = const Size(1280, 900),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(
          () => TestAuthController(session ?? _session(Role.orgOwner)),
        ),
        adminApiProvider.overrideWithValue(api),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_en),
        child: MaterialApp(
          theme: wsTheme(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: inner ?? const SizedBox.shrink(),
          ),
          home: Scaffold(body: IntegrationsPage(onBack: () {})),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('owner sees the key list with prefix, scopes and status', (
    tester,
  ) async {
    final api = _RecordingIntegrationsApi()
      ..keys = <OrgApiKey>[
        _key(lastUsedAt: DateTime.now().subtract(const Duration(hours: 2))),
        _key(
          id: 'key-2',
          name: 'Legacy exporter',
          scopes: const <String>['reports:read'],
          workshopId: 'ws-1',
          expiresAt: DateTime.utc(2027, 1, 1),
          revokedAt: DateTime.utc(2026, 12, 10),
        ),
      ];
    await _pump(tester, api: api);

    expect(find.byKey(const Key('integrations-keys-card')), findsOneWidget);
    expect(find.byKey(const Key('integrations-keys-create')), findsOneWidget);
    expect(find.text('Report exporter'), findsOneWidget);
    expect(find.text('tr_abcd1234'), findsNWidgets(2));
    expect(find.text('jobs:read'), findsOneWidget);
    expect(find.text('reports:read'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Revoked'), findsOneWidget);
    // Org-wide key is read-only; branch-bound key is not.
    expect(find.text('Read-only version'), findsOneWidget);
    expect(find.byKey(const Key('api-key-revoke-key-1')), findsOneWidget);
    expect(find.byKey(const Key('api-key-revoke-key-2')), findsNothing);
  });

  testWidgets('area manager and branch admin get the locked state', (
    tester,
  ) async {
    final api = _RecordingIntegrationsApi()..keys = <OrgApiKey>[_key()];
    await _pump(tester, api: api, session: _session(Role.areaManager));
    expect(find.byKey(const Key('integrations-locked')), findsOneWidget);
    expect(find.byKey(const Key('integrations-keys-create')), findsNothing);

    await _pump(tester, api: api, session: _session(Role.workshopAdmin));
    expect(find.byKey(const Key('integrations-locked')), findsOneWidget);
    expect(find.byKey(const Key('integrations-tabs')), findsNothing);
  });

  testWidgets('org admin sees the tabs and the webhooks scaffold', (
    tester,
  ) async {
    final api = _RecordingIntegrationsApi();
    await _pump(tester, api: api, session: _session(Role.orgAdmin));

    expect(find.byKey(const Key('integrations-tabs')), findsOneWidget);
    expect(find.byKey(const Key('integrations-keys-empty')), findsOneWidget);
    await tester.tap(find.text('Delivery'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('integrations-webhooks-empty')),
      findsOneWidget,
    );
  });

  testWidgets('list loading, error and retry states', (tester) async {
    final api = _RecordingIntegrationsApi()..listError = StateError('boom');
    await _pump(tester, api: api);

    expect(find.byKey(const Key('integrations-keys-error')), findsOneWidget);

    api.listError = null;
    api.keys = <OrgApiKey>[_key()];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('integrations-keys-card')), findsOneWidget);
  });

  testWidgets('create sheet shows the secret once, copies it, then closes', (
    tester,
  ) async {
    final api = _RecordingIntegrationsApi();
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _pump(tester, api: api);
    await tester.tap(find.byKey(const Key('integrations-keys-create')));
    await tester.pumpAndSettle();

    // Nothing submitted yet: no name, no scope -> required errors.
    await tester.tap(find.byKey(const Key('create-api-key-submit')));
    await tester.pumpAndSettle();
    expect(find.text('This field is required.'), findsOneWidget);
    expect(api.createCalls, isEmpty);

    await tester.enterText(
      find.byKey(const Key('create-api-key-name')),
      'Nightly export',
    );
    await tester.tap(find.byKey(const Key('create-api-key-scope-jobs:read')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-api-key-submit')));
    await tester.pumpAndSettle();

    expect(api.createCalls, hasLength(1));
    expect(api.createCalls.single['name'], 'Nightly export');
    expect(api.createCalls.single['scopes'], <String>['jobs:read']);
    expect(api.createCalls.single['workshopId'], isNull);

    // Secret-once sheet: the raw key appears exactly once, never the prefix.
    expect(find.byKey(const Key('api-key-secret-warning')), findsOneWidget);
    expect(find.text('tr_secret_value_shown_once'), findsOneWidget);

    await tester.tap(find.byKey(const Key('api-key-secret-copy')));
    await tester.pumpAndSettle();
    expect(copied, 'tr_secret_value_shown_once');

    await tester.tap(find.byKey(const Key('api-key-secret-close')));
    await tester.pumpAndSettle();
    expect(find.text('tr_secret_value_shown_once'), findsNothing);
    // The refreshed list shows the new key.
    expect(find.text('Nightly export'), findsOneWidget);
  });

  testWidgets('write scope requires a branch and sends it', (tester) async {
    final api = _RecordingIntegrationsApi();
    await _pump(tester, api: api);

    await tester.tap(find.byKey(const Key('integrations-keys-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('create-api-key-name')),
      'Tech intake',
    );
    // Read-only scope: no branch picker, org-wide key.
    await tester.tap(find.byKey(const Key('create-api-key-scope-jobs:read')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('create-api-key-branch')), findsNothing);
    // Write scope: the branch picker appears, defaulted to the active branch.
    await tester.tap(find.byKey(const Key('create-api-key-scope-jobs:create')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('create-api-key-branch')), findsOneWidget);
    expect(find.text('Dubai Branch'), findsWidgets);

    await tester.tap(find.byKey(const Key('create-api-key-submit')));
    await tester.pumpAndSettle();

    expect(api.createCalls, hasLength(1));
    expect(api.createCalls.single['workshopId'], 'ws-1');
    expect(api.createCalls.single['scopes'], <String>[
      'jobs:read',
      'jobs:create',
    ]);
    await tester.tap(find.byKey(const Key('api-key-secret-close')));
    await tester.pumpAndSettle();
  });

  testWidgets('create failure keeps the sheet open with an error banner', (
    tester,
  ) async {
    final api = _RecordingIntegrationsApi()..createError = StateError('boom');
    await _pump(tester, api: api);

    await tester.tap(find.byKey(const Key('integrations-keys-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('create-api-key-name')),
      'Broken',
    );
    await tester.tap(
      find.byKey(const Key('create-api-key-scope-reports:read')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-api-key-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create-api-key-error')), findsOneWidget);
    expect(find.byKey(const Key('api-key-secret-warning')), findsNothing);
  });

  testWidgets('revoke confirms, calls the API and refreshes the row', (
    tester,
  ) async {
    final api = _RecordingIntegrationsApi()
      ..keys = <OrgApiKey>[
        _key(
          id: 'key-1',
          workshopId: 'ws-1',
          scopes: const <String>['jobs:read'],
        ),
      ];
    await _pump(tester, api: api);

    await tester.tap(find.byKey(const Key('api-key-revoke-key-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('api-key-revoke-confirm')), findsOneWidget);

    await tester.tap(find.byKey(const Key('api-key-revoke-confirm')));
    await tester.pumpAndSettle();

    expect(api.revoked, <String>['key-1']);
    expect(find.text('Revoked'), findsWidgets);
    expect(find.byKey(const Key('api-key-revoke-key-1')), findsNothing);
  });

  testWidgets('390 width at 200% text scale lays out without overflow', (
    tester,
  ) async {
    final api = _RecordingIntegrationsApi()
      ..keys = <OrgApiKey>[
        _key(workshopId: 'ws-1', expiresAt: DateTime.utc(2027, 1, 1)),
      ];
    await _pump(tester, api: api, size: const Size(390, 844), textScale: 2.0);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('integrations-screen')), findsOneWidget);
    expect(find.byKey(const Key('integrations-keys-card')), findsOneWidget);
  });
}
