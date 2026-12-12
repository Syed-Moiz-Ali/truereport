"""Phase D full flow: evidence+assess all 30 items (NO_ISSUE), measurements where required."""

import json, os, hashlib, subprocess, tempfile, urllib.request, urllib.error, time

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"
REQ = EV + "/api/requests"
os.makedirs(REQ, exist_ok=True)


def call(
    method, path, token=None, body=None, headers=None, raw=None, ct="application/json"
):
    url = BASE + path
    import json as j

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
            return e.code, b[:600]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken"), b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT, bl = login(fix["techA1"]["email"], "QaTest#2026!")
job = fix["jobId"]
print("2FA:", bl.get("requiresTwoFactor"), "job:", job)
s, cl = call("GET", f"/api/v1/technician/jobs/{job}/checklist", token=techT)
items = cl["items"]
from PIL import Image


def make_jpg(i):
    img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
    img.putpixel((i % 1280, (i * 7) % 720), (200, (i * 13) % 256, (i * 29) % 256))
    p = f"/tmp/qa_ev_{i}.jpg"
    img.save(p, quality=85)
    b = open(p, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


meas_items = {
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
ok = 0
fails = []
versions = {}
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
        "captionEn": f"QA {code}",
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
    s2, b2 = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/content",
        token=techT,
        raw=jpg,
        ct="application/octet-stream",
    )
    if s2 not in (200, 201):
        fails.append((code, "upload", s2, b2))
        continue
    s3, b3 = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/complete",
        token=techT,
        body={"captionEn": f"QA {code}"},
    )
    if s3 != 200:
        fails.append((code, "complete", s3, b3))
        continue
    # video evidence (minVideos=1 per rules)
    import random as _r

    _r.seed(i)
    vp = os.path.join(tempfile.gettempdir(), f"qa_vid_{i}.mp4")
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
            f"hue=h={i * 12}",
            "-pix_fmt",
            "yuv420p",
            vp,
        ],
        check=True,
    )
    with open(vp, "rb") as fh:
        vid = fh.read()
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
        "captionEn": f"QA vid {code}",
    }
    sv, bv = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/init",
        token=techT,
        body=vinit,
    )
    if sv == 201:
        vev = bv["id"]
        sv2, _ = call(
            "PUT",
            f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{vev}/content",
            token=techT,
            raw=vid,
            ct="application/octet-stream",
        )
        sv3, _ = call(
            "POST",
            f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{vev}/complete",
            token=techT,
            body={"captionEn": f"QA vid {code}"},
        )
        if i < 2:
            print(code, "video:", sv, sv2, sv3, flush=True)
    else:
        fails.append((code, "vinit", sv, bv))
        continue
    abody = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": i + 1,
        "notesEn": "",
    }
    if code in meas_items:
        v, u = meas_items[code]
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
        if isinstance(b4, dict):
            versions[code] = b4.get("version", b4.get("baseVersion"))
    else:
        fails.append((code, "assess", s4, b4))
    if i < 2 or s4 != 200:
        open(f"{REQ}/assess_{code}.json", "w").write(
            json.dumps(
                {
                    "evidence_init": s1,
                    "upload": s2,
                    "complete": s3,
                    "assess": s4,
                    "assess_body": b4,
                },
                indent=2,
                default=str,
            )[:2000]
        )
    if i % 10 == 9:
        print(f"{i + 1}/30 ok={ok} fails={len(fails)}", flush=True)
print(f"DONE ok={ok}/30 fails={len(fails)}")
for f in fails[:6]:
    print(f[0], f[1], f[2], str(f[3])[:250])
open(f"{EV}/phase_d_versions.json", "w").write(json.dumps(versions, indent=2))
s, b = call("GET", f"/api/v1/technician/jobs/{job}/summary", token=techT)
open(f"{REQ}/summary_after_flow.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:3000]
)
print("summary:", s, json.dumps(b, default=str)[:500])
