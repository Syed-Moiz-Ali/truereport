"""QA-A6: public i18n endpoints unauthenticated - confirm no PII/secrets."""

import json, urllib.request, urllib.error, re

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/remediation/batch2"
import os

os.makedirs(EV, exist_ok=True)
paths = [
    "/api/v1/i18n/ui-messages/workshop_admin/bundle",
    "/api/v1/i18n/ui-messages/technician/bundle",
    "/api/v1/i18n/ui-messages/platform_admin/bundle",
    "/api/v1/i18n/ui-messages/workshop_admin/manifest",
    "/api/v1/i18n/ui-messages/common/bundle",
]
out = {}
for p in paths:
    try:
        r = urllib.request.Request(
            BASE + p, headers={"Accept": "application/json"}, method="GET"
        )
        with urllib.request.urlopen(r, timeout=30) as x:
            body = x.read().decode("utf-8", "replace")
            out[p] = {"status": x.status, "bytes": len(body)}
            blob = body.lower()
            flags = {}
            flags["has_secret_word"] = bool(
                re.search(r"secret|passwd|private[_-]?key|api[_-]?key|token", blob)
            )
            flags["has_email"] = bool(
                re.search(r"[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}", blob)
            )
            flags["has_jwt_like"] = bool(re.search(r"eyj[a-z0-9_-]{10,}\.", blob))
            flags["has_mysql"] = ("jdbc:" in blob) or ("truereport123" in blob)
            out[p]["flags"] = flags
            print(p, x.status, len(body), flags, flush=True)
    except urllib.error.HTTPError as e:
        out[p] = {"status": e.code}
        print(p, "ERR", e.code, flush=True)
open(EV + "/qa_a6_bundles.json", "w").write(json.dumps(out, indent=1))
print("saved", flush=True)
