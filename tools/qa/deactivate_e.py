"""Deactivate disposable workshop E (0 techs, harness-made)."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"


def call(m, p, token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json", "Content-Type": "application/json"}
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + p, data=data, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, json.loads(resp.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


plat = login("platform@truereport.test", "Truereport#Local123")
s, ws = call("GET", "/api/v1/platform/workshops", token=plat)
e = [w for w in ws if w.get("name") == "QA Workshop E"][0]
print("E:", e["id"], e["status"])
s, b = call(
    "POST", "/api/v1/platform/workshops/" + e["id"] + "/deactivate", token=plat, body={}
)
print("deactivate E:", s)
open(
    "docs/evidence/qa-2026-11-30/phase-b/api/requests/platform_deactivate_E.json", "w"
).write(json.dumps({"status": s, "response": b}, indent=2, default=str))
