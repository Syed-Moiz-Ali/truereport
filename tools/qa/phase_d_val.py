"""OFF2 creation + validation probes on OFF1 (open job)."""

import json, hashlib, urllib.request, urllib.error, csv, base64

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(
    method,
    path,
    token=None,
    body=None,
    headers=None,
    query="",
    raw=None,
    ct="application/json",
):
    import json as j

    url = BASE + path + query
    data = (
        raw
        if raw is not None
        else (j.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if data is not None:
        h["Content-Type"] = ct
    if token:
        h["Authorization"] = "Bearer " + token
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read()
            try:
                return resp.status, j.loads(b.decode() or "null")
            except:
                return resp.status, f"<{len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:500]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admA = login(fix["adminA"]["email"], "QaTest#2026!")
techA = login(fix["techA1"]["email"], "QaTest#2026!")
off = json.load(open(EV + "/offline_job.json"))["id"]
# OFF2 for offline scenario
s, b = call(
    "POST",
    "/api/v1/workshop/jobs",
    token=admA,
    body={
        "templateVersionId": fix["templateVersionId"],
        "customerName": "QA Offline2",
        "customerPhone": "+971500000031",
        "vehicleVin": "1HGBH41JXMN109186",
        "vehicleMake": "Toyota",
        "vehicleModel": "LC",
        "vehicleYear": 2024,
        "vehiclePlate": "QA-OFF2",
        "odometerValue": 9000,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "preferredLanguage": "en",
        "scheduledAt": None,
        "assignedTechnicianId": fix["techA1"]["id"],
        "consentGranted": True,
    },
    headers={"Idempotency-Key": "qa-d-off2"},
)
off2 = b.get("id") if isinstance(b, dict) else None
print("OFF2:", s, off2)
open(EV + "/offline_job2.json", "w").write(json.dumps({"id": off2}, indent=2))
rows = (
    list(csv.DictReader(open(EV + "/api_tech_checks.csv", encoding="utf-8")))
    if False
    else []
)
rows = []


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    open(f"{EV}/api/requests/{group}_{scenario}.json", "w").write(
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
        )[:2500]
    )
    rows.append(
        {
            "group": group,
            "method": method,
            "path": path,
            "scenario": scenario,
            "status": str(s),
            "result": "",
            "notes": json.dumps(b, default=str)[:150],
        }
    )
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:160]}")
    return s, b


# validation on OPEN job OFF1
s, b = t(
    "val2",
    "bad_item",
    "PUT",
    f"/api/v1/technician/jobs/{off}/items/NOPE-01",
    token=techA,
    body={"resultCode": "NO_ISSUE_OBSERVED", "baseVersion": 0},
)
s, b = t(
    "val2",
    "bad_result",
    "PUT",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01",
    token=techA,
    body={"resultCode": "BOGUS", "baseVersion": 0},
)
s, b = t(
    "val2",
    "spoof_init",
    "POST",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/init",
    token=techA,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": 23,
        "sha256": hashlib.sha256(b"<html>nope</html>").hexdigest(),
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "x",
    },
)
s, b = t(
    "val2",
    "oversize",
    "POST",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/init",
    token=techA,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": 11 * 1024 * 1024,
        "sha256": "d" * 64,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "big",
    },
)
s, b = t(
    "val2",
    "traversal",
    "POST",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/init",
    token=techA,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": 100,
        "sha256": "e" * 64,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "../../etc/passwd",
    },
)
s, b = t(
    "val2",
    "sig_empty",
    "POST",
    f"/api/v1/technician/jobs/{off}/signature",
    token=techA,
    body={},
)
s, b = t(
    "val2",
    "sig_bad64",
    "POST",
    f"/api/v1/technician/jobs/{off}/signature",
    token=techA,
    body={
        "signerName": "T",
        "deviceId": "D",
        "method": "DRAWN",
        "signatureBase64": "!!!",
        "mime": "image/png",
    },
)
s, b = t(
    "val2",
    "sig_wrongmime",
    "POST",
    f"/api/v1/technician/jobs/{off}/signature",
    token=techA,
    body={
        "signerName": "T",
        "deviceId": "D",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(b"abc").decode(),
        "mime": "text/plain",
    },
)
s, b = t(
    "val2",
    "complete_open_blocked",
    "POST",
    f"/api/v1/technician/jobs/{off}/complete",
    token=techA,
    body={},
)
import csv as _c

with open(EV + "/api_tech_checks2.csv", "w", newline="", encoding="utf-8") as f:
    w = _c.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("done:", len(rows))
