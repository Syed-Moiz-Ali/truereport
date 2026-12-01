"""QC-2 clean acceptance: fresh job, fresh key, same VIN."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(m, p, body=None, tok=None, hdrs=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    if hdrs:
        h.update(hdrs)
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
t = json.loads(
    urllib.request.urlopen(
        urllib.request.Request(
            BASE + "/api/v1/auth/login",
            data=json.dumps(
                {"email": fix["adminA"]["email"], "password": "QaTest#2026!"}
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    )
    .read()
    .decode()
).get("accessToken")
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "QA VIN3",
    "customerPhone": "+971500000077",
    "vehicleVin": "1HGBH41JXMN109199",
    "vehicleMake": "Toyota",
    "vehicleModel": "Yaris",
    "vehicleYear": 2022,
    "vehiclePlate": "QA-VIN3",
    "odometerValue": 100,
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
    tok=t,
    body=body,
    hdrs={"Idempotency-Key": "rem-b2-vin-clean"},
)
print(
    "create:",
    s,
    json.dumps(b.get("warnings")) if isinstance(b, dict) else b,
    flush=True,
)
open("docs/evidence/qa-2026-11-30/remediation/batch2/qc2_warnings.json", "w").write(
    json.dumps(
        {"status": s, "warnings": b.get("warnings") if isinstance(b, dict) else None},
        indent=1,
    )
)
