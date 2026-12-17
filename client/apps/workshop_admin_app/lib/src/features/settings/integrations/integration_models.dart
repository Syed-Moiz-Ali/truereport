/// M5-03 organisation integration models: the workshop app's view of the
/// M5-02 API key DTOs (`ApiKeyDtos`). Parsing is defensive - the server omits
/// nulls (`default-property-inclusion: non_null`), so absent means null.
library;

/// One row from `GET /org/api-keys` - metadata only, never the secret.
class OrgApiKey {
  const OrgApiKey({
    required this.id,
    required this.name,
    required this.prefix,
    required this.scopes,
    this.workshopId,
    this.expiresAt,
    this.revokedAt,
    this.lastUsedAt,
    this.createdAt,
  });

  final String id;
  final String name;

  /// First 12 chars of the raw key (`tr_xxxxxxxxx`) - the only displayable
  /// part; the secret itself is never returned by a read endpoint.
  final String prefix;
  final List<String> scopes;

  /// Bound branch; null = org-wide key (read-only per Q89).
  final String? workshopId;
  final DateTime? expiresAt;
  final DateTime? revokedAt;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;

  bool get isRevoked => revokedAt != null;

  /// Expiry is a server-enforced fact (authentication re-checks it); the row
  /// only mirrors it for the pill, never as a substitute for the server.
  bool get isExpired {
    final expiry = expiresAt;
    return !isRevoked && expiry != null && expiry.isBefore(DateTime.now());
  }

  bool get isActive => !isRevoked && !isExpired;

  factory OrgApiKey.fromJson(Map<String, dynamic> json) => OrgApiKey(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    prefix: json['prefix'] as String? ?? '',
    scopes: (json['scopes'] as List<dynamic>? ?? const <dynamic>[])
        .map((scope) => scope.toString())
        .toList(growable: false),
    workshopId: json['workshopId'] as String?,
    expiresAt: _date(json['expiresAt']),
    revokedAt: _date(json['revokedAt']),
    lastUsedAt: _date(json['lastUsedAt']),
    createdAt: _date(json['createdAt']),
  );
}

/// `POST /org/api-keys` response: metadata plus the raw secret, returned by
/// the server exactly once. The secret is never persisted client-side.
class CreatedOrgApiKey {
  const CreatedOrgApiKey({required this.apiKey, required this.secret});

  final OrgApiKey apiKey;
  final String secret;

  factory CreatedOrgApiKey.fromJson(Map<String, dynamic> json) {
    final key = json['apiKey'];
    return CreatedOrgApiKey(
      apiKey: OrgApiKey.fromJson(
        key is Map<String, dynamic> ? key : const <String, dynamic>{},
      ),
      secret: json['secret'] as String? ?? '',
    );
  }
}

/// The v1 scope catalogue of M5-02 (`ApiKeyService.SCOPES`), in server order.
/// Scope codes are data: they are shown verbatim, never re-labelled locally.
const List<String> apiKeyScopeCatalogue = <String>[
  'jobs:read',
  'jobs:create',
  'reports:read',
];

/// Write scopes require a branch-bound key (server Q89): org-wide keys are
/// read-only. Mirrors `ApiKeyService.WRITE_SCOPES` for the create form.
const Set<String> apiKeyWriteScopes = <String>{'jobs:create'};

DateTime? _date(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

/// M5-04 outbound webhook subscription (`GET /org/webhooks`): metadata only,
/// the signing secret is returned once at creation and never again.
class OrgWebhook {
  const OrgWebhook({
    required this.id,
    required this.url,
    required this.events,
    required this.active,
    this.description,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String url;
  final List<String> events;
  final bool active;
  final String? description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory OrgWebhook.fromJson(Map<String, dynamic> json) => OrgWebhook(
    id: json['id'] as String? ?? '',
    url: json['url'] as String? ?? '',
    events: (json['events'] as List<dynamic>? ?? const <dynamic>[])
        .map((event) => event.toString())
        .toList(growable: false),
    active: json['active'] as bool? ?? false,
    description: json['description'] as String?,
    createdAt: _date(json['createdAt']),
    updatedAt: _date(json['updatedAt']),
  );
}

/// `POST /org/webhooks` response: the subscription plus its signing secret,
/// returned by the server exactly once (the receiver verifies with it).
class CreatedOrgWebhook {
  const CreatedOrgWebhook({required this.webhook, required this.secret});

  final OrgWebhook webhook;
  final String secret;

  factory CreatedOrgWebhook.fromJson(Map<String, dynamic> json) {
    final webhook = json['webhook'];
    return CreatedOrgWebhook(
      webhook: OrgWebhook.fromJson(
        webhook is Map<String, dynamic> ? webhook : const <String, dynamic>{},
      ),
      secret: json['secret'] as String? ?? '',
    );
  }
}

/// One row of the delivery log (`GET /org/webhooks/{id}/deliveries`).
class WebhookDelivery {
  const WebhookDelivery({
    required this.id,
    required this.eventId,
    required this.eventType,
    required this.status,
    required this.attempts,
    this.lastAttemptAt,
    this.responseStatus,
    this.nextRetryAt,
    this.lastError,
    this.createdAt,
  });

  final String id;
  final String eventId;
  final String eventType;
  final String status;
  final int attempts;
  final DateTime? lastAttemptAt;
  final int? responseStatus;
  final DateTime? nextRetryAt;
  final String? lastError;
  final DateTime? createdAt;

  /// PENDING retries, SENT delivered, FAILED terminal, DEAD exhausted.
  bool get isPending => status == 'PENDING';
  bool get isSent => status == 'SENT';

  factory WebhookDelivery.fromJson(Map<String, dynamic> json) =>
      WebhookDelivery(
        id: json['id'] as String? ?? '',
        eventId: json['eventId'] as String? ?? '',
        eventType: json['eventType'] as String? ?? '',
        status: json['status'] as String? ?? '',
        attempts: json['attempts'] as int? ?? 0,
        lastAttemptAt: _date(json['lastAttemptAt']),
        responseStatus: json['responseStatus'] as int?,
        nextRetryAt: _date(json['nextRetryAt']),
        lastError: json['lastError'] as String?,
        createdAt: _date(json['createdAt']),
      );
}

/// Paginated delivery log; page is 0-based like the server.
class WebhookDeliveryPage {
  const WebhookDeliveryPage({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
  });

  final List<WebhookDelivery> items;
  final int total;
  final int page;
  final int size;

  factory WebhookDeliveryPage.fromJson(Map<String, dynamic> json) =>
      WebhookDeliveryPage(
        items: (json['items'] as List<dynamic>? ?? const <dynamic>[])
            .map(
              (item) => WebhookDelivery.fromJson(item as Map<String, dynamic>),
            )
            .toList(growable: false),
        total: json['total'] as int? ?? 0,
        page: json['page'] as int? ?? 0,
        size: json['size'] as int? ?? 0,
      );
}

/// `POST /org/webhooks/{id}/test` outcome: one synchronous signed ping.
class WebhookTestResult {
  const WebhookTestResult({
    required this.delivered,
    this.responseStatus,
    this.error,
  });

  final bool delivered;
  final int? responseStatus;
  final String? error;

  factory WebhookTestResult.fromJson(Map<String, dynamic> json) =>
      WebhookTestResult(
        delivered: json['delivered'] as bool? ?? false,
        responseStatus: json['responseStatus'] as int?,
        error: json['error'] as String?,
      );
}

/// The subscribable event catalogue (`WebhookEventType.SUBSCRIBABLE`), in
/// server order. Event names are wire data: shown verbatim, never relabelled
/// locally, and the server rejects anything outside its catalogue.
// gate-allow: codes - webhook event wire names (uppercase by protocol), not a local status taxonomy: no label or tone is derived from them.
const List<String> webhookEventCatalogue = <String>[
  'JOB_CREATED',
  'JOB_COMPLETED',
  'JOB_APPROVED',
  'JOB_REJECTED',
  'REPORT_READY',
  'DELIVERY_SENT',
  'INVOICE_ISSUED',
  'INVOICE_PAID',
  'SUBSCRIPTION_CHANGED',
];
