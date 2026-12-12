"""Deactivate accidental duplicate workshop D (empty, disposable)."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"


def call(m, p, token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    r = urllib.request.Request(BASE + p, data=data, headers=h, method=m)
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
DUP = "01a22b79-dcd1-7e4f-bf24-36641a600a8c"
s, b = call("GET", "/api/v1/platform/workshops/" + DUP + "/hierarchy", token=plat)
print("dupe hierarchy:", s, json.dumps(b, default=str)[:300])
s, b = call(
    "POST", "/api/v1/platform/workshops/" + DUP + "/deactivate", token=plat, body={}
)
print("deactivate dupe:", s, json.dumps(b, default=str)[:200])
open(
    "docs/evidence/qa-2026-11-30/phase-b/api/requests/platform_deactivate_dupe_D.json",
    "w",
).write(json.dumps({"status": s, "response": b}, indent=2, default=str))
s, b = call("GET", "/api/v1/platform/workshops", token=plat)
print("now:", [(w.get("name"), w.get("status")) for w in b])
