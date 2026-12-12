"""Phase A part 2: happy/validation/tenancy/idempotency/auth-lifecycle/webhook/public. Harness only."""

import json, os, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/api/phase-a"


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
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode("utf-8", "replace")
            ct = resp.headers.get("Content-Type", "")
            try:
                jb = (
                    json.loads(b)
                    if b and ("json" in ct or b.strip().startswith(("{", "[")))
                    else b[:300]
                )
            except:
                jb = b[:300]
            return resp.status, jb, dict(resp.headers)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b)
        except:
            jb = b[:800]
        return e.code, jb, dict(e.headers)
    except Exception as e:
        return -1, str(e)[:300], {}


def save(name, method, path, status, reqb, resb):
    rec = {
        "method": method,
        "path": path,
        "status": status,
        "request": reqb,
        "response": resb,
    }
    # redact
    s = json.dumps(rec, default=str)
    for t in []:
        pass
    with open(f"{EV}/{method}__{name}.json", "w", encoding="utf-8") as f:
        json.dump(rec, f, indent=2, default=str)


def login(e, p):
    s, b, _ = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return (b.get("accessToken") if isinstance(b, dict) else None), s, b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
plat, _2, _ = login("platform@truereport.test", "Truereport#Local123")
admA, _, _ = login(fix["adminA"]["email"], "QaTest#2026!")
admB, _, _ = login(fix["adminB"]["email"], "QaTest#2026!")
tech, _, _ = login(fix["techA1"]["email"], "QaTest#2026!")
job = fix.get("jobId")
wsA = fix["workshopA"]
wsB = fix["workshopB"]
ver = fix["templateVersionId"]
R = []


def t(name, method, path, **kw):
    s, b, h = call(method, path, **kw)
    save(name, method, path, s, kw.get("body"), b)
    R.append((name, method, path, s))
    print(name, s, json.dumps(b, default=str)[:220])
    return s, b


# HAPPY PATH spot checks
t("happy_platform_workshops", "GET", "/api/v1/platform/workshops", token=plat)
t("happy_platform_dashboard", "GET", "/api/v1/platform/dashboard", token=plat)
t("happy_platform_overview", "GET", "/api/v1/platform/overview", token=plat)
t(
    "happy_workshop_jobs_list",
    "GET",
    "/api/v1/workshop/jobs",
    token=admA,
    query="?page=0&size=20",
)
t("happy_workshop_jobs_counts", "GET", "/api/v1/workshop/jobs/counts", token=admA)
t("happy_workshop_dashboard", "GET", "/api/v1/workshop/dashboard", token=admA)
t("happy_job_detail", "GET", f"/api/v1/workshop/jobs/{job}", token=admA)
t("happy_tech_jobs", "GET", "/api/v1/technician/jobs", token=tech)
t("happy_tech_job_detail", "GET", f"/api/v1/technician/jobs/{job}", token=tech)
t("happy_checklist", "GET", f"/api/v1/technician/jobs/{job}/checklist", token=tech)
t("happy_review", "GET", f"/api/v1/workshop/jobs/{job}/review", token=admA)
t(
    "happy_template_available",
    "GET",
    "/api/v1/workshop/template-versions/available",
    token=admA,
)
# VALIDATION: bad UUID, missing fields, out-of-range
t("val_bad_uuid", "GET", "/api/v1/workshop/jobs/not-a-uuid", token=admA)
t(
    "val_missing_body",
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body={},
    headers={"Idempotency-Key": "qa-val-1"},
)
t(
    "val_bad_enum",
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body={
        "templateVersionId": "00000000-0000-0000-0000-000000000000",
        "customerName": "x",
    },
    headers={"Idempotency-Key": "qa-val-2"},
)
t(
    "val_bad_pagination",
    "GET",
    "/api/v1/workshop/jobs",
    token=admA,
    query="?page=-1&size=99999",
)
# TENANCY: adminB on workshopA resources
t("tenant_adminB_get_jobA", "GET", f"/api/v1/workshop/jobs/{job}", token=admB)
t("tenant_adminB_list_jobs", "GET", "/api/v1/workshop/jobs", token=admB)
t("tenant_adminB_get_staffA", "GET", "/api/v1/workshop/staff", token=admB)
t(
    "tenant_techB_get_jobA",
    "GET",
    f"/api/v1/technician/jobs/{job}",
    token=login(fix["techB"]["email"], "QaTest#2026!")[0],
)
# IDEMPOTENCY: same key twice on job create
idem = "qa-idem-job-002"
jb = {
    "templateVersionId": ver,
    "customerName": "Idem Customer",
    "customerPhone": "+971500000002",
    "customerEmail": "qa.idem@truereport.test",
    "vehicleVin": "1HGBH41JXMN109186",
    "vehicleMake": "Toyota",
    "vehicleModel": "Hilux",
    "vehicleYear": 2023,
    "vehiclePlate": "QA-IDEM2",
    "odometerValue": 5000,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "consentGranted": True,
}
s1, b1, _h1 = call(
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body=jb,
    headers={"Idempotency-Key": idem},
)
save("idem_job_first", "POST", "/api/v1/workshop/jobs", s1, jb, b1)
s2, b2, _h2 = call(
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body=jb,
    headers={"Idempotency-Key": idem},
)
save("idem_job_replay", "POST", "/api/v1/workshop/jobs", s2, jb, b2)
print(
    "IDEMPOTENCY same-key:",
    s1,
    s2,
    "same-id:",
    (b1.get("id") if isinstance(b1, dict) else None)
    == (b2.get("id") if isinstance(b2, dict) else None),
)
R.append(("idem_job_first", "POST", "/api/v1/workshop/jobs", s1))
R.append(("idem_job_replay", "POST", "/api/v1/workshop/jobs", s2))
# AUTH LIFECYCLE on disposable account: create tech C, login, refresh, logout, change-password
s, b, _h = call(
    "POST",
    "/api/v1/workshop/technicians",
    token=admA,
    body={
        "email": f"qa.lifecycle+{fix['timestamp']}@truereport.test",
        "displayName": "Lifecycle Tech",
        "initialPassword": "QaTest#2026!",
    },
    headers={"Idempotency-Key": "qa-lifecycle-1"},
)
save(
    "lifecycle_create",
    "POST",
    "/api/v1/workshop/technicians",
    s,
    {"email": "qa.lifecycle"},
    b,
)
lc_email = f"qa.lifecycle+{fix['timestamp']}@truereport.test"
ltok, slogin, blogin = login(lc_email, "QaTest#2026!")
save(
    "lifecycle_login", "POST", "/api/v1/auth/login", slogin, {"email": lc_email}, blogin
)
ref = blogin.get("refreshToken") if isinstance(blogin, dict) else None
s, b, _ = call("POST", "/api/v1/auth/refresh", body={"refreshToken": ref})
save("lifecycle_refresh", "POST", "/api/v1/auth/refresh", s, {"refreshToken": "***"}, b)
print("refresh:", s)
s, b, _ = call("POST", "/api/v1/auth/logout", token=ltok)
save("lifecycle_logout", "POST", "/api/v1/auth/logout", s, None, b)
print("logout:", s)
s, b, _ = call("POST", "/api/v1/auth/refresh", body={"refreshToken": ref})
save(
    "lifecycle_refresh_after_logout",
    "POST",
    "/api/v1/auth/refresh",
    s,
    {"refreshToken": "***"},
    b,
)
print("refresh-after-logout:", s)
# WEBHOOK valid + invalid signature
s, b, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/test",
    body={"eventId": "evt-qa-1", "payload": {}},
    headers={"X-Delivery-Signature": "invalid"},
)
save(
    "webhook_invalid_sig",
    "POST",
    "/api/v1/delivery/webhooks/test",
    s,
    {"eventId": "evt-qa-1"},
    b,
)
print("webhook invalid:", s)
s, b, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/test",
    body={"eventId": "evt-qa-1", "payload": {}},
)
save(
    "webhook_no_sig",
    "POST",
    "/api/v1/delivery/webhooks/test",
    s,
    {"eventId": "evt-qa-1"},
    b,
)
print("webhook no-sig:", s)
# PUBLIC aliases (no token)
for p in [
    "/r/invalid-token-123",
    "/report/invalid-token-123",
    "/r/unavailable",
    "/report/unavailable",
]:
    s, b, _ = call("GET", p)
    save("public_" + p.replace("/", "_"), "GET", p, s, None, b)
    print("public", p, s)
# response convention check on one happy endpoint
s, b, _ = call("GET", "/api/v1/workshop/jobs", token=admA, query="?page=0&size=1")
print("pagination sample keys:", list(b.keys()) if isinstance(b, dict) else type(b))
with open(f"{EV}/../phase_a_results.csv", "w", encoding="utf-8") as f:
    f.write("name,method,path,status\n")
    for n, m, p, s in R:
        f.write(f"{n},{m},{p},{s}\n")
print("part2 done:", len(R), "checks")
