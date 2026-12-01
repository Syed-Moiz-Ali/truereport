"""Phase A bootstrap + contract/authorization sweep. Test harness only."""

import json, os, sys, time, urllib.request, urllib.error
from datetime import datetime, timezone

BASE = "http://127.0.0.1:8080"
API = BASE + "/api/v1"
DATE = "2026-11-30"
EV = f"docs/evidence/qa-{DATE}"
API_EV = f"{EV}/api/phase-a"
os.makedirs(API_EV, exist_ok=True)

TS = datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S")
LOG = []


def req(method, path, body=None, token=None, headers=None, raw_path=False):
    url = path if raw_path else (BASE + path if path.startswith("/") else path)
    data = json.dumps(body).encode() if body is not None else None
    h = {"Content-Type": "application/json", "Accept": "application/json"}
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode("utf-8", "replace")
            try:
                jb = json.loads(b) if b else None
            except:
                jb = b
            return resp.status, jb, dict(resp.headers)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b) if b else None
        except:
            jb = b
        return e.code, jb, dict(e.headers)
    except Exception as e:
        return -1, {"error": str(e)}, {}


def save(name, method, path, status, req_body, resp_body, extra=None):
    rec = {
        "method": method,
        "path": path,
        "status": status,
        "request": req_body,
        "response": resp_body,
        "extra": extra,
    }
    fn = f"{API_EV}/{method}__{name}.json"
    with open(fn, "w", encoding="utf-8") as f:
        json.dump(redact(rec), f, indent=2, default=str)
    LOG.append((method, path, status, fn))


def redact(o):
    if isinstance(o, dict):
        out = {}
        for k, v in o.items():
            lk = k.lower()
            if any(
                s in lk
                for s in ("token", "password", "secret", "authorization", "hash")
            ):
                out[k] = "***REDACTED***"
            else:
                out[k] = redact(v)
        return out
    if isinstance(o, list):
        return [redact(x) for x in o]
    if isinstance(o, str) and len(o) > 400 and "eyJ" in o:
        return "***REDACTED-JWT***"
    return o


# 1. login platform admin
st, body, _ = req(
    "POST",
    "/api/v1/auth/login",
    {"email": "platform@truereport.test", "password": "Truereport#Local123"},
)
save(
    "auth_login_platform",
    "POST",
    "/api/v1/auth/login",
    st,
    {"email": "platform@truereport.test"},
    body,
)
assert st == 200, f"platform login failed: {st} {body}"
plat_token = body.get("accessToken") or body.get("token") or body.get("access_token")
plat_refresh = body.get("refreshToken") or body.get("refresh_token")
print(
    "platform login:",
    st,
    "platformAdmin:",
    body.get("platformAdmin"),
    "role:",
    body.get("role"),
)

# 2. seed default checklist
st, body, _ = req(
    "POST", "/api/v1/platform/seed/default-checklist", {}, token=plat_token
)
save(
    "platform_seed_default-checklist",
    "POST",
    "/api/v1/platform/seed/default-checklist",
    st,
    {},
    body,
)
print("seed:", st, json.dumps(body, default=str)[:500])

# 3. create workshop A
st, body, _ = req(
    "POST",
    "/api/v1/platform/workshops",
    {
        "name": "QA Workshop",
        "branchName": "QA Bay",
        "contactEmail": "qa.workshop@truereport.test",
        "timezone": "Asia/Dubai",
    },
    token=plat_token,
)
save(
    "platform_create_workshop_A",
    "POST",
    "/api/v1/platform/workshops",
    st,
    {"name": "QA Workshop"},
    body,
)
print("workshop A:", st, body)
wsA = body.get("id") if isinstance(body, dict) else None

# 4. create workshop admin A
adminA_email = f"qa.admin+{TS}@truereport.test"
st, body, _ = req(
    "POST",
    "/api/v1/platform/users",
    {
        "email": adminA_email,
        "displayName": "QA Workshop Admin",
        "temporaryPassword": "QaTest#2026!",
        "role": "WORKSHOP_ADMIN",
        "workshopId": wsA,
    },
    token=plat_token,
    headers={"Idempotency-Key": f"qa-create-admin-{TS}"},
)
save(
    "platform_create_admin_A",
    "POST",
    "/api/v1/platform/users",
    st,
    {"email": adminA_email},
    body,
)
print("admin A:", st, body)
adminA_id = (body.get("id") or body.get("userId")) if isinstance(body, dict) else None

# 4b. idempotency: same key twice must not duplicate
st2, body2, _ = req(
    "POST",
    "/api/v1/platform/users",
    {
        "email": adminA_email,
        "displayName": "QA Workshop Admin",
        "temporaryPassword": "QaTest#2026!",
        "role": "WORKSHOP_ADMIN",
        "workshopId": wsA,
    },
    token=plat_token,
    headers={"Idempotency-Key": f"qa-create-admin-{TS}"},
)
save(
    "platform_create_admin_A_idempotent-replay",
    "POST",
    "/api/v1/platform/users",
    st2,
    {"email": adminA_email, "replay": True},
    body2,
)
print("admin A replay same key:", st2, body2)

# 5. login workshop admin A
st, body, _ = req(
    "POST", "/api/v1/auth/login", {"email": adminA_email, "password": "QaTest#2026!"}
)
save(
    "auth_login_workshop_admin_A",
    "POST",
    "/api/v1/auth/login",
    st,
    {"email": adminA_email},
    body,
)
print("admin A login:", st, json.dumps(body, default=str)[:400])
adminA_token = (
    body.get("accessToken") or body.get("token") if isinstance(body, dict) else None
)

# 6. create technician A1, A2
techA1_email = f"qa.tech+{TS}a@truereport.test"
st, body, _ = req(
    "POST",
    "/api/v1/workshop/technicians",
    {
        "email": techA1_email,
        "displayName": "QA Technician",
        "initialPassword": "QaTest#2026!",
    },
    token=adminA_token,
    headers={"Idempotency-Key": f"qa-create-tech-{TS}a"},
)
save(
    "workshop_create_tech_A1",
    "POST",
    "/api/v1/workshop/technicians",
    st,
    {"email": techA1_email},
    body,
)
print("tech A1:", st, body)
techA1_id = (body.get("id") or body.get("userId")) if isinstance(body, dict) else None

techA2_email = f"qa.tech+{TS}b@truereport.test"
st, body, _ = req(
    "POST",
    "/api/v1/workshop/technicians",
    {
        "email": techA2_email,
        "displayName": "QA Technician Two",
        "initialPassword": "QaTest#2026!",
    },
    token=adminA_token,
    headers={"Idempotency-Key": f"qa-create-tech-{TS}b"},
)
save(
    "workshop_create_tech_A2",
    "POST",
    "/api/v1/workshop/technicians",
    st,
    {"email": techA2_email},
    body,
)
print("tech A2:", st, body)
techA2_id = (body.get("id") or body.get("userId")) if isinstance(body, dict) else None

# 7. available template versions
st, body, _ = req(
    "GET", "/api/v1/workshop/template-versions/available", token=adminA_token
)
save(
    "workshop_template-versions_available",
    "GET",
    "/api/v1/workshop/template-versions/available",
    st,
    None,
    body,
)
print("available:", st, json.dumps(body, default=str)[:800])
versionId = None
if isinstance(body, list) and body:
    versionId = body[0].get("versionId") or body[0].get("id")
elif isinstance(body, dict):
    for k in ("items", "content", "versions", "data"):
        if isinstance(body.get(k), list) and body[k]:
            versionId = body[k][0].get("versionId") or body[k][0].get("id")
            break
print("versionId:", versionId)

# 8. create job
job_body = {
    "templateVersionId": versionId,
    "customerName": "QA Customer",
    "customerPhone": "+971500000001",
    "customerEmail": "qa.customer@truereport.test",
    "vehicleVin": "QATEST00000000001",
    "vehicleMake": "Toyota",
    "vehicleModel": "Land Cruiser",
    "vehicleYear": 2024,
    "vehiclePlate": "QA-1001",
    "odometerValue": 12000,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": techA1_id,
    "consentGranted": True,
}
st, body, _ = req(
    "POST",
    "/api/v1/workshop/jobs",
    job_body,
    token=adminA_token,
    headers={"Idempotency-Key": f"qa-create-job-{TS}"},
)
save("workshop_create_job_A1", "POST", "/api/v1/workshop/jobs", st, job_body, body)
print("job:", st, json.dumps(body, default=str)[:800])
jobId = body.get("id") if isinstance(body, dict) else None

# 9. workshop B + admin B + tech B for tenancy
st, body, _ = req(
    "POST",
    "/api/v1/platform/workshops",
    {
        "name": "QA Workshop B",
        "branchName": "QA Bay B",
        "contactEmail": "qa.workshopB@truereport.test",
        "timezone": "Asia/Dubai",
    },
    token=plat_token,
)
save(
    "platform_create_workshop_B",
    "POST",
    "/api/v1/platform/workshops",
    st,
    {"name": "QA Workshop B"},
    body,
)
wsB = body.get("id") if isinstance(body, dict) else None
adminB_email = f"qa.adminB+{TS}@truereport.test"
st, body, _ = req(
    "POST",
    "/api/v1/platform/users",
    {
        "email": adminB_email,
        "displayName": "QA Workshop Admin B",
        "temporaryPassword": "QaTest#2026!",
        "role": "WORKSHOP_ADMIN",
        "workshopId": wsB,
    },
    token=plat_token,
    headers={"Idempotency-Key": f"qa-create-adminB-{TS}"},
)
save(
    "platform_create_admin_B",
    "POST",
    "/api/v1/platform/users",
    st,
    {"email": adminB_email},
    body,
)
st, body, _ = req(
    "POST", "/api/v1/auth/login", {"email": adminB_email, "password": "QaTest#2026!"}
)
save(
    "auth_login_workshop_admin_B",
    "POST",
    "/api/v1/auth/login",
    st,
    {"email": adminB_email},
    body,
)
adminB_token = (
    body.get("accessToken") or body.get("token") if isinstance(body, dict) else None
)
techB_email = f"qa.techB+{TS}@truereport.test"
st, body, _ = req(
    "POST",
    "/api/v1/workshop/technicians",
    {
        "email": techB_email,
        "displayName": "QA Tech B",
        "initialPassword": "QaTest#2026!",
    },
    token=adminB_token,
    headers={"Idempotency-Key": f"qa-create-techB-{TS}"},
)
save(
    "workshop_create_tech_B",
    "POST",
    "/api/v1/workshop/technicians",
    st,
    {"email": techB_email},
    body,
)
techB_id = (body.get("id") or body.get("userId")) if isinstance(body, dict) else None

# tech login
st, body, _ = req(
    "POST", "/api/v1/auth/login", {"email": techA1_email, "password": "QaTest#2026!"}
)
save(
    "auth_login_technician_A1",
    "POST",
    "/api/v1/auth/login",
    st,
    {"email": techA1_email},
    body,
)
techA1_token = (
    body.get("accessToken") or body.get("token") if isinstance(body, dict) else None
)
print("tech login:", st)

fixture = {
    "timestamp": TS,
    "platformAdmin": "platform@truereport.test",
    "workshopA": wsA,
    "adminA": {"email": adminA_email, "id": adminA_id},
    "techA1": {"email": techA1_email, "id": techA1_id},
    "techA2": {"email": techA2_email, "id": techA2_id},
    "workshopB": wsB,
    "adminB": {"email": adminB_email},
    "techB": {"email": techB_email, "id": techB_id},
    "templateVersionId": versionId,
    "jobId": jobId,
}
with open(f"{EV}/fixtures.json", "w") as f:
    json.dump(redact(fixture), f, indent=2)
print("FIXTURE:", json.dumps(redact(fixture), indent=2))
print(f"bootstrap done. evidence: {API_EV}, fixtures: {EV}/fixtures.json")
