"""Translation approve with correct action field + bulk-approve check."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"
REQ = "docs/evidence/qa-2026-11-30/phase-b/api/requests"


def call(m, p, token=None, body=None, query=""):
    url = BASE + p + query
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    r = urllib.request.Request(url, data=data, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, json.loads(b)
        except:
            return e.code, b[:400]


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return b.get("accessToken")


plat = login("platform@truereport.test", "Truereport#Local123")
s, b = call(
    "POST",
    "/api/v1/platform/i18n/content/DOCUMENT_TYPE/01a22b74-12e1-7958-98ad-1fa04f9fb034/name/review",
    token=plat,
    body={"action": "APPROVE"},
    query="?lang=es",
)
print("approve:", s, json.dumps(b, default=str)[:300])
open(f"{REQ}/i18n_approve_QA_unit3.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)
)
