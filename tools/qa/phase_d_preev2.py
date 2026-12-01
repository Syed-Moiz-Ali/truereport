"""Wipe OFF2 evidences (all statuses) for 3 items, then pre-evidence fresh."""

import json, hashlib, subprocess, tempfile, urllib.request, urllib.error, os

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None, raw=None, ct="application/json"):
    import json as j

    url = BASE + path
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
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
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
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
off = json.load(open(EV + "/offline_job2.json"))["id"]
CODES = ["ENG-OIL-01", "SUS-FRT-01", "BRK-HYD-01"]
for code in CODES:
    s, b = call(
        "GET", f"/api/v1/technician/jobs/{off}/items/{code}/evidence", token=tok
    )
    evs = b if isinstance(b, list) else []
    for ev in evs:
        s2, _ = call(
            "DELETE",
            f"/api/v1/technician/jobs/{off}/items/{code}/evidence/{ev['id']}",
            token=tok,
        )
    print(code, "wiped", len(evs), flush=True)
from PIL import Image


def mkjpg(i):
    img = Image.new("RGB", (1280, 720), color=(30 + i, 100, 140))
    img.putpixel((i % 128, (i * 7) % 720), (200, 100, 50))
    p = f"/tmp/off2_p_{i}.jpg"
    img.save(p, quality=85)
    b = open(p, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


def mkmp4(i):
    vp = os.path.join(tempfile.gettempdir(), f"off2_v_{i}.mp4")
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-f",
            "lavfi",
            "-i",
            "testsrc=duration=7:size=1280x720:rate=10",
            "-vf",
            f"hue=h={i * 40}",
            "-pix_fmt",
            "yuv420p",
            "-t",
            "7",
            vp,
        ],
        check=True,
    )
    b = open(vp, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


for i, code in enumerate(CODES):
    for kind, blob, sha, mime, w, h, dur in [
        ("PHOTO",) + mkjpg(i) + ("image/jpeg", 1280, 720, None),
        ("VIDEO",) + mkmp4(i) + ("video/mp4", 1280, 720, 7000),
    ]:
        init = {
            "type": kind,
            "mime": mime,
            "bytes": len(blob),
            "sha256": sha,
            "capturedAt": "2026-11-30T10:00:00Z",
            "captureSource": "CAMERA",
            "width": w,
            "height": h,
            "captionEn": f"QA off2 {code}",
        }
        if dur:
            init["durationMs"] = dur
        s, b = call(
            "POST",
            f"/api/v1/technician/jobs/{off}/items/{code}/evidence/init",
            token=tok,
            body=init,
        )
        ev = b["id"] if s == 201 else None
        print(code, kind, "init", s, flush=True)
        if not ev:
            continue
        s2, _ = call(
            "PUT",
            f"/api/v1/technician/jobs/{off}/items/{code}/evidence/{ev}/content",
            token=tok,
            raw=blob,
            ct="application/octet-stream",
        )
        s3, _ = call(
            "POST",
            f"/api/v1/technician/jobs/{off}/items/{code}/evidence/{ev}/complete",
            token=tok,
            body={"captionEn": f"QA off2 {code}"},
        )
        print(code, kind, "up/complete", s2, s3, flush=True)
print("preev done")
