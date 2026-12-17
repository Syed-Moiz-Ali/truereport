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

/// M5-04 Delivery tab: subscription list, create with the secret-once sheet,
/// test ping, delivery history and deactivation against the M5-04 contract.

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
  'status.inactive': 'Inactive',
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
  'deliveryHistory': 'Delivery history',
  'deliveryAttempts': 'Attempts',
  'deliveryNextAttempt': 'Next attempt',
  'deliveryError': 'Last error',
  'deliverySent': 'Delivery sent',
  'deliveryStatusQueued': 'Queued',
  'deliveryStatusSent': 'Sent',
  'deliveryStatusFailed': 'Failed',
  'deliveryStatusDeadLetter': 'Dead letter',
};

Session _session() => Session(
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
  organisations: const <OrganisationMembership>[
    OrganisationMembership(
      id: 'org-1',
      name: 'Al Rashid Group',
      role: Role.orgOwner,
    ),
  ],
  activeOrganisationId: 'org-1',
  activeWorkshopId: 'ws-1',
);

OrgWebhook _webhook({
  String id = 'wh-1',
  String url = 'https://hooks.example.com/truereport',
  List<String> events = const <String>['JOB_APPROVED'],
  bool active = true,
}) => OrgWebhook(
  id: id,
  url: url,
  events: events,
  active: active,
  createdAt: DateTime.utc(2026, 12, 1),
);

WebhookDelivery _delivery({
  String id = 'd-1',
  String status = 'SENT',
  int attempts = 1,
  int? responseStatus = 200,
}) => WebhookDelivery(
  id: id,
  eventId: 'evt-1',
  eventType: 'JOB_APPROVED',
  status: status,
  attempts: attempts,
  responseStatus: responseStatus,
  createdAt: DateTime.utc(2026, 12, 10),
);

class _RecordingWebhooksApi implements AdminApi {
  List<OrgWebhook> hooks = <OrgWebhook>[];
  Object? listError;
  Object? createError;
  Object? testError;
  WebhookDeliveryPage deliveryPage = const WebhookDeliveryPage(
    items: <WebhookDelivery>[],
    total: 0,
    page: 0,
    size: 20,
  );
  WebhookTestResult testResult = const WebhookTestResult(
    delivered: true,
    responseStatus: 200,
  );
  final List<Map<String, Object?>> createCalls = <Map<String, Object?>>[];
  final List<String> deleted = <String>[];
  final List<String> tested = <String>[];
  final List<String> deliveryReads = <String>[];

  @override
  Future<List<OrgWebhook>> webhooks() async {
    if (listError != null) throw listError!;
    return hooks;
  }

  @override
  Future<CreatedOrgWebhook> createWebhook({
    required String url,
    required List<String> events,
    String? description,
  }) async {
    createCalls.add(<String, Object?>{
      'url': url,
      'events': events,
      'description': description,
    });
    if (createError != null) throw createError!;
    final created = _webhook(id: 'wh-new', url: url, events: events);
    hooks = <OrgWebhook>[...hooks, created];
    return CreatedOrgWebhook(webhook: created, secret: 'whsec_shown_once');
  }

  @override
  Future<void> deleteWebhook(String id) async {
    deleted.add(id);
    hooks = <OrgWebhook>[
      for (final hook in hooks)
        hook.id == id
            ? _webhook(
                id: hook.id,
                url: hook.url,
                events: hook.events,
                active: false,
              )
            : hook,
    ];
  }

  @override
  Future<WebhookTestResult> testWebhook(String id) async {
    tested.add(id);
    if (testError != null) throw testError!;
    return testResult;
  }

  @override
  Future<WebhookDeliveryPage> webhookDeliveries(
    String id, {
    int page = 0,
    int size = 20,
  }) async {
    deliveryReads.add(id);
    return deliveryPage;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required _RecordingWebhooksApi api,
  Size size = const Size(1280, 900),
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
          () => TestAuthController(_session()),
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
          home: Scaffold(body: IntegrationsPage(onBack: () {})),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delivery'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists subscriptions with event chips and status', (
    tester,
  ) async {
    final api = _RecordingWebhooksApi()
      ..hooks = <OrgWebhook>[
        _webhook(events: const <String>['JOB_APPROVED', 'REPORT_READY']),
        _webhook(
          id: 'wh-2',
          url: 'https://old.example.com/hook',
          events: const <String>['INVOICE_PAID'],
          active: false,
        ),
      ];
    await _pump(tester, api: api);

    expect(find.byKey(const Key('integrations-webhooks-card')), findsOneWidget);
    expect(find.text('https://hooks.example.com/truereport'), findsOneWidget);
    expect(find.text('JOB_APPROVED'), findsOneWidget);
    expect(find.text('REPORT_READY'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);
    // Inactive subscriptions keep history but cannot be tested or deleted.
    expect(find.byKey(const Key('webhook-test-wh-1')), findsOneWidget);
    expect(find.byKey(const Key('webhook-delete-wh-1')), findsOneWidget);
    expect(find.byKey(const Key('webhook-test-wh-2')), findsNothing);
    expect(find.byKey(const Key('webhook-delete-wh-2')), findsNothing);
    expect(find.byKey(const Key('webhook-history-wh-2')), findsOneWidget);
  });

  testWidgets('empty state offers the only create CTA', (tester) async {
    final api = _RecordingWebhooksApi();
    await _pump(tester, api: api);

    expect(
      find.byKey(const Key('integrations-webhooks-empty')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('integrations-webhooks-create')),
      findsOneWidget,
    );
  });

  testWidgets('list error retries into the loaded list', (tester) async {
    final api = _RecordingWebhooksApi()..listError = StateError('boom');
    await _pump(tester, api: api);

    expect(
      find.byKey(const Key('integrations-webhooks-error')),
      findsOneWidget,
    );
    api.listError = null;
    api.hooks = <OrgWebhook>[_webhook()];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('integrations-webhooks-card')), findsOneWidget);
  });

  testWidgets('create sheet validates, submits and shows the secret once', (
    tester,
  ) async {
    final api = _RecordingWebhooksApi();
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
    await tester.tap(find.byKey(const Key('integrations-webhooks-create')));
    await tester.pumpAndSettle();

    // Nothing submitted yet: required URL and at least one event.
    await tester.tap(find.byKey(const Key('create-webhook-submit')));
    await tester.pumpAndSettle();
    expect(api.createCalls, isEmpty);
    expect(find.text('This field is required.'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('create-webhook-url')),
      'https://hooks.example.com/new',
    );
    await tester.tap(find.byKey(const Key('create-webhook-event-JOB_CREATED')));
    await tester.tap(
      find.byKey(const Key('create-webhook-event-INVOICE_PAID')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-webhook-submit')));
    await tester.pumpAndSettle();

    expect(api.createCalls, hasLength(1));
    expect(api.createCalls.single['url'], 'https://hooks.example.com/new');
    // Catalogue order, not tap order.
    expect(api.createCalls.single['events'], <String>[
      'JOB_CREATED',
      'INVOICE_PAID',
    ]);

    // Secret-once sheet: raw secret, copy, close.
    expect(find.byKey(const Key('webhook-secret-warning')), findsOneWidget);
    expect(find.text('whsec_shown_once'), findsOneWidget);
    await tester.tap(find.byKey(const Key('webhook-secret-copy')));
    await tester.pumpAndSettle();
    expect(copied, 'whsec_shown_once');
    await tester.tap(find.byKey(const Key('webhook-secret-close')));
    await tester.pumpAndSettle();
    expect(find.text('whsec_shown_once'), findsNothing);
    expect(find.text('https://hooks.example.com/new'), findsOneWidget);
  });

  testWidgets('create failure keeps the sheet open with an error', (
    tester,
  ) async {
    final api = _RecordingWebhooksApi()..createError = StateError('boom');
    await _pump(tester, api: api);
    await tester.tap(find.byKey(const Key('integrations-webhooks-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('create-webhook-url')),
      'https://hooks.example.com/x',
    );
    await tester.tap(find.byKey(const Key('create-webhook-event-JOB_CREATED')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-webhook-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create-webhook-error')), findsOneWidget);
    expect(find.byKey(const Key('create-webhook-url')), findsOneWidget);
  });

  testWidgets('test ping reports success and refreshes the log', (
    tester,
  ) async {
    final api = _RecordingWebhooksApi()..hooks = <OrgWebhook>[_webhook()];
    await _pump(tester, api: api);

    await tester.tap(find.byKey(const Key('webhook-test-wh-1')));
    await tester.pumpAndSettle();

    expect(api.tested, <String>['wh-1']);
    expect(find.text('Delivery sent'), findsOneWidget);
  });

  testWidgets('test ping failure reports the failed status', (tester) async {
    final api = _RecordingWebhooksApi()
      ..hooks = <OrgWebhook>[_webhook()]
      ..testResult = const WebhookTestResult(
        delivered: false,
        responseStatus: 500,
      );
    await _pump(tester, api: api);

    await tester.tap(find.byKey(const Key('webhook-test-wh-1')));
    await tester.pumpAndSettle();
    expect(find.text('Failed'), findsOneWidget);
  });

  testWidgets('delete confirms, calls the API and shows the inactive row', (
    tester,
  ) async {
    final api = _RecordingWebhooksApi()..hooks = <OrgWebhook>[_webhook()];
    await _pump(tester, api: api);

    await tester.tap(find.byKey(const Key('webhook-delete-wh-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('webhook-delete-confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('webhook-delete-confirm')));
    await tester.pumpAndSettle();

    expect(api.deleted, <String>['wh-1']);
    expect(find.text('Inactive'), findsOneWidget);
  });

  testWidgets('delivery history shows rows and the empty state', (
    tester,
  ) async {
    final api = _RecordingWebhooksApi()
      ..hooks = <OrgWebhook>[_webhook()]
      ..deliveryPage = WebhookDeliveryPage(
        items: <WebhookDelivery>[
          _delivery(),
          _delivery(
            id: 'd-2',
            status: 'PENDING',
            attempts: 2,
            responseStatus: 500,
          ),
        ],
        total: 2,
        page: 0,
        size: 20,
      );
    await _pump(tester, api: api);

    await tester.tap(find.byKey(const Key('webhook-history-wh-1')));
    await tester.pumpAndSettle();
    expect(api.deliveryReads, <String>['wh-1']);
    expect(find.byKey(const Key('webhook-deliveries-list')), findsOneWidget);
    expect(find.text('Sent'), findsOneWidget);
    expect(find.text('Queued'), findsOneWidget);
    expect(find.textContaining('HTTP 500'), findsOneWidget);
    await tester.tap(find.byKey(const Key('webhook-deliveries-close')));
    await tester.pumpAndSettle();

    // Empty log for the same subscription.
    api.deliveryPage = const WebhookDeliveryPage(
      items: <WebhookDelivery>[],
      total: 0,
      page: 0,
      size: 20,
    );
    await tester.tap(find.byKey(const Key('webhook-history-wh-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('webhook-deliveries-empty')), findsOneWidget);
  });
}
