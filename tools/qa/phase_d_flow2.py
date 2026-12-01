"""Phase D full flow v2: reuse completed evidence, add 720p video where missing, assess."""

import json, os, hashlib, subprocess, tempfile, urllib.request, urllib.error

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
        with urllib.request.urlopen(r, timeout=40) as resp:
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
s, cl = call("GET", f"/api/v1/technician/jobs/{job}/checklist", token=techT)
items = cl["items"]
from PIL import Image


def make_jpg(i):
    img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
    img.putpixel((i % 1280, (i * 7) % 720), (200, (i * 13) % 256, (i * 29) % 256))
    p = f"/tmp/qae_{i}.jpg"
    img.save(p, quality=85)
    b = open(p, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


def make_mp4(i):
    vp = os.path.join(tempfile.gettempdir(), f"qae_vid_{i}.mp4")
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
            f"hue=h={i * 12}",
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


def ev_list(code):
    s, b = call(
        "GET", f"/api/v1/technician/jobs/{job}/items/{code}/evidence", token=techT
    )
    return b if isinstance(b, list) else []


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
ok = 0
fails = []
for i, it in enumerate(items):
    code = it["itemCode"]
    have = {
        ("PHOTO" if e.get("type") == "PHOTO" else e.get("type"))
        for e in ev_list(code)
        if e.get("status") == "COMPLETED"
    }
    need = []
    if "PHOTO" not in have:
        need.append("PHOTO")
    if "VIDEO" not in have:
        need.append("VIDEO")
    good = True
    for k, kind in enumerate(need):
        if kind == "PHOTO":
            blob, sha = make_jpg(1000 + i * 10 + k)
            mime = "image/jpeg"
            w, h, dur = 1280, 720, None
        else:
            blob, sha = make_mp4(i)
            mime = "video/mp4"
            w, h, dur = 1280, 720, 7000
        init = {
            "type": kind,
            "mime": mime,
            "bytes": len(blob),
            "sha256": sha,
            "capturedAt": "2026-11-30T10:00:00Z",
            "captureSource": "CAMERA",
            "width": w,
            "height": h,
            "captionEn": f"QA {code} {kind}",
        }
        if dur:
            init["durationMs"] = dur
        s1, b1 = call(
            "POST",
            f"/api/v1/technician/jobs/{job}/items/{code}/evidence/init",
            token=techT,
            body=init,
        )
        if s1 != 201:
            fails.append((code, "init-" + kind, s1, b1))
            good = False
            break
        ev = b1["id"]
        s2, b2 = call(
            "PUT",
            f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/content",
            token=techT,
            raw=blob,
            ct="application/octet-stream",
        )
        s3, b3 = call(
            "POST",
            f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/complete",
            token=techT,
            body={"captionEn": f"QA {code} {kind}"},
        )
        if not (s2 in (200, 201) and s3 == 200):
            fails.append((code, "upcomplete-" + kind, (s2, s3), (b2, b3)))
            good = False
            break
        if i == 0:
            print(code, kind, "ev ok", s1, s2, s3, flush=True)
    if not good:
        continue
    abody = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": i + 1,
        "notesEn": "",
    }
    if code in meas:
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
    if i < 2 or s4 != 200:
        open(f"{REQ}/assess2_{code}.json", "w").write(
            json.dumps({"assess": s4, "body": b4}, indent=2, default=str)[:1500]
        )
    if i % 10 == 9:
        print(f"{i + 1}/30 ok={ok} fails={len(fails)}", flush=True)
print(f"DONE ok={ok}/30 fails={len(fails)}")
for f in fails[:8]:
    print(f[0], f[1], f[2], str(f[3])[:220])
s, b = call("GET", f"/api/v1/technician/jobs/{job}/summary", token=techT)
open(f"{REQ}/summary2.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:2500]
)
print("summary:", s, json.dumps(b, default=str)[:600])
