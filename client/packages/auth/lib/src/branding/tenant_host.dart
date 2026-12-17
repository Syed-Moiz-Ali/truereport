/// Host-based tenant resolution for the web apps (M4-04).
///
/// ADR-4: v1 serves organisations on `{org-slug}.{apex}` only. The host is
/// presentation, never an auth signal (M4-white-label §J): a resolved slug
/// selects the pre-login branding; after sign-in the token's organisation
/// still governs every request.
library;

/// First labels that are infrastructure, never an organisation slug.
const Set<String> reservedTenantHosts = <String>{'www', 'api'};

final RegExp _ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');
final RegExp _numeric = RegExp(r'^\d+$');

/// The organisation slug encoded in [host], or null for a platform host.
///
/// The input is normalised first: trimmed, lower-cased, port removed,
/// trailing FQDN dot removed. Then:
/// - `localhost`, IPv4 and IPv6 literals are never tenants;
/// - with [apexDomain] configured (the deployed case) the host must end in
///   `.{apexDomain}` with exactly ONE label before it - the wildcard TLS
///   certificate covers one label only (deploy/REVERSE-PROXY.md) - and that
///   label must not be reserved;
/// - without [apexDomain] (local/dev heuristic) the host needs at least
///   three labels and the first label - not reserved, not numeric - is the
///   slug.
///
/// A foreign host (`evil.com` while the apex is `example.com`) never yields a
/// slug, so a subdomain can only brand the deployment that owns it.
String? parseTenantSlug(String host, {String? apexDomain}) {
  var value = host.trim().toLowerCase();
  if (value.isEmpty) return null;
  if (value.startsWith('[')) return null; // IPv6 literal, e.g. [::1]:8145
  final colon = value.indexOf(':');
  if (colon >= 0) value = value.substring(0, colon);
  while (value.endsWith('.')) {
    value = value.substring(0, value.length - 1);
  }
  if (value.isEmpty || value == 'localhost' || _ipv4.hasMatch(value)) {
    return null;
  }
  final apex = _normaliseApex(apexDomain);
  if (apex != null) {
    if (value == apex) return null;
    final suffix = '.$apex';
    if (!value.endsWith(suffix)) return null;
    final slug = value.substring(0, value.length - suffix.length);
    if (slug.isEmpty || slug.contains('.')) return null;
    return reservedTenantHosts.contains(slug) ? null : slug;
  }
  final labels = value.split('.');
  if (labels.length < 3) return null;
  final slug = labels.first;
  if (slug.isEmpty || _numeric.hasMatch(slug)) return null;
  return reservedTenantHosts.contains(slug) ? null : slug;
}

String? _normaliseApex(String? apex) {
  var value = apex?.trim().toLowerCase() ?? '';
  if (value.isEmpty) return null;
  final colon = value.indexOf(':');
  if (colon >= 0) value = value.substring(0, colon);
  while (value.startsWith('.')) {
    value = value.substring(1);
  }
  while (value.endsWith('.')) {
    value = value.substring(0, value.length - 1);
  }
  return value.isEmpty ? null : value;
}
