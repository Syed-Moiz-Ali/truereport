"""QA-A6 triage: show actual secret/email matches in bundles."""

import json, urllib.request, re

BASE = "http://127.0.0.1:8090"
for client in ["workshop_admin", "technician", "platform_admin"]:
    r = urllib.request.Request(
        BASE + f"/api/v1/i18n/ui-messages/{client}/bundle",
        headers={"Accept": "application/json"},
    )
    body = urllib.request.urlopen(r, timeout=30).read().decode("utf-8", "replace")
    print("=== " + client + " ===", flush=True)
    for m in set(
        re.findall(
            r".{0,40}(secret|passwd|private[_-]?key|api[_-]?key|[^a-z]token[^a-z]).{0,60}",
            body.lower(),
        )
    ):
        print("  SECRET?:", m[:110], flush=True)
    for m in set(re.findall(r"[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}", body.lower())):
        print("  EMAIL:", m, flush=True)
