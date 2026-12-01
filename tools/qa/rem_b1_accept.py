"""Batch 1 manual acceptance: QA-E1 host, QA-E2 PDF photos, QC-1 lockout, QA-A1 round-trip, QB-7 strings."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/remediation"
import os

os.makedirs(EV + "/batch1", exist_ok=True)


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
    import json as j

    url = BASE + p
    d = (
        raw
        if raw is not None
        else (j.dumps(body).encode() if body is not None else None)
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
    return j.loads(b.decode()).get("accessToken")


import json as j

fix = j.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
jobA = fix["jobId"]
out = {}
# QA-E1: publish again (idempotent) -> host check
s, b, h = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/publish",
    tok=admT,
    body={"pdfDownloadEnabled": True},
    hdrs={"Idempotency-Key": "rem-b1-pub"},
)
pub = j.loads(b.decode())
out["QA-E1"] = {"status": s, "publicUrl": pub.get("publicUrl")}
print("QA-E1 publish:", s, pub.get("publicUrl"), flush=True)
open(EV + "/batch1/qa_e1_publish.json", "w").write(j.dumps(out["QA-E1"], indent=1))
# QA-E2: regenerate + download pdf, count images
s, b, h = call("POST", f"/api/v1/workshop/jobs/{jobA}/report/retry", tok=admT, body={})
print("report retry:", s, flush=True)
import time

time.sleep(45)
s, b, h = call(
    "GET",
    f"/api/v1/workshop/jobs/{jobA}/report/pdf",
    tok=admT,
    accept="application/pdf",
)
open(EV + "/batch1/jobA_batch1.pdf", "wb").write(b)
print("pdf bytes:", len(b), flush=True)
from pypdf import PdfReader
import io

r = PdfReader(io.BytesIO(b))
imgs = sum(len(p.images) for p in r.pages)
out["QA-E2"] = {"status": s, "pages": len(r.pages), "images": imgs}
print("QA-E2 pages/images:", len(r.pages), imgs, flush=True)
# QC-1: disposable tech lockout
s, b, h = call(
    "POST",
    "/api/v1/workshop/technicians",
    tok=admT,
    body={
        "email": "qa.lockb1@truereport.test",
        "displayName": "Lock B1",
        "initialPassword": "QaTest#2026!",
    },
    hdrs={"Idempotency-Key": "rem-b1-lock"},
)
print("create lock user:", s, flush=True)
for i in range(5):
    s, b, h = call(
        "POST",
        "/api/v1/auth/login",
        body={"email": "qa.lockb1@truereport.test", "password": "Wrong#0000!"},
    )
s, b, h = call(
    "POST",
    "/api/v1/auth/login",
    body={"email": "qa.lockb1@truereport.test", "password": "QaTest#2026!"},
)
out["QC-1"] = {"validDuringLock": s}
print("QC-1 valid during lock (expect 401):", s, flush=True)
# QA-A1: create job with Z + naive scheduledAt, compare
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
        hdrs={"Idempotency-Key": "rem-b1-tz-" + tag},
    )
    jb = j.loads(b.decode())
    jid = jb.get("id")
    s2, b2, h2 = call("GET", f"/api/v1/workshop/jobs/{jid}", tok=admT)
    got = j.loads(b2.decode()).get("scheduledAt")
    out["QA-A1-" + tag] = {"sent": sched, "stored_readback": got}
    print("QA-A1", tag, "sent", sched, "->", got, flush=True)
# QB-7: bundle strings
s, b, h = call("GET", "/api/v1/i18n/ui-messages/platform_admin/bundle?language=en")
bun = j.loads(b.decode())
msgs = bun.get("messages", bun)
out["QB-7"] = {
    "title": msgs.get("dashboard.alert.checklist.title"),
    "card": msgs.get("dashChecklistHealth"),
    "caption": msgs.get("dashChecklistHealthCaption"),
}
print("QB-7:", out["QB-7"], flush=True)
open(EV + "/batch1/acceptance.json", "w").write(j.dumps(out, indent=1))
print("saved", flush=True)
