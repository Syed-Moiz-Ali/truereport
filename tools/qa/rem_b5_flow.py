"""Batch 5: drive one fresh job DRAFT -> PUBLISHED with active link, so the
delivery/webhook E2E has a sendable job. Reuses the proven Phase D flow
(photo+video evidence, NO_ISSUE assessments, signature, complete) then
approve -> publish -> link. Output: batch5/flow_job.json
Run: python tools/qa/rem_b5_flow.py (API must be up)
"""

import base64, hashlib, json, os, subprocess, sys, tempfile, time, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-11-30/remediation/batch5"
os.makedirs(EV, exist_ok=True)
BASE = "http://127.0.0.1:8090"
out = {}
QA_EMAIL = "qa.delivery@truereport.test"


def call(m, p, body=None, tok=None, raw=None, ct="application/json", timeout=60):
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=timeout) as x:
            b = x.read()
            try:
                return x.status, json.loads(b.decode() or "null")
            except Exception:
                return x.status, b
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:500]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")

# 1. create (consent granted, tech assigned, allowlisted email)
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "B5 Flow",
    "customerPhone": "+971500000093",
    "customerEmail": QA_EMAIL,
    "vehicleVin": "1HGBH41JXB5FLWD17",
    "vehicleMake": "Toyota",
    "vehicleModel": "Yaris",
    "vehicleYear": 2022,
    "vehiclePlate": "B5-FLOW",
    "odometerValue": 10,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": fix["techA1"]["id"],
    "consentGranted": True,
}
s, created = call("POST", "/api/v1/workshop/jobs", body=body, tok=admT)
assert s == 201, created
jid = created["id"]
print("created", jid, created.get("reference"), flush=True)

# 2. checklist + per-item photo/video evidence + NO_ISSUE assessment
s, cl = call("GET", f"/api/v1/technician/jobs/{jid}/checklist", tok=techT)
assert s == 200, cl
items = cl["items"]
from PIL import Image


def make_jpg(i):
    img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
    img.putpixel(
        ((i * 13 + RUN_SALT) % 1280, (i * 7 + RUN_SALT) % 720),
        (200, (i * 13 + RUN_SALT) % 256, (i * 29 + RUN_SALT) % 256),
    )
    p = os.path.join(tempfile.gettempdir(), f"b5_ev_{i}.jpg")
    img.save(p, quality=85)
    b = open(p, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


meas = {
    "BRK-PAD-01": (1.5, "MM"),
    "ELE-BAT-01": (12.6, "V"),
    "BOD-PNT-01": (100, "UM"),
    "ROA-STR-01": (5, "MM"),
    "BRK-ROT-01": (20, "MM"),
    "ELE-ALT-01": (14.2, "V"),
    "BRK-HYD-01": (50, "BAR"),
    "INT-AC-01": (22, "C"),
    "TYRE-SET-01": (32, "PSI"),
}
ok, fails = 0, []
import random as _rs

RUN_SALT = _rs.randint(0, 359)
for i, it in enumerate(items):
    code = it["itemCode"]
    jpg, sha = make_jpg(i)
    s1, b1 = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/init",
        tok=techT,
        body={
            "type": "PHOTO",
            "mime": "image/jpeg",
            "bytes": len(jpg),
            "sha256": sha,
            "capturedAt": "2026-11-30T10:00:00Z",
            "captureSource": "CAMERA",
            "width": 1280,
            "height": 720,
            "captionEn": f"B5 {code}",
        },
    )
    if s1 != 201:
        fails.append((code, "pinit", s1, b1))
        continue
    ev = b1["id"]
    s2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{ev}/content",
        tok=techT,
        raw=jpg,
        ct="application/octet-stream",
    )
    s3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{ev}/complete",
        tok=techT,
        body={"captionEn": f"B5 {code}"},
    )
    if s2 not in (200, 201) or s3 != 200:
        fails.append((code, "pupload", s2, s3))
        continue
    vp = os.path.join(tempfile.gettempdir(), f"b5_vid_{i}.mp4")
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-f",
            "lavfi",
            "-i",
            "testsrc=duration=1:size=320x240:rate=10",
            "-vf",
            f"hue=h={(i * 37 + RUN_SALT) % 360}",
            "-pix_fmt",
            "yuv420p",
            vp,
        ],
        check=True,
    )
    vid = open(vp, "rb").read()
    vsha = hashlib.sha256(vid).hexdigest()
    sv, bv = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/init",
        tok=techT,
        body={
            "type": "VIDEO",
            "mime": "video/mp4",
            "bytes": len(vid),
            "sha256": vsha,
            "capturedAt": "2026-11-30T10:00:00Z",
            "captureSource": "CAMERA",
            "width": 320,
            "height": 240,
            "durationMs": 5000,
            "captionEn": f"B5 vid {code}",
        },
    )
    if sv != 201:
        fails.append((code, "vinit", sv, bv))
        continue
    vev = bv["id"]
    sv2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{vev}/content",
        tok=techT,
        raw=vid,
        ct="application/octet-stream",
    )
    sv3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{vev}/complete",
        tok=techT,
        body={"captionEn": f"B5 vid {code}"},
    )
    if sv2 not in (200, 201) or sv3 != 200:
        fails.append((code, "vupload", sv2, sv3))
        continue
    abody = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": i + 1,
        "notesEn": "",
    }
    from decimal import Decimal as _D, ROUND_DOWN as _RD

    bands = [
        b
        for b in (it.get("measurementBands") or [])
        if b.get("resultCode") == "NO_ISSUE_OBSERVED"
    ]
    dec = 2
    for _f in it.get("issueFields") or []:
        if _f.get("fieldCode") == "MEASUREMENT" and isinstance(
            _f.get("decimalPlaces"), int
        ):
            dec = _f["decimalPlaces"]
    if bands or code in meas:
        if bands:
            _mid = (_D(str(bands[0]["minValue"])) + _D(str(bands[0]["maxValue"]))) / 2
            _step = _D("1." + "0" * dec) if dec > 0 else _D("1")
            v, u = float(_mid.quantize(_step, rounding=_RD)), bands[0]["unitCode"]
        else:
            v, u = meas[code]
        _idxs = list(it.get("multiPointIndexes") or [])
        _need = 2 if it.get("multiPoint") else 1
        while len(_idxs) < _need:
            _idxs.append(None)
        _meas = []
        for _vi in _idxs[:_need]:
            _m = {"fieldCode": "MEASUREMENT", "numericValue": v, "unitCode": u}
            if _vi:
                _m["valueIndex"] = _vi
            _meas.append(_m)
        abody["measurements"] = _meas
        abody["issueValues"] = [dict(_m) for _m in _meas]
    s4, b4 = call(
        "PUT", f"/api/v1/technician/jobs/{jid}/items/{code}", tok=techT, body=abody
    )
    if s4 == 200:
        ok += 1
    else:
        fails.append((code, "assess", s4, b4))
    if i % 10 == 9:
        print(f"{i + 1}/{len(items)} ok={ok} fails={len(fails)}", flush=True)
print(f"assess DONE ok={ok}/{len(items)} fails={len(fails)}", flush=True)
out["assessed"] = {
    "ok": ok,
    "total": len(items),
    "fails": [(f[0], f[1], f[2]) for f in fails[:6]],
}
assert not fails, fails[:3]

# 3. signature -> complete -> PENDING_REVIEW
sig_img = Image.new("RGB", (400, 200), "white")
px = sig_img.load()
for x in range(400):
    import math

    y = 100 + int(40 * math.sin(x / 25.0))
    px[x, y] = (0, 0, 0)
sp = os.path.join(tempfile.gettempdir(), "b5_sig.png")
sig_img.save(sp)
sigb = open(sp, "rb").read()
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{jid}/signature",
    tok=techT,
    body={
        "signerName": "QA Technician",
        "deviceId": "B5",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(sigb).decode(),
        "mime": "image/png",
    },
)
assert s == 200, (s, b)
print("signed", flush=True)
s, b = call("POST", f"/api/v1/technician/jobs/{jid}/complete", tok=techT, body={})
assert s == 200, (s, b)
print("completed ->", b.get("status"), flush=True)
out["completed"] = b.get("status")

# 4. workshop approve -> publish -> active link
s, job = call("GET", f"/api/v1/workshop/jobs/{jid}", tok=admT)
assert s == 200 and job["status"] == "PENDING_REVIEW", (s, job.get("status"))
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/approve",
    tok=admT,
    body={"reason": "B5 flow approve", "version": job["version"]},
)
assert s == 200, (s, b)
print("approved", flush=True)
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/publish",
    tok=admT,
    body={"pdfDownloadEnabled": False},
)
assert s == 200, (s, b)
print("published", flush=True)
link = None
for _ in range(12):
    time.sleep(5)
    s, link = call("GET", f"/api/v1/workshop/jobs/{jid}/public-link", tok=admT)
    if s == 200 and link and link.get("status") == "ACTIVE":
        break
    if s == 200 and (not link or link.get("status") != "ACTIVE"):
        s2, _ = call(
            "POST", f"/api/v1/workshop/jobs/{jid}/rotate-token", tok=admT, body={}
        )
        print("rotate ->", s2, flush=True)
assert s == 200 and link and link.get("status") == "ACTIVE", (s, link)
print("link ACTIVE", link.get("publicUrl"), flush=True)
out["link"] = link.get("publicUrl")

json.dump(
    {"jobId": jid, "reference": created.get("reference")},
    open(f"{EV}/flow_job.json", "w"),
)
json.dump(out, open(f"{EV}/flow.json", "w"), indent=2, default=str)
print("B5 FLOW DONE", jid, flush=True)
