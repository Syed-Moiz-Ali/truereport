"""Phase C fix: correct shapes for pw-reset, template create, consent; QR accept; B-job tenancy."""

import json, os, urllib.request, urllib.error, csv

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/phase-c"
REQ = EV + "/api/requests"


def call(method, path, token=None, body=None, headers=None, query="", accept=None):
    url = BASE + path + query
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": accept or "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=25) as resp:
            raw = resp.read()
            ct = resp.headers.get("Content-Type", "")
            if "json" in ct:
                return resp.status, json.loads(raw.decode() or "null")
            return resp.status, f"<{ct} {len(raw)} bytes>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b)
        except:
            jb = b[:600]
        return e.code, jb


def save(name, method, path, status, reqb, resb):
    open(f"{REQ}/{name}.json", "w", encoding="utf-8").write(
        json.dumps(
            {
                "method": method,
                "path": path,
                "status": status,
                "request": reqb,
                "response": resb,
            },
            indent=2,
            default=str,
        )
    )


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken") if isinstance(b, dict) else None


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admA = login(fix["adminA"]["email"], "QaTest#2026!")
admB = login(fix["adminB"]["email"], "QaTest#2026!")
rows = list(csv.DictReader(open(EV + "/api_workshop_checks.csv", encoding="utf-8")))


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    save(
        f"{group}_{scenario}",
        method,
        path,
        s,
        kw.get("body"),
        b if not isinstance(b, str) else b,
    )
    rows.append(
        {
            "group": group,
            "method": method,
            "path": path,
            "scenario": scenario,
            "status": str(s),
            "result": "",
            "notes": json.dumps(b, default=str)[:180],
        }
    )
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:180]}")
    return s, b


# update error inspection
d = json.load(open(f"{REQ}/jobs_update_C.json"))
print("update_C error:", json.dumps(d["response"], indent=1)[:700])
# pw reset with body
techC = json.load(open(f"{REQ}/staff_create_tech_C.json"))["response"].get("userId")
s, b = t(
    "staff",
    "pw_reset_ok",
    "POST",
    f"/api/v1/workshop/technicians/{techC}/password-reset",
    token=admA,
    body={"newPassword": "QaTest#2026!Z"},
    headers={"Idempotency-Key": "qa-c-pwr-2"},
)
s, b = t(
    "staff",
    "pw_reset_replay",
    "POST",
    f"/api/v1/workshop/technicians/{techC}/password-reset",
    token=admA,
    body={"newPassword": "QaTest#2026!Z"},
    headers={"Idempotency-Key": "qa-c-pwr-2"},
)
# template create + lifecycle
s, b = t(
    "tpl",
    "create_QA2",
    "POST",
    "/api/v1/workshop/templates",
    token=admA,
    body={
        "name": "QA Disposable Template",
        "description": "QA",
        "serviceType": "INSPECTION",
        "vehicleType": "SUV",
    },
)
qTid = b.get("id") if isinstance(b, dict) else None
if qTid and s in (200, 201):
    s, b = t(
        "tpl", "detail_QA", "GET", f"/api/v1/workshop/templates/{qTid}", token=admA
    )
    s, b = t(
        "tpl",
        "draft_QA",
        "POST",
        f"/api/v1/workshop/templates/{qTid}/draft",
        token=admA,
        body={},
    )
    s, b = t(
        "tpl",
        "update_draft_QA",
        "PUT",
        f"/api/v1/workshop/templates/{qTid}/draft",
        token=admA,
        body={"name": "QA Disposable Template v2"},
    )
    s, b = t(
        "tpl",
        "preview_QA",
        "GET",
        f"/api/v1/workshop/templates/{qTid}/preview",
        token=admA,
    )
    s, b = t(
        "tpl",
        "publish_QA",
        "POST",
        f"/api/v1/workshop/templates/{qTid}/publish",
        token=admA,
        body={},
    )
    s, b = t(
        "tpl",
        "retire_QA",
        "POST",
        f"/api/v1/workshop/templates/{qTid}/retire",
        token=admA,
        body={"reason": "QA done"},
    )
# consent correct shape on a fresh job (jobC cancelled; create job D)
jobD = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "QA Consent",
    "customerPhone": "+971500000011",
    "vehicleVin": "1HGBH41JXMN109186",
    "vehicleMake": "Toyota",
    "vehicleModel": "LC",
    "vehicleYear": 2024,
    "vehiclePlate": "QA-CONS",
    "odometerValue": 10000,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "consentGranted": True,
}
s, b = t(
    "jobs",
    "create_D",
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body=jobD,
    headers={"Idempotency-Key": f"qa-c-jobD-{fix['timestamp']}"},
)
jobD = b.get("id") if isinstance(b, dict) else None
if jobD:
    s, b = t(
        "jobs",
        "consent_false",
        "PUT",
        f"/api/v1/workshop/jobs/{jobD}/consent",
        token=admA,
        body={"consentGranted": False, "reason": "QA"},
    )
    s, b = t(
        "jobs",
        "consent_true",
        "PUT",
        f"/api/v1/workshop/jobs/{jobD}/consent",
        token=admA,
        body={"consentGranted": True},
    )
    s, b = t(
        "jobs",
        "cancel_D",
        "POST",
        f"/api/v1/workshop/jobs/{jobD}/cancel",
        token=admA,
        body={"reason": "QA cleanup"},
    )
# QR with accept header
s, b = t(
    "jobs",
    "qr_png",
    "GET",
    f"/api/v1/workshop/jobs/{fix['jobId']}/qr",
    token=admA,
    accept="image/png",
)
# B job with techB then A reads -> 404
techB = fix["techB"]["id"]
s, b = t(
    "neg",
    "B_job_ok",
    "POST",
    "/api/v1/workshop/jobs",
    token=admB,
    body={
        **jobD,
        "customerName": "QA B Job",
        "vehiclePlate": "QA-B100",
        "assignedTechnicianId": techB,
        "scheduledAt": None,
    },
    headers={"Idempotency-Key": f"qa-c-bjob2-{fix['timestamp']}"},
)
bjob = b.get("id") if isinstance(b, dict) else None
if bjob:
    s, b = t("neg", "A_reads_B_job", "GET", "/api/v1/workshop/jobs/" + bjob, token=admA)
    s, b = t(
        "neg",
        "B_cancels_own",
        "POST",
        f"/api/v1/workshop/jobs/" + bjob + "/cancel",
        token=admB,
        body={"reason": "QA cleanup"},
    )
with open(EV + "/api_workshop_checks.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("done:", len(rows))
