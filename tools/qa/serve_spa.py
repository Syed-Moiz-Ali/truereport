"""Static SPA server for release-built Flutter web apps.

Serves <app>/build/web on the given port with index.html fallback so
GoRouter deep links (/signin, /dashboard, ...) resolve on refresh.
Usage: python tools/qa/serve_spa.py <build_web_dir> <port>
"""

import functools
import http.server
import os
import sys

root = sys.argv[1]
port = int(sys.argv[2])


class SpaHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        # Flutter release SW must be revalidated, never cached stale.
        if self.path.endswith("flutter_service_worker.js"):
            self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_GET(self):
        path = self.path.split("?", 1)[0].split("#", 1)[0]
        if path != "/" and not os.path.splitext(path)[1]:
            self.path = "/index.html"
        return super().do_GET()


http.server.ThreadingHTTPServer(
    ("127.0.0.1", port),
    functools.partial(SpaHandler, directory=root),
).serve_forever()
