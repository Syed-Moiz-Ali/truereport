import 'package:web/web.dart' as web;

import 'brand_document_title.dart';

/// Swaps the browser tab title to the organisation brand once it is known.
///
/// Idempotent and null-safe: an unbranded organisation keeps the static
/// `web/index.html` title, so nothing changes for it (§G.2). The favicon and
/// the PWA manifest stay platform-owned in v1 (§I: manifest name is a
/// recorded limitation; the full web title/favicon work is M4-04).
void applyBrandDocumentTitle(String? brandName, {String? productLabel}) {
  final title = brandDocumentTitle(brandName, productLabel: productLabel);
  if (title != null && web.document.title != title) {
    web.document.title = title;
  }
}
