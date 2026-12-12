"""Restore jobA link to REVOKED end-state after QA-E1 acceptance."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
t = json.loads(
    urllib.request.urlopen(
        urllib.request.Request(
            BASE + "/api/v1/auth/login",
            data=json.dumps(
                {"email": fix["adminA"]["email"], "password": "QaTest#2026!"}
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    )
    .read()
    .decode()
).get("accessToken")
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{fix['jobId']}/revoke",
    tok=t,
    body={"reason": "QA-E1 restore revoked end-state"},
)
print("revoke:", s, str(b)[:120], flush=True)
s, b = call("GET", f"/api/v1/workshop/jobs/{fix['jobId']}/public-link", tok=t)
print("link:", s, b.get("status") if isinstance(b, dict) else b, flush=True)
