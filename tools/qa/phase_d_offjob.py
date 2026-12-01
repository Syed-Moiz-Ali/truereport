"""Create OFF1 job for offline/sync + vehicle photo tests."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None, headers=None):
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = "Bearer " + token
    if headers:
        h.update(headers)
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admA = login(fix["adminA"]["email"], "QaTest#2026!")
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "QA Offline",
    "customerPhone": "+971500000030",
    "vehicleVin": "1HGBH41JXMN109186",
    "vehicleMake": "Toyota",
    "vehicleModel": "LC",
    "vehicleYear": 2024,
    "vehiclePlate": "QA-OFF1",
    "odometerValue": 9000,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": fix["techA1"]["id"],
    "consentGranted": True,
}
s, b = call(
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body=body,
    headers={"Idempotency-Key": "qa-d-off1"},
)
print(s, (b.get("id"), b.get("status")) if isinstance(b, dict) else b)
open("docs/evidence/qa-2026-11-30/phase-d/offline_job.json", "w").write(
    json.dumps({"id": b.get("id") if isinstance(b, dict) else None}, indent=2)
)
