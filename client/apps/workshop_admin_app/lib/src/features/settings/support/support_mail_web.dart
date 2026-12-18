import 'package:web/web.dart' as web;

/// Hands [uri] to the browser: `mailto:` opens the mail client, an `https:`
/// help-centre link opens a new tab. Always succeeds on web.
bool openSupportUri(Uri uri) {
  web.window.location.assign(uri.toString());
  return true;
}
