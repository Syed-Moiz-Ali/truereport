"""Phase E: create reject-path job + full technician flow -> PENDING_REVIEW."""

import json, os, hashlib, subprocess, tempfile, urllib.request, urllib.error, base64

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"


def call(
    method, path, token=None, body=None, headers=None, raw=None, ct="application/json"
):
    url = BASE + path
    data = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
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
                return resp.status, json.loads(b.decode() or "null")
            except Exception:
                return resp.status, f"<{len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:600]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "QA Reject",
    "customerPhone": "+971500000031",
    "vehicleVin": "1HGBH41JXMN109187",
    "vehicleMake": "Toyota",
    "vehicleModel": "Corolla",
    "vehicleYear": 2023,
    "vehiclePlate": "QA-REJ1",
    "odometerValue": 12000,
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
    token=admT,
    body=body,
    headers={"Idempotency-Key": "qa-e-reject1"},
)
print(
    "create:",
    s,
    (b.get("id"), b.get("status")) if isinstance(b, dict) else str(b)[:200],
    flush=True,
)
job = b["id"]
s, cl = call("GET", f"/api/v1/technician/jobs/{job}/checklist", token=techT)
items = cl["items"]
print("items:", len(items), flush=True)
from PIL import Image


def make_jpg(i):
    img = Image.new("RGB", (1280, 720), color=(79, 11, 107))
    img.putpixel(((i * 3) % 1280, (i * 11) % 720), (10, (i * 17) % 256, (i * 31) % 256))
    p = f"/tmp/qa_e_{i}.jpg"
    img.save(p, quality=85)
    bb = open(p, "rb").read()
    return bb, hashlib.sha256(bb).hexdigest()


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
multi = {"BRK-PAD-01": (8.0, "MM"), "TYRE-SET-01": (7.0, "MM")}
ok = 0
fails = []
for i, it in enumerate(items):
    code = it["itemCode"]
    jpg, sha = make_jpg(i)
    init = {
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": len(jpg),
        "sha256": sha,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": f"QA-E {code}",
    }
    s1, b1 = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/init",
        token=techT,
        body=init,
    )
    if s1 != 201:
        fails.append((code, "init", s1, b1))
        continue
    ev = b1["id"]
    s2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/content",
        token=techT,
        raw=jpg,
        ct="application/octet-stream",
    )
    s3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/complete",
        token=techT,
        body={"captionEn": f"QA-E {code}"},
    )
    vp = os.path.join(tempfile.gettempdir(), f"qa_evid_{i}.mp4")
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
            f"hue=h={i * 12 + 40}",
            "-pix_fmt",
            "yuv420p",
            vp,
        ],
        check=True,
    )
    vid = open(vp, "rb").read()
    vsha = hashlib.sha256(vid).hexdigest()
    vinit = {
        "type": "VIDEO",
        "mime": "video/mp4",
        "bytes": len(vid),
        "sha256": vsha,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 320,
        "height": 240,
        "durationMs": 1000,
        "captionEn": f"QA-E vid {code}",
    }
    sv, bv = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/init",
        token=techT,
        body=vinit,
    )
    if sv != 201:
        fails.append((code, "vinit", sv, bv))
        continue
    vev = bv["id"]
    call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{vev}/content",
        token=techT,
        raw=vid,
        ct="application/octet-stream",
    )
    call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{vev}/complete",
        token=techT,
        body={"captionEn": f"QA-E vid {code}"},
    )
    abody = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": i + 1,
        "notesEn": "",
    }
    if code in multi:
        v, u = multi[code]
        ms = [
            {
                "fieldCode": "MEASUREMENT",
                "valueIndex": idx,
                "numericValue": v,
                "unitCode": u,
            }
            for idx in ["FL", "FR", "RL", "RR"]
        ]
        abody["measurements"] = ms
        abody["issueValues"] = [dict(m) for m in ms]
    elif code in meas:
        v, u = meas[code]
        abody["measurements"] = [
            {"fieldCode": "MEASUREMENT", "numericValue": v, "unitCode": u}
        ]
        abody["issueValues"] = [
            {"fieldCode": "MEASUREMENT", "numericValue": v, "unitCode": u}
        ]
    s4, b4 = call(
        "PUT", f"/api/v1/technician/jobs/{job}/items/{code}", token=techT, body=abody
    )
    if s4 == 200:
        ok += 1
    else:
        fails.append((code, "assess", s4, b4))
    if i % 10 == 9:
        print(f"{i + 1}/{len(items)} ok={ok} fails={len(fails)}", flush=True)
print(f"FLOW DONE ok={ok}/{len(items)} fails={len(fails)}", flush=True)
for f in fails[:6]:
    print(f[0], f[1], f[2], str(f[3])[:200])
sig = (
    open("/tmp/qa_sig.png", "rb").read() if os.path.exists("/tmp/qa_sig.png") else None
)
if sig is None:
    img = Image.new("RGB", (400, 150), color=(255, 255, 255))
    img.save("/tmp/qa_sig.png")
    sig = open("/tmp/qa_sig.png", "rb").read()
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{job}/signature",
    token=techT,
    body={
        "signerName": "QA Reject Tech",
        "deviceId": "QA-DEVICE-E",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(sig).decode(),
        "mime": "image/png",
    },
)
print("signature:", s, json.dumps(b, default=str)[:200], flush=True)
s, b = call("POST", f"/api/v1/technician/jobs/{job}/complete", token=techT, body={})
print("complete:", s, json.dumps(b, default=str)[:300], flush=True)
open(EV + "/second_job.json", "w").write(
    json.dumps(
        {"id": job, "status": b.get("status") if isinstance(b, dict) else s}, indent=2
    )
)
open(REQ + "/second_job_flow.json", "w").write(
    json.dumps({"job": job, "ok": ok, "fails": str(fails[:6])}, indent=2, default=str)
)
print("saved second_job.json", flush=True)
