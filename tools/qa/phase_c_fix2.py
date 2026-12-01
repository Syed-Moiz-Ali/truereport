"""B-job tenancy with correct tech + full-replace update proof."""

import json, csv, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/phase-c"
REQ = EV + "/api/requests"


def call(method, path, token=None, body=None, headers=None, query=""):
    url = BASE + path + query
    import json as j

    data = j.dumps(body).encode() if body is not None else None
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
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admA = login(fix["adminA"]["email"], "QaTest#2026!")
admB = login(fix["adminB"]["email"], "QaTest#2026!")
rows = list(csv.DictReader(open(EV + "/api_workshop_checks.csv", encoding="utf-8")))


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    open(f"{REQ}/{group}_{scenario}.json", "w").write(
        json.dumps(
            {
                "method": method,
                "path": path,
                "status": s,
                "request": kw.get("body"),
                "response": b,
            },
            indent=2,
            default=str,
        )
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
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:150]}")
    return s, b


jobD = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "QA B Job",
    "customerPhone": "+971500000012",
    "customerEmail": "qa.b@truereport.test",
    "vehicleVin": "1HGBH41JXMN109186",
    "vehicleMake": "Toyota",
    "vehicleModel": "LC",
    "vehicleYear": 2024,
    "vehiclePlate": "QA-B100",
    "odometerValue": 8000,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": fix["techB"]["id"],
    "consentGranted": True,
}
s, b = t(
    "neg",
    "B_job_ok",
    "POST",
    "/api/v1/workshop/jobs",
    token=admB,
    body=jobD,
    headers={"Idempotency-Key": f"qa-c-bjob3-{fix['timestamp']}"},
)
bjob = b.get("id") if isinstance(b, dict) else None
if bjob:
    s, b = t("neg", "A_reads_B_job", "GET", "/api/v1/workshop/jobs/" + bjob, token=admA)
    s, b = t(
        "neg",
        "B_cancels_own",
        "POST",
        "/api/v1/workshop/jobs/" + bjob + "/cancel",
        token=admB,
        body={"reason": "QA cleanup"},
    )
# full-replace update proof on job D (DRAFT, full payload + rename)
jobDfull = dict(jobD, customerName="QA Consent Renamed")
s, b = t(
    "jobs",
    "update_full_D",
    "PUT",
    "/api/v1/workshop/jobs/01a22bdf-0a85-7e49-8a17-ca664c1e2383",
    token=admA,
    body=jobDfull,
)
with open(EV + "/api_workshop_checks.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("done:", len(rows))
