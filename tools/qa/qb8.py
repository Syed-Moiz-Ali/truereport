"""QB-8: review/summary counts for es."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"


def call(m, p, token=None, query=""):
    url = BASE + p + query
    r = urllib.request.Request(
        url,
        headers={"Accept": "application/json", "Authorization": f"Bearer {token}"},
        method=m,
    )
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, json.loads(b)
        except:
            return e.code, b[:300]


def login(e, p):
    import json as j

    d = j.dumps({"email": e, "password": p}).encode()
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=d,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(r, timeout=20) as resp:
        return j.loads(resp.read().decode()).get("accessToken")


plat = login("platform@truereport.test", "Truereport#Local123")
for q in ("?lang=es", "?lang=es&state=PENDING_REVIEW"):
    s, b = call(
        "GET", "/api/v1/platform/i18n/content/review/summary", token=plat, query=q
    )
    print(q, s, json.dumps(b, default=str)[:400])
s, b = call(
    "GET",
    "/api/v1/platform/i18n/content/review",
    token=plat,
    query="?lang=es&page=0&size=50",
)
items = b if isinstance(b, list) else b.get("items", b)
print("review items:", len(items) if isinstance(items, list) else type(items))
open(
    "docs/evidence/qa-2026-11-30/phase-b/api/requests/i18n_review_summary_es.json", "w"
).write(json.dumps({"response": b}, indent=2, default=str)[:2000])
