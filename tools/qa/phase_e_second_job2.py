"""Phase E: add 7s videos + assess all items on second job -> signature -> complete."""

import json, os, hashlib, subprocess, tempfile, urllib.request, urllib.error, base64

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"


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
        with urllib.request.urlopen(r, timeout=60) as resp:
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
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT = login(fix["techA1"]["email"], "QaTest#2026!")
job = json.load(open(EV + "/second_job.json"))["id"]
s, cl = call("GET", f"/api/v1/technician/jobs/{job}/checklist", token=techT)
items = cl["items"]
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
    vp = os.path.join(tempfile.gettempdir(), f"qa_ev7_{i}.mp4")
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-f",
            "lavfi",
            "-i",
            "testsrc=duration=7:size=320x240:rate=10",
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
        "durationMs": 7000,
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
    s2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{vev}/content",
        token=techT,
        raw=vid,
        ct="application/octet-stream",
    )
    s3, b3 = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{vev}/complete",
        token=techT,
        body={"captionEn": f"QA-E vid {code}"},
    )
    if s3 != 200:
        fails.append((code, "vcomplete", s3, b3))
        continue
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
    if i % 5 == 4:
        print(f"{i + 1}/{len(items)} ok={ok} fails={len(fails)}", flush=True)
print(f"VID DONE ok={ok}/{len(items)} fails={len(fails)}", flush=True)
for f in fails[:8]:
    print(f[0], f[1], f[2], str(f[3])[:200])
from PIL import Image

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
print("signature:", s, flush=True)
s, b = call("POST", f"/api/v1/technician/jobs/{job}/complete", token=techT, body={})
print("complete:", s, json.dumps(b, default=str)[:300], flush=True)
open(EV + "/second_job.json", "w").write(
    json.dumps(
        {"id": job, "status": b.get("status") if isinstance(b, dict) else s}, indent=2
    )
)
