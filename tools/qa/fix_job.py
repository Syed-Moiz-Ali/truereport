"""Retry job creation with valid VIN. Harness only."""

import json, urllib.request, urllib.error, os

TS = "20261130074618"
EV = "docs/evidence/qa-2026-11-30/api/phase-a"


def req(method, path, body=None, token=None, headers=None):
    url = "http://127.0.0.1:8080" + path
    data = json.dumps(body).encode() if body is not None else None
    h = {"Content-Type": "application/json", "Accept": "application/json"}
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        return e.code, (json.loads(b) if b else b)


def login(e, p):
    s, b = req("POST", "/api/v1/auth/login", {"email": e, "password": p})
    return b.get("accessToken")


adminA = "qa.admin+20261130074618@truereport.test"
tok = login(adminA, "QaTest#2026!")
fix = {"templateVersionId": "01a22b6b-4212-761f-9cab-d4e9ebadde0a"}
tech = "01a22b6b-437c-7f41-a11c-fd5e5f4f57a3"
for vin in ["1HGBH41JXMN109186", "JH4TB2H26CC000000", "1HGCM82633A123456"]:
    body = {
        "templateVersionId": fix["templateVersionId"],
        "customerName": "QA Customer",
        "customerPhone": "+971500000001",
        "customerEmail": "qa.customer@truereport.test",
        "vehicleVin": vin,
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
        "assignedTechnicianId": tech,
        "consentGranted": True,
    }
    s, b = req(
        "POST",
        "/api/v1/workshop/jobs",
        body,
        token=tok,
        headers={"Idempotency-Key": f"qa-job-{vin}"},
    )
    print(vin, s, json.dumps(b, default=str)[:600])
    with open(f"{EV}/POST__workshop_create_job_{vin}.json", "w") as f:
        json.dump(
            {"status": s, "request": body, "response": b}, f, indent=2, default=str
        )
    if s in (200, 201):
        # patch fixtures.json jobId
        import os

        fp = "docs/evidence/qa-2026-11-30/fixtures.json"
        fj = json.load(open(fp))
        fj["jobId"] = b.get("id")
        json.dump(fj, open(fp, "w"), indent=2)
        print("saved jobId", b.get("id"))
        break
