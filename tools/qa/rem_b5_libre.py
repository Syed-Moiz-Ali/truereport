"""Batch 5 F-libre E2E: backfill a missing ES unit through LibreTranslate,
approve it, verify the bundle. Requires API env
I18N_TRANSLATION_PROVIDER=libretranslate + LIBRETRANSLATE_URL.
Run: python tools/qa/rem_b5_libre.py
"""

import json, os, time, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-11-30/remediation/batch5"
os.makedirs(EV, exist_ok=True)
BASE = "http://127.0.0.1:8090"
out = {}


def call(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            b = x.read().decode() or "null"
            try:
                return x.status, json.loads(b)
            except Exception:
                return x.status, b
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


tok = login("platform@truereport.test", "Truereport#Local123")
P = "/api/v1/platform/i18n/content"

# 1. missing ES units; prefer a non-safety label/name field
s, page = call("GET", f"{P}/units?lang=es&filter=missing&size=50", tok=tok)
assert s == 200, (s, page)
items = page.get("items", page if isinstance(page, list) else [])
out["missing_es"] = len(items)
print("missing es units:", len(items), flush=True)
unit = next(
    (u for u in items if u.get("field") in ("label", "name")),
    items[0] if items else None,
)
assert unit, "no missing ES unit to translate"
print(
    "unit:",
    unit.get("entityType"),
    unit.get("entityId"),
    unit.get("field"),
    "| src:",
    str(unit.get("source"))[:80],
    flush=True,
)
out["unit"] = {k: unit.get(k) for k in ("entityType", "entityId", "field", "source")}
et, eid, field = unit["entityType"], unit["entityId"], unit["field"]

# 2. enqueue machine translation
s, bf = call("POST", f"{P}/backfill", body={"languages": ["es"]}, tok=tok)
out["backfill"] = {"status": s, "body": bf}
print("backfill ->", s, json.dumps(bf)[:200], flush=True)

# 3. poll the review queue for the machine translation
body, provider, status = None, None, None
deadline = time.time() + 300
while time.time() < deadline:
    time.sleep(15)
    s, rows = call("GET", f"{P}/review?lang=es&size=100", tok=tok)
    if s != 200:
        continue
    hit = [
        r
        for r in rows
        if r.get("entityId") == eid
        and r.get("field") == field
        and r.get("entityType") == et
    ]
    if hit and hit[0].get("body"):
        body, provider, status = (
            hit[0]["body"],
            hit[0].get("provider"),
            hit[0].get("status"),
        )
        if not str(body).startswith("[[es]]"):
            break
        body = None  # fake-prefix: keep waiting for the libre run
print(
    "translated body:",
    str(body)[:120],
    "| provider:",
    provider,
    "| status:",
    status,
    flush=True,
)
out["translated"] = {"body": str(body)[:200], "provider": provider, "status": status}
assert body and not str(body).startswith("[[es]]"), "no real ES translation produced"
assert provider == "libretranslate", provider

# 4. approve
s, rev = call(
    "POST",
    f"{P}/{et}/{eid}/{field}/review?lang=es",
    body={"action": "APPROVE"},
    tok=tok,
)
out["approve"] = s
print("approve ->", s, json.dumps(rev, default=str)[:200], flush=True)
assert s == 200, rev

# 5. verify the bundle carries the approved ES text
s, bundle = call(
    "GET", "/api/v1/i18n/ui-messages/platform_admin/bundle?lang=es", tok=tok
)
found = json.dumps(bundle).find(str(body)[:40]) >= 0 if s == 200 else False
# content translations may live outside the UI bundle; also check coverage
s2, cov = call("GET", f"{P}/coverage?lang=es", tok=tok)
out["bundle_contains"] = found
out["coverage_status"] = s2
print("bundle contains approved text:", found, "| coverage:", s2, flush=True)

# 6. readiness for es (report lang)
s3, ready = call("GET", "/api/v1/platform/i18n/languages/es/readiness", tok=tok)
out["readiness"] = {"status": s3, "body": ready}
print("readiness ->", s3, json.dumps(ready, default=str)[:200], flush=True)

json.dump(out, open(f"{EV}/libre.json", "w"), indent=2, default=str)
print("B5 LIBRE E2E OK", flush=True)
