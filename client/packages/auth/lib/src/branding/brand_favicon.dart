// Web-only favicon swap; a no-op everywhere else.
export 'brand_favicon_stub.dart'
    if (dart.library.js_interop) 'brand_favicon_web.dart';
