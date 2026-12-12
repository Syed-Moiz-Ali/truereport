"""Retire QA-V-001 value (cleanup) + verify."""

import json, os, urllib.request, urllib.error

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
s, b = call("GET", "/api/v1/platform/master/option-sets", token=plat)
iss = [x for x in b if x.get("code") == "ISSUE_TYPE"][0]
print("valuesCount:", iss.get("valuesCount"))
s, v = call(
    "GET", "/api/v1/platform/master/option-sets/" + iss["id"] + "/values", token=plat
)
print("n values:", len(v) if isinstance(v, list) else v)
qa = (
    [x for x in v if x.get("code", "").startswith("QA-")] if isinstance(v, list) else []
)
print("QA values:", [(x.get("code"), x.get("status")) for x in qa])
if qa:
    s, r = call(
        "POST",
        "/api/v1/platform/master/option-sets/" + iss["id"] + "/values/QA-V-001/retire",
        token=plat,
        body={"reason": "QA cleanup"},
    )
    print("retire QA-V-001:", s, json.dumps(r, default=str)[:200])
    open(
        "docs/evidence/qa-2026-11-30/phase-b/api/requests/master_retire_value_QA.json",
        "w",
    ).write(json.dumps({"status": s, "response": r}, indent=2, default=str))
