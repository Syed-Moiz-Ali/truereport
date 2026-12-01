"""Release gate A1 prep: drive a disposable job DRAFT -> PENDING_REVIEW and
hold it there for the headed reject E2E. Output: flow_job_gate.json
(test-only; disposable fixture; main fixtures untouched)."""

import base64, hashlib, json, os, subprocess, tempfile, time, urllib.request, urllib.error
import uuid as _uu

RUN_TAG = _uu.uuid4().hex  # per-run uniqueness: evidence sha dedupes globally

EV = "docs/evidence/qa-2026-12-01/release-gate"
os.makedirs(EV, exist_ok=True)
BASE = "http://127.0.0.1:8090"
QA_EMAIL = "qa.gate.reject@truereport.test"
out = {}


def call(m, p, body=None, tok=None, raw=None, ct="application/json", timeout=60):
    import random as _r

    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {
        "Accept": "application/json",
        "X-Request-Id": "gate-" + "%08x" % _r.getrandbits(32),
    }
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

vin = "1HGBH41JXB5GT7XD2"
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "Gate Reject",
    "customerPhone": "+971500000094",
    "customerEmail": QA_EMAIL,
    "vehicleVin": vin,
    "vehicleMake": "Toyota",
    "vehicleModel": "Yaris",
    "vehicleYear": 2022,
    "vehiclePlate": "GATE-RJ",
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

s, cl = call("GET", f"/api/v1/technician/jobs/{jid}/checklist", tok=techT)
assert s == 200, cl
items = cl["items"]
from PIL import Image
import random as _rs

RUN_SALT = _rs.randint(0, 359)


def make_jpg(i):
    img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
    img.putpixel(
        ((i * 13 + RUN_SALT) % 1280, (i * 7 + RUN_SALT) % 720),
        (200, (i * 13 + RUN_SALT) % 256, (i * 29 + RUN_SALT) % 256),
    )
    # run-unique marker pixels (uuid-derived): evidence sha dedupes globally
    tag = bytes.fromhex(RUN_TAG[:12])
    img.putpixel((0, 0), (tag[0], tag[1], tag[2]))
    img.putpixel((1279, 0), (tag[3], tag[4], tag[5]))
    img.putpixel((0, 719), (tag[5], tag[0], tag[1]))
    p = os.path.join(tempfile.gettempdir(), f"gate_ev_{i}.jpg")
    img.save(p, quality=85)
    b = open(p, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


ok, fails = 0, []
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
            "captionEn": f"Gate {code}",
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
        body={"captionEn": f"Gate {code}"},
    )
    if s2 not in (200, 201) or s3 != 200:
        fails.append((code, "pupload", s2, s3))
        continue
    vp = os.path.join(tempfile.gettempdir(), f"gate_vid_{i}.mp4")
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
            f"hue=h={(i * 37 + RUN_SALT) % 360},drawbox=x=10:y=10:w=48:h=48:color=0x{RUN_TAG[:6]}:t=fill",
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
            "captionEn": f"Gate vid {code}",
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
        body={"captionEn": f"Gate vid {code}"},
    )
    if sv2 not in (200, 201) or sv3 != 200:
        fails.append((code, "vupload", sv2, sv3))
        continue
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
    abody = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": i + 1,
        "notesEn": "",
    }
    if bands or code in ("BRK-PAD-01",):
        if bands:
            _mid = (_D(str(bands[0]["minValue"])) + _D(str(bands[0]["maxValue"]))) / 2
            _step = _D("1." + "0" * dec) if dec > 0 else _D("1")
            v, u = float(_mid.quantize(_step, rounding=_RD)), bands[0]["unitCode"]
        else:
            v, u = 32.0, "PSI"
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
assert not fails, fails[:3]

sig_img = Image.new("RGB", (400, 200), "white")
px = sig_img.load()
import math

for x in range(400):
    y = 100 + int(40 * math.sin(x / 25.0))
    px[x, y] = (0, 0, 0)
sp = os.path.join(tempfile.gettempdir(), "gate_sig.png")
sig_img.save(sp)
sigb = open(sp, "rb").read()
import base64

s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{jid}/signature",
    tok=techT,
    body={
        "signerName": "QA Technician",
        "deviceId": "GATE",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(sigb).decode(),
        "mime": "image/png",
    },
)
assert s == 200, (s, b)
s, b = call("POST", f"/api/v1/technician/jobs/{jid}/complete", tok=techT, body={})
assert s == 200 and b.get("status") == "PENDING_REVIEW", (s, b)
print("PENDING_REVIEW ready", flush=True)
json.dump(
    {"jobId": jid, "reference": created.get("reference")},
    open(f"{EV}/gate_job.json", "w"),
)
json.dump({"ok": ok, "total": len(items)}, open(f"{EV}/gate_flow.json", "w"))
print("GATE FLOW DONE", jid, flush=True)
