"""Batch 2 manual acceptance: QD-1, QD-2, QA-A2, QB-5, QC-2."""

import json, urllib.request, urllib.error, hashlib, base64

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/remediation/batch2"
import os

os.makedirs(EV, exist_ok=True)


def call(
    m,
    p,
    body=None,
    tok=None,
    hdrs=None,
    raw=None,
    ct="application/json",
    accept="application/json",
):
    url = BASE + p
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": accept}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    if hdrs:
        h.update(hdrs)
    r = urllib.request.Request(url, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            b = x.read()
            try:
                return x.status, json.loads(b.decode() or "null"), dict(x.headers)
            except Exception:
                return x.status, b, dict(x.headers)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b), dict(e.headers)
        except Exception:
            return e.code, b, dict(e.headers)


def login(e, pw):
    s, b, h = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")
out = {}
# QA-A2 pagination edges
for p in [
    "/api/v1/workshop/jobs?page=-1&size=20",
    "/api/v1/workshop/jobs?page=0&size=0",
    "/api/v1/workshop/jobs?page=0&size=99999",
    "/api/v1/workshop/jobs?page=0&size=100",
    "/api/v1/workshop/jobs?page=0&size=20",
]:
    s, b, h = call("GET", p, tok=admT)
    out.setdefault("QA-A2", {})[p.split("jobs")[1]] = s
    print("QA-A2", p.split("?")[1], "->", s, flush=True)
for p in [
    "/api/v1/technician/jobs?page=-1&size=20",
    "/api/v1/technician/jobs?page=0&size=99999",
]:
    s, b, h = call("GET", p, tok=techT)
    out.setdefault("QA-A2", {})["tech" + p.split("jobs")[1]] = s
    print("QA-A2 tech", p.split("?")[1], "->", s, flush=True)
s, b, h = (
    call("GET", "/api/v1/platform/audit-events?page=0&size=99999", tok=platT)
    if False
    else (None, None, None)
)
s, b, h = (
    call("GET", "/api/v1/platform/audit-events?page=0&size=101", tok=platT, qs="")
    if False
    else (None, None, None)
)
import urllib.parse

for qs in ["page=-1&size=20", "page=0&size=101"]:
    s, b, h = call("GET", "/api/v1/platform/audit-events?" + qs, tok=platT)
    out.setdefault("QA-A2", {})["audit?" + qs] = s
    print("QA-A2 audit", qs, "->", s, flush=True)
# QB-5 duplicates
s, b, h = call("GET", "/api/v1/platform/workshops", tok=platT)
s, b, h = call(
    "POST",
    "/api/v1/platform/workshops",
    tok=platT,
    body={"name": "B5 Dup A", "contactEmail": "qb5.live@truereport.test"},
)
print("QB-5 create:", s, flush=True)
jid = b.get("id") if isinstance(b, dict) else None
s2, b2, h2 = call(
    "POST",
    "/api/v1/platform/workshops",
    tok=platT,
    body={"name": "B5 Dup B", "contactEmail": "QB5.LIVE@truereport.test"},
)
out["QB-5"] = {
    "first": s,
    "dupe": s2,
    "code": b2.get("code") if isinstance(b2, dict) else None,
}
print(
    "QB-5 dupe:",
    s2,
    json.dumps(b2, default=str)[:150] if not isinstance(b2, str) else b2[:150],
    flush=True,
)
s3, b3, h3 = call(
    "POST",
    "/api/v1/platform/workshops",
    tok=platT,
    body={"name": "B5 Dup A", "contactEmail": "qb5.unique@truereport.test"},
)
print("QB-5 same-name-different-email:", s3, flush=True)


# QC-2 warnings: two jobs same VIN
def mkjob(vin, key):
    body = {
        "templateVersionId": fix["templateVersionId"],
        "customerName": "QA VIN",
        "customerPhone": "+971500000077",
        "vehicleVin": vin,
        "vehicleMake": "Toyota",
        "vehicleModel": "Yaris",
        "vehicleYear": 2022,
        "vehiclePlate": "QA-V" + key,
        "odometerValue": 1000,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "preferredLanguage": "en",
        "scheduledAt": None,
        "assignedTechnicianId": fix["techA1"]["id"],
        "consentGranted": True,
    }
    return call(
        "POST",
        "/api/v1/workshop/jobs",
        tok=admT,
        body=body,
        hdrs={"Idempotency-Key": "rem-b2-vin-" + key},
    )


s1, b1, h1 = mkjob("1HGBH41JXMN109199", "a")
s2, b2, h2 = mkjob("1HGBH41JXMN109199", "b")
w1 = b1.get("warnings") if isinstance(b1, dict) else None
w2 = b2.get("warnings") if isinstance(b2, dict) else None
out["QC-2"] = {"first": s1, "firstWarnings": w1, "second": s2, "secondWarnings": w2}
print("QC-2 first:", s1, w1, "second:", s2, w2, flush=True)
open(EV + "/acceptance.json", "w").write(json.dumps(out, indent=1, default=str))
print("saved", flush=True)
