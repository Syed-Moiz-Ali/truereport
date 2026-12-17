import 'package:web/web.dart' as web;

/// Swaps the browser favicon to the organisation logo.
///
/// Reuses the existing `<link rel="icon">` from `web/index.html` (creating
/// one only when absent); null keeps the static favicon, so unbranded
/// organisations see zero change (§G.2).
void applyBrandFavicon(String? href) {
  final url = href?.trim();
  if (url == null || url.isEmpty) return;
  final head = web.document.head;
  if (head == null) return;
  var link = head.querySelector('link[rel="icon"]');
  if (link == null) {
    link = web.HTMLLinkElement()..rel = 'icon';
    head.append(link);
  }
  if (link.getAttribute('href') != url) link.setAttribute('href', url);
}
