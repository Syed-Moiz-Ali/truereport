import 'package:design_system/design_system.dart';

/// The browser tab title for a branded organisation.
///
/// Null when there is nothing to apply: empty, or the platform default, in
/// which case `web/index.html` already names the product and the title must
/// not change (unbranded = today's behaviour, §G.2). [productLabel] is the
/// existing l10n product descriptor (no new key); omitted, the brand stands
/// alone.
String? brandDocumentTitle(String? brandName, {String? productLabel}) {
  final name = brandName?.trim();
  if (name == null || name.isEmpty || name == platformBrandName) return null;
  final label = productLabel?.trim();
  if (label == null || label.isEmpty) return name;
  return '$name · $label';
}

/// Absolute favicon URL for the public logo path, or null when there is no
/// logo (the static favicon stays).
///
/// [logoUrl] is the public branding `logoUrl` - a server path such as
/// `/api/v1/public/branding/logo?slug=...` - resolved against the API origin
/// [apiBaseUrl] so the icon is fetched from the API host, not the app host.
String? brandFaviconHref(String? logoUrl, {String? apiBaseUrl}) {
  final path = logoUrl?.trim();
  if (path == null || path.isEmpty) return null;
  final uri = Uri.tryParse(path);
  if (uri != null && uri.hasScheme) return path;
  final base = apiBaseUrl?.trim();
  if (base == null || base.isEmpty) return path;
  return Uri.parse(base).resolve(path).toString();
}
