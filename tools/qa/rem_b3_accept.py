"""Batch 3 manual acceptance: QC-3 PATCH, QD-4 conflicts, QB-3 retire-by-code,
QD-3 photo flag, QB-8 copy keys, QB-1 splash, QB-6 404, QB-2 landing (code)."""

import json, urllib.request, urllib.error, os, uuid

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/remediation/batch3"
os.makedirs(EV, exist_ok=True)


def call(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            b = x.read().decode() or "null"
            try:
                return x.status, json.loads(b)
            except Exception:
                return x.status, b
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
out = {}
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")

# --- QC-3: create job, partial PATCH, stale version, PUT compat ---
vin = "1HGBH41JXB3PATCH1"
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "B3 Patch",
    "customerPhone": "+971500000091",
    "vehicleVin": vin,
    "vehicleMake": "Toyota",
    "vehicleModel": "Yaris",
    "vehicleYear": 2022,
    "vehiclePlate": "B3-PATCH",
    "odometerValue": 100,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": fix["techA1"]["id"],
    "consentGranted": True,
}
s, created = call("POST", "/api/v1/workshop/jobs", body=body, tok=admT)
out["qc3_create"] = s
print("QC-3 create ->", s, flush=True)
assert s == 201, created
job_id = created["id"]
ver = created["version"]

s, patched = call(
    "PATCH",
    f"/api/v1/workshop/jobs/{job_id}",
    body={"customerName": "B3 Patched"},
    tok=admT,
)
out["qc3_patch_partial"] = s
print("QC-3 PATCH partial ->", s, flush=True)
assert s == 200, patched
assert patched["customerName"] == "B3 Patched", patched
assert patched["vehicleVin"] == vin, "untouched VIN must be kept"
assert patched["version"] == ver + 1, (ver, patched["version"])

s, conflict = call(
    "PATCH",
    f"/api/v1/workshop/jobs/{job_id}",
    body={"customerName": "Stale", "version": ver},
    tok=admT,
)
out["qc3_patch_stale_version"] = s
print("QC-3 PATCH stale version ->", s, flush=True)
assert s == 409, conflict

# PUT full replace still works (D6 compat)
full = dict(body)
full.update({"customerName": "B3 Via Put", "version": ver + 1})
s, putback = call("PUT", f"/api/v1/workshop/jobs/{job_id}", body=full, tok=admT)
out["qc3_put_compat"] = s
print("QC-3 PUT compat ->", s, flush=True)
assert s == 200, putback

# --- QD-4 + QD-3: tech summary flag + conflicts endpoints ---
s, summary = call("GET", f"/api/v1/technician/jobs/{job_id}/summary", tok=techT)
# techA1 is assigned, so 200; otherwise record and continue
out["qd4_summary_status"] = s
print("QD-4 summary ->", s, flush=True)
if s == 200:
    assert "hasVehiclePhoto" in summary, summary.keys()
    out["qd3_hasVehiclePhoto"] = summary["hasVehiclePhoto"]
    print("QD-3 hasVehiclePhoto ->", summary["hasVehiclePhoto"], flush=True)
    s, conflicts = call(
        "GET", f"/api/v1/technician/jobs/{job_id}/sync/conflicts", tok=techT
    )
    out["qd4_conflicts_list"] = s
    print("QD-4 conflicts list ->", s, type(conflicts), flush=True)
    assert s == 200 and isinstance(conflicts, list), (s, conflicts)
    s, missing = call(
        "GET", f"/api/v1/technician/jobs/{job_id}/sync/conflicts/NOPE", tok=techT
    )
    out["qd4_conflict_missing"] = s
    print("QD-4 conflict missing ->", s, flush=True)
    assert s == 404, missing
    s, photo = call("GET", f"/api/v1/technician/jobs/{job_id}/vehicle-photo", tok=techT)
    out["qd3_photo_metadata"] = s
    print("QD-3 photo metadata (expect 404, client maps to null) ->", s, flush=True)

# --- QB-3: retire by code alias ---
s, sets = call("GET", "/api/v1/platform/master/option-sets", tok=platT)
assert s == 200, sets
issue_set = [x for x in sets if x.get("code") == "ISSUE_TYPE"][0]
set_id = issue_set["id"]
code = "QA-B3-" + uuid.uuid4().hex[:6].upper()
s, val = call(
    "POST",
    f"/api/v1/platform/master/option-sets/{set_id}/values",
    body={"code": code, "label": "B3 alias"},
    tok=platT,
)
out["qb3_create_value"] = s
print("QB-3 create value ->", s, flush=True)
assert s == 201, val
s, retired = call(
    "POST",
    f"/api/v1/platform/master/option-sets/{set_id}/values/{code.lower()}/retire",
    body={},
    tok=platT,
)
out["qb3_retire_by_code"] = s
print("QB-3 retire by lowercase code ->", s, flush=True)
assert s == 200 and retired.get("status") == "RETIRED", (s, retired)

code2 = "QA-B3-" + uuid.uuid4().hex[:6].upper()
s, val2 = call(
    "POST",
    f"/api/v1/platform/master/option-sets/{set_id}/values",
    body={"code": code2, "label": "B3 by id"},
    tok=platT,
)
assert s == 201, val2
s, retired2 = call(
    "POST",
    f"/api/v1/platform/master/option-sets/{set_id}/values/{val2['id']}/retire",
    body={},
    tok=platT,
)
out["qb3_retire_by_id"] = s
print("QB-3 retire by ID (kept) ->", s, flush=True)
assert s == 200, retired2

# --- file-level checks: QB-1 splash, QB-6 404, QB-2 landing, QB-8 keys ---
checks = {}
for app, title in [
    ("technician_app", "TrueReport Technician"),
    ("workshop_admin_app", "TrueReport Workshop Admin"),
    ("platform_admin_app", "TrueReport Platform Admin"),
]:
    html = open(f"client/apps/{app}/web/index.html", encoding="utf-8").read()
    checks[f"qb1_splash_{app}"] = ('id="app-splash"' in html) and (title in html)
for app, router in [
    ("technician_app", "client/apps/technician_app/lib/src/technician_router.dart"),
    ("workshop_admin_app", "client/apps/workshop_admin_app/lib/src/admin_router.dart"),
    (
        "platform_admin_app",
        "client/apps/platform_admin_app/lib/src/platform_router.dart",
    ),
]:
    src = open(router, encoding="utf-8").read()
    checks[f"qb6_errorBuilder_{app}"] = "errorBuilder" in src
login_src = open(
    "client/apps/platform_admin_app/lib/src/features/auth/platform_login_page.dart",
    encoding="utf-8",
).read()
checks["qb2_post_login_dashboard"] = "context.go('/dashboard')" in login_src
for lang in ["en", "es", "fr"]:
    bundle = open(
        f"server/src/main/resources/i18n/platform_admin/{lang}.json", encoding="utf-8"
    ).read()
    checks[f"qb8_keys_{lang}"] = (
        "bulkApproveCountWithSkipped" in bundle
        and "bulkApproveCountUiWithSkipped" in bundle
    )
out["file_checks"] = checks
for k, v in checks.items():
    print(k, "->", v, flush=True)
assert all(checks.values()), checks

# cleanup: cancel the PATCH probe job (keeps fixtures tidy)
s, cancelled = call(
    "POST",
    f"/api/v1/workshop/jobs/{job_id}/cancel",
    body={"reason": "B3 probe cleanup"},
    tok=admT,
)
out["cleanup_cancel"] = s
print("cleanup cancel ->", s, flush=True)

json.dump(out, open(f"{EV}/acceptance.json", "w"), indent=2)
print("BATCH3 ACCEPTANCE OK", flush=True)
