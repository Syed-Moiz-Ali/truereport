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
