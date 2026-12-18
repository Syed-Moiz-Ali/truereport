/// Opens [uri] with the platform handler when one is wired.
///
/// Native builds have no URL-launcher dependency (M7-07 is mailto and
/// diagnostics only), so this returns false and the caller falls back to
/// copying the value to the clipboard.
bool openSupportUri(Uri uri) => false;
