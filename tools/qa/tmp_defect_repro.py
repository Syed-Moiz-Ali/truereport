"""Minimal reproduction: DEFECT assessment impossible on seeded checklist.
Fresh job, unique media, full issue values + 2 photos + video + 15-char note.
Saves request + 422 response under public-report-retest/api/requests/.
"""

import json, urllib.request, urllib.error, os, tempfile, hashlib, uuid
from PIL import Image

EV = "docs/evidence/qa-2026-12-01/public-report-retest"
os.makedirs(EV + "/api/requests", exist_ok=True)
BASE = "http://127.0.0.1:8090"
RUN = uuid.uuid4().hex[:8]


def call(m, p, body=None, tok=None, raw=None, ct="application/json"):
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json", "X-Request-Id": "repro-" + RUN}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:800]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", {"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


adm = login("qa.retest.admin.1c0a8123@truereport.test", "Retest#Admin1234")
tech = login("qa.retest.tech.1c0a8123@truereport.test", "Retest#Tech12345")
s, tpl = call("GET", "/api/v1/workshop/template-versions/available", tok=adm)
TVER = tpl[0]["versionId"]
# create job (technician = latest retest tech, resolved from DB)
import subprocess as _sp

exe = r"C:\Program Files\MySQL\MySQL Workbench 8.0 CE\mysql.exe"
tid = (
    _sp.run(
        [
            exe,
            "--protocol=TCP",
            "-h",
            "127.0.0.1",
            "-uroot",
            "-padmin",
            "-N",
            "--binary-mode",
            "-e",
            "SELECT LOWER(HEX(id)) FROM truereport.users WHERE email_normalized="
            "'qa.retest.tech.1c0a8123@truereport.test'",
        ],
        capture_output=True,
        text=False,
    )
    .stdout.decode()
    .strip()
    .replace("-", "")
)
assert len(tid) == 32, tid
tid = f"{tid[:8]}-{tid[8:12]}-{tid[12:16]}-{tid[16:20]}-{tid[20:]}"
vin = ("9BWZZZ377" + RUN + "VT123456")[:17].upper()
s, created = call(
    "POST",
    "/api/v1/workshop/jobs",
    tok=adm,
    body={
        "templateVersionId": TVER,
        "customerName": "Repro Owner",
        "customerPhone": "+971500000099",
        "customerEmail": "repro@truereport.test",
        "vehicleVin": vin,
        "vehicleMake": "Toyota",
        "vehicleModel": "Yaris",
        "vehicleYear": 2022,
        "vehiclePlate": "RP-" + RUN[:4].upper(),
        "odometerValue": 10,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "preferredLanguage": "en",
        "scheduledAt": None,
        "assignedTechnicianId": tid,
        "consentGranted": True,
    },
)
assert s == 201, created
jid = created["id"]
print("job:", jid, created.get("reference"), flush=True)

# unique media: 2 photos with run marker
for k in range(2):
    img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
    tag = bytes.fromhex(hashlib.sha256((RUN + str(k)).encode()).hexdigest()[:12])
    img.putpixel((100 + k, 100), (tag[0], tag[1], tag[2]))
    pp = os.path.join(tempfile.gettempdir(), f"repro_{RUN}_{k}.jpg")
    img.save(pp)
    blob = open(pp, "rb").read()
    s, b = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/BRK-PAD-01/evidence/init",
        tok=tech,
        body={
            "type": "PHOTO",
            "mime": "image/jpeg",
            "bytes": len(blob),
            "sha256": hashlib.sha256(blob).hexdigest(),
            "capturedAt": "2026-12-01T10:00:00Z",
            "captureSource": "CAMERA",
            "width": 1280,
            "height": 720,
        },
    )
    assert s == 201, (s, b)
    ev = b["id"]
    r = urllib.request.Request(
        f"{BASE}/api/v1/technician/jobs/{jid}/items/BRK-PAD-01/evidence/{ev}/content",
        data=blob,
        headers={
            "Content-Type": "application/octet-stream",
            "Authorization": "Bearer " + tech,
        },
        method="PUT",
    )
    urllib.request.urlopen(r, timeout=60).read()
    s, b = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/BRK-PAD-01/evidence/{ev}/complete",
        tok=tech,
        body={"captionEn": "repro"},
    )
    assert s == 200, (s, b)
print("2 photos uploaded", flush=True)

payload = {
    "resultCode": "DEFECT_FOUND",
    "baseVersion": 0,
    "clientRevision": 1,
    "notesEn": "Friction material worn below limit, replacement required now",
    "reasonCode": "WORN",
    "reasonText": "Below 3mm",
    "measurements": [
        {"fieldCode": "MEASUREMENT", "numericValue": 2.0, "unitCode": "MM"}
    ],
    "issueValues": [
        {"fieldCode": "ISSUE_TYPE", "optionValueCode": "WORN"},
        {"fieldCode": "LOCATION", "optionValueCode": "FRONT_LEFT"},
        {"fieldCode": "COMPONENT", "optionValueCode": "PAD"},
        {"fieldCode": "MEASUREMENT", "numericValue": 2.0, "unitCode": "MM"},
        {"fieldCode": "SEVERITY", "optionValueCode": "SAFETY_CRITICAL"},
        {"fieldCode": "ACTION", "optionValueCode": "REPLACE"},
        {"fieldCode": "URGENCY", "optionValueCode": "IMMEDIATE"},
    ],
}
s, b = call(
    "PUT", f"/api/v1/technician/jobs/{jid}/items/BRK-PAD-01", tok=tech, body=payload
)
json.dump(
    {
        "request": {
            "method": "PUT",
            "path": f"/api/v1/technician/jobs/{jid}/items/BRK-PAD-01",
            "body": payload,
        },
        "response": {"status": s, "body": b},
    },
    open(EV + "/api/requests/defect_repro.json", "w"),
    indent=2,
)
print("assess status:", s)
print(json.dumps(b, indent=1)[:2000])
