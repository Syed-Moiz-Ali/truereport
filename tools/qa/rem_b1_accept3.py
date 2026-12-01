"""Batch 1 acceptance part 3: QC-1 lockout, QA-A1 round-trip, QB-7 strings."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/remediation/batch1"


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
        with urllib.request.urlopen(r, timeout=60) as x:
            return x.status, x.read(), dict(x.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)


def login(e, pw):
    s, b, h = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return json.loads(b.decode()).get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
out = {}
# QC-1 lockout on disposable
s, b, h = call(
    "POST",
    "/api/v1/workshop/technicians",
    tok=admT,
    body={
        "email": "qa.lockb1@truereport.test",
        "displayName": "Lock B1",
        "initialPassword": "QaTest#2026!",
    },
    hdrs={"Idempotency-Key": "rem-b1-lock3"},
)
print("create lock user:", s, flush=True)
for i in range(5):
    s, b, h = call(
        "POST",
        "/api/v1/auth/login",
        body={"email": "qa.lockb1@truereport.test", "password": "Wrong#0000!"},
    )
print("5 bad:", s, flush=True)
s, b, h = call(
    "POST",
    "/api/v1/auth/login",
    body={"email": "qa.lockb1@truereport.test", "password": "QaTest#2026!"},
)
out["QC-1"] = {"validDuringLock": s}
print("QC-1 valid during lock (expect 401):", s, flush=True)
# QA-A1 round-trip
for tag, sched in [("Z", "2026-12-20T10:00:00Z"), ("naive", "2026-12-20T14:00:00")]:
    body = {
        "templateVersionId": fix["templateVersionId"],
        "customerName": "QA TZ",
        "customerPhone": "+971500000099",
        "vehicleVin": "1HGBH41JXMN109190",
        "vehicleMake": "Toyota",
        "vehicleModel": "Yaris",
        "vehicleYear": 2022,
        "vehiclePlate": "QA-TZ1",
        "odometerValue": 5000,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "preferredLanguage": "en",
        "scheduledAt": sched,
        "assignedTechnicianId": fix["techA1"]["id"],
        "consentGranted": True,
    }
    s, b, h = call(
        "POST",
        "/api/v1/workshop/jobs",
        tok=admT,
        body=body,
        hdrs={"Idempotency-Key": "rem-b1-tz3-" + tag},
    )
    jb = json.loads(b.decode())
    jid = jb.get("id")
    s2, b2, h2 = call("GET", f"/api/v1/workshop/jobs/{jid}", tok=admT)
    got = json.loads(b2.decode()).get("scheduledAt")
    out["QA-A1-" + tag] = {"sent": sched, "readback": got}
    print("QA-A1", tag, "sent", sched, "->", got, flush=True)
# QB-7 strings
s, b, h = call("GET", "/api/v1/i18n/ui-messages/platform_admin/bundle?language=en")
bun = json.loads(b.decode())
msgs = bun.get("messages", bun)
out["QB-7"] = {
    "title": msgs.get("dashboard.alert.checklist.title"),
    "card": msgs.get("dashChecklistHealth"),
}
print("QB-7:", out["QB-7"], flush=True)
open(EV + "/acceptance3.json", "w").write(json.dumps(out, indent=1))
print("saved", flush=True)
