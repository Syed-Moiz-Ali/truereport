import 'dart:convert';

/// Platform console sub-roles (M2-04), mirroring the server
/// `PlatformPermission` matrix (M2 spec §J).
///
/// The client only uses this to label the signed-in operator and to hide
/// actions that the server would reject; the server matchers are the real
/// gate. Unknown/missing claims grant nothing (least privilege).
enum PlatformSubRole {
  owner('OWNER', 'Owner'),
  billing('BILLING', 'Billing'),
  supportRo('SUPPORT_RO', 'Support');

  const PlatformSubRole(this.apiValue, this.label);

  /// Role-claim suffix, e.g. `PLATFORM_OWNER` -> `OWNER`.
  final String apiValue;

  /// Short human label shown next to the app role.
  final String label;

  /// Maps a JWT role claim to a sub-role. Legacy `PLATFORM_ADMIN` tokens
  /// (pre-M2-01) are OWNER, exactly like the server's grace path.
  static PlatformSubRole? fromRoleClaim(String? claim) {
    return switch (claim?.trim().toUpperCase()) {
      'PLATFORM_OWNER' || 'PLATFORM_ADMIN' => PlatformSubRole.owner,
      'PLATFORM_BILLING' => PlatformSubRole.billing,
      'PLATFORM_SUPPORT_RO' => PlatformSubRole.supportRo,
      _ => null,
    };
  }

  /// Reads the `role` claim from an access token payload.
  ///
  /// The token is only decoded, never verified: this drives labels and
  /// button visibility, while the server validates the signature.
  static PlatformSubRole? fromAccessToken(String? accessToken) {
    return fromRoleClaim(readJwtClaim(accessToken, 'role'));
  }

  /// MASTER_WRITE / GOVERNANCE_WRITE / TRANSLATION_WRITE (OWNER only).
  bool get canWritePlatform => this == PlatformSubRole.owner;

  /// ORG_MANAGE: create/transfer/disable platform-managed accounts.
  bool get canManageOrganisations => canWritePlatform;

  /// Suspend/reactivate an organisation or branch: OWNER and BILLING.
  bool get canSuspendOrganisation =>
      this == PlatformSubRole.owner || this == PlatformSubRole.billing;

  /// SUPPORT_RO is read-only across the console (§J).
  bool get isReadOnly => this == PlatformSubRole.supportRo;
}

/// Decodes one string claim from a JWT payload without verifying it.
///
/// Returns null for anything that is not a well-formed `header.payload.sig`
/// token with a JSON object payload carrying a string [claim].
String? readJwtClaim(String? token, String claim) {
  final parts = token?.trim().split('.') ?? const <String>[];
  if (parts.length != 3 || parts[1].isEmpty) return null;
  try {
    final payload = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) return null;
    final value = decoded[claim];
    return value is String && value.trim().isNotEmpty ? value : null;
  } on Object {
    return null;
  }
}
