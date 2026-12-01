"""Phase C §4: workshop API checks. No 2FA. No live public links. Job A untouched."""

import json, os, urllib.request, urllib.error, csv

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/phase-c"
REQ = EV + "/api/requests"
os.makedirs(REQ, exist_ok=True)


def call(method, path, token=None, body=None, headers=None, query=""):
    url = BASE + path + query
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=25) as resp:
            b = resp.read().decode("utf-8", "replace")
            try:
                jb = json.loads(b) if b.strip() else None
            except:
                jb = b[:400]
            return resp.status, jb
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b)
        except:
            jb = b[:600]
        return e.code, jb
    except Exception as e:
        return -1, str(e)[:300]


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
techA = login(fix["techA1"]["email"], "QaTest#2026!")
plat = login("platform@truereport.test", "Truereport#Local123")
jobA = fix["jobId"]
ver = fix["templateVersionId"]
techA1 = fix["techA1"]["id"]
rows = []


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    save(f"{group}_{scenario}", method, path, s, kw.get("body"), b)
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
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:160]}")
    return s, b


# STAFF
s, b = t("staff", "roster", "GET", "/api/v1/workshop/staff", token=admA)
s, b = t(
    "staff",
    "create_tech_C",
    "POST",
    "/api/v1/workshop/technicians",
    token=admA,
    body={
        "email": f"qa.staffC+{fix['timestamp']}@truereport.test",
        "displayName": "QA Staff C",
        "initialPassword": "QaTest#2026!",
    },
    headers={"Idempotency-Key": f"qa-c-staff-{fix['timestamp']}"},
)
techC = (b.get("userId") or b.get("id")) if isinstance(b, dict) else None
s, b = t(
    "staff",
    "create_same_key",
    "POST",
    "/api/v1/workshop/technicians",
    token=admA,
    body={
        "email": f"qa.staffC+{fix['timestamp']}@truereport.test",
        "displayName": "QA Staff C",
        "initialPassword": "QaTest#2026!",
    },
    headers={"Idempotency-Key": f"qa-c-staff-{fix['timestamp']}"},
)
print(
    "idem same user:",
    techC == ((b.get("userId") or b.get("id")) if isinstance(b, dict) else None),
)
s, b = t(
    "staff",
    "duplicate_email",
    "POST",
    "/api/v1/workshop/technicians",
    token=admA,
    body={
        "email": f"qa.staffC+{fix['timestamp']}@truereport.test",
        "displayName": "Dup",
        "initialPassword": "QaTest#2026!",
    },
    headers={"Idempotency-Key": "qa-c-dup-1"},
)
s, b = t(
    "staff",
    "weak_password",
    "POST",
    "/api/v1/workshop/technicians",
    token=admA,
    body={
        "email": "qa.weak@truereport.test",
        "displayName": "Weak",
        "initialPassword": "short",
    },
    headers={"Idempotency-Key": "qa-c-weak-1"},
)
if techC:
    s, b = t(
        "staff",
        "pw_reset",
        "POST",
        f"/api/v1/workshop/technicians/{techC}/password-reset",
        token=admA,
        headers={"Idempotency-Key": "qa-c-pwr-1"},
    )
    s, b = t(
        "staff",
        "pw_reset_replay",
        "POST",
        f"/api/v1/workshop/technicians/{techC}/password-reset",
        token=admA,
        headers={"Idempotency-Key": "qa-c-pwr-1"},
    )
    s, b = t(
        "staff",
        "disable_C",
        "POST",
        f"/api/v1/platform/users/{techC}/disable",
        token=plat,
        body={"reason": "QA C disable"},
    )
    s, b = t(
        "staff",
        "reactivate_C",
        "POST",
        f"/api/v1/platform/users/{techC}/reactivate",
        token=plat,
        body={"reason": "QA C reactivate"},
    )
# last-admin protection via platform (workshop C has only C2)
s, b = t("staff", "last_admin_probe", "GET", "/api/v1/platform/workshops", token=plat)
# TEMPLATES
s, b = t(
    "tpl",
    "available",
    "GET",
    "/api/v1/workshop/template-versions/available",
    token=admA,
)
s, b = t(
    "tpl",
    "version_detail",
    "GET",
    f"/api/v1/workshop/template-versions/{ver}",
    token=admA,
)
s, b = t("tpl", "workshop_templates", "GET", "/api/v1/workshop/templates", token=admA)
s, b = t("tpl", "versions", "GET", "/api/v1/workshop/templates/versions", token=admA)
s, b = t("tpl", "master_cats", "GET", "/api/v1/workshop/master/categories", token=admA)
s, b = t(
    "tpl",
    "master_items",
    "GET",
    "/api/v1/workshop/master/items",
    token=admA,
    query="?page=0&size=3",
)
tpls = b if False else None
s, b = t(
    "tpl",
    "create_QA",
    "POST",
    "/api/v1/workshop/templates",
    token=admA,
    body={"name": "QA Disposable Template", "description": "QA"},
)
qTid = b.get("id") if isinstance(b, dict) else None
print("qtpl:", s, qTid)
if qTid and s in (200, 201):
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
    s, b = t(
        "tpl", "detail_QA", "GET", f"/api/v1/workshop/templates/{qTid}", token=admA
    )
# TPL-30-GCC untouched check (available still lists v1, 30 items)
s, b = t(
    "tpl",
    "tpl30_intact",
    "GET",
    "/api/v1/workshop/template-versions/available",
    token=admA,
)
# JOBS — reads on job A (untouched)
for name, path in [
    ("list", "/api/v1/workshop/jobs"),
    ("counts", "/api/v1/workshop/jobs/counts"),
    ("dashboard", "/api/v1/workshop/dashboard"),
    ("detail", "/api/v1/workshop/jobs/" + jobA),
    ("assignments", "/api/v1/workshop/jobs/" + jobA + "/assignments"),
    ("review_blocked", "/api/v1/workshop/jobs/" + jobA + "/review"),
    ("publish_checklist", "/api/v1/workshop/jobs/" + jobA + "/publish-checklist"),
    ("public_link_get", "/api/v1/workshop/jobs/" + jobA + "/public-link"),
    ("qr", "/api/v1/workshop/jobs/" + jobA + "/qr"),
    ("documents", "/api/v1/workshop/jobs/" + jobA + "/documents"),
    ("notifications", "/api/v1/workshop/notifications"),
]:
    q = "?page=0&size=5" if name in ("list", "notifications") else ""
    s, b = t("jobs", name, "GET", path, token=admA, query=q)
# create job C per brief data
jobC = {
    "templateVersionId": ver,
    "customerName": "QA Customer C",
    "customerPhone": "+971500000010",
    "customerEmail": "qa.c@truereport.test",
    "vehicleVin": "1HGBH41JXMN109186",
    "vehicleMake": "Toyota",
    "vehicleModel": "Land Cruiser",
    "vehicleYear": 2024,
    "vehiclePlate": "QA-2001",
    "odometerValue": 15000,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": "2026-12-15T10:00:00Z",
    "assignedTechnicianId": techA1,
    "consentGranted": True,
}
s, b = t(
    "jobs",
    "create_C",
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body=jobC,
    headers={"Idempotency-Key": f"qa-c-job-{fix['timestamp']}"},
)
jobCid = b.get("id") if isinstance(b, dict) else None
print("jobC:", s, jobCid)
s, b = t(
    "jobs",
    "create_no_key",
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body={**jobC, "vehiclePlate": "QA-2002", "customerName": "QA NoKey"},
)
print("no-key create:", s)
# duplicate VIN
s, b = t(
    "jobs",
    "dup_vin",
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body={**jobC, "vehiclePlate": "QA-2003"},
    headers={"Idempotency-Key": "qa-c-dupvin"},
)
if jobCid:
    s, b = t(
        "jobs",
        "update_C",
        "PUT",
        f"/api/v1/workshop/jobs/{jobCid}",
        token=admA,
        body={"customerName": "QA Customer C Renamed"},
    )
    s, b = t(
        "jobs",
        "consent_false",
        "PUT",
        f"/api/v1/workshop/jobs/{jobCid}/consent",
        token=admA,
        body={"granted": False},
    )
    s, b = t(
        "jobs",
        "consent_true",
        "PUT",
        f"/api/v1/workshop/jobs/{jobCid}/consent",
        token=admA,
        body={"granted": True},
    )
    s, b = t(
        "jobs",
        "assign_A2",
        "POST",
        f"/api/v1/workshop/jobs/{jobCid}/assign",
        token=admA,
        body={"technicianId": fix["techA2"]["id"]},
    )
    s, b = t(
        "jobs",
        "cancel_noreason",
        "POST",
        f"/api/v1/workshop/jobs/{jobCid}/cancel",
        token=admA,
        body={},
    )
    s, b = t(
        "jobs",
        "cancel_C",
        "POST",
        f"/api/v1/workshop/jobs/{jobCid}/cancel",
        token=admA,
        body={"reason": "QA test cancel"},
    )
    # blocked transitions on ASSIGNED job A (must stay ASSIGNED for Phase D/E)
    for act in ("approve", "reject", "publish"):
        s, b = t(
            "jobs",
            f"{act}_blocked_A",
            "POST",
            f"/api/v1/workshop/jobs/{jobA}/{act}",
            token=admA,
            body={"reason": "QA negative"} if act != "approve" else {},
        )
    s, b = t(
        "jobs",
        "unpublish_blocked_A",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/unpublish",
        token=admA,
        body={},
    )
# REPORTS / DELIVERY — reads only
for name, path in [
    ("report_get", "/api/v1/workshop/jobs/" + jobA + "/report"),
    ("report_pdf", "/api/v1/workshop/jobs/" + jobA + "/report/pdf"),
    ("deliveries", "/api/v1/workshop/jobs/" + jobA + "/deliveries"),
    ("channels", "/api/v1/workshop/delivery-channels"),
]:
    s, b = t("rep", name, "GET", path, token=admA)
# LEGACY reads + invalid create
for name, path in [
    ("jobs", "/api/v1/workshop/legacy/jobs"),
    ("counts", "/api/v1/workshop/legacy/jobs/counts"),
]:
    s, b = t(
        "legacy",
        name,
        "GET",
        path,
        token=admA,
        query="?page=0&size=3" if name == "jobs" else "",
    )
s, b = t(
    "legacy",
    "create_invalid",
    "POST",
    "/api/v1/workshop/legacy/jobs",
    token=admA,
    body={},
)
# AUTHZ matrix
s, b = t("neg", "tech_jobs", "GET", "/api/v1/workshop/jobs", token=techA)
s, b = t("neg", "tech_staff", "GET", "/api/v1/workshop/staff", token=techA)
s, b = t(
    "neg",
    "tech_create",
    "POST",
    "/api/v1/workshop/technicians",
    token=techA,
    body={"email": "x@y.zz", "displayName": "X", "initialPassword": "QaTest#2026!"},
    headers={"Idempotency-Key": "qa-neg-1"},
)
s, b = t("neg", "plat_jobs", "GET", "/api/v1/workshop/jobs", token=plat)
s, b = t("neg", "plat_staff", "GET", "/api/v1/workshop/staff", token=plat)
s, b = t("neg", "notoken", "GET", "/api/v1/workshop/jobs")
s, b = t("neg", "B_reads_A_job", "GET", "/api/v1/workshop/jobs/" + jobA, token=admB)
s, b = t("neg", "A_reads_B_staff", "GET", "/api/v1/workshop/staff", token=admA)
# cross-workshop: B creates job, A tries to read it
s, b = t(
    "neg",
    "B_job",
    "POST",
    "/api/v1/workshop/jobs",
    token=admB,
    body={**jobC, "customerName": "QA B Job", "vehiclePlate": "QA-B100"},
    headers={"Idempotency-Key": f"qa-c-bjob-{fix['timestamp']}"},
)
bjob = b.get("id") if isinstance(b, dict) else None
if bjob:
    s, b = t("neg", "A_reads_B_job", "GET", "/api/v1/workshop/jobs/" + bjob, token=admA)
with open(EV + "/api_workshop_checks.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("done:", len(rows))
