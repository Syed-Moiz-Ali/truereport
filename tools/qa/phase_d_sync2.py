"""Sync happy-path on fully-evidenced item + replay + conflict."""

import json, hashlib, subprocess, tempfile, urllib.request, urllib.error, os

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None):
    import json as j

    url = BASE + path
    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json", "Content-Type": "application/json"}
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=40) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:600]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
off = json.load(open(EV + "/offline_job2.json"))["id"]


def save(n, s, rb, rs):
    open(f"{EV}/api/requests/{n}.json", "w").write(
        json.dumps({"status": s, "request": rb, "response": rs}, indent=2, default=str)[
            :2500
        ]
    )


# unique video for ENG-OIL-01
vp = os.path.join(tempfile.gettempdir(), "off2_eng.mp4")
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
        "hue=h=77",
        "-pix_fmt",
        "yuv420p",
        "-t",
        "7",
        vp,
    ],
    check=True,
)
vid = open(vp, "rb").read()
sha = hashlib.sha256(vid).hexdigest()
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/init",
    token=tok,
    body={
        "type": "VIDEO",
        "mime": "video/mp4",
        "bytes": len(vid),
        "sha256": sha,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "durationMs": 7000,
        "captionEn": "QA eng vid",
    },
)
print("vid init:", s, json.dumps(b, default=str)[:150])
if s == 201:
    ev = b["id"]
    import urllib.request as u

    data = vid
    r = u.Request(
        BASE + f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/{ev}/content",
        data=data,
        headers={
            "Content-Type": "application/octet-stream",
            "Authorization": "Bearer " + tok,
        },
        method="PUT",
    )
    try:
        with u.urlopen(r, timeout=60) as resp:
            print("vid upload:", resp.status, resp.read()[:80])
    except urllib.error.HTTPError as e:
        print("vid upload:", e.code, e.read().decode()[:200])
    s, b = call(
        "POST",
        f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/{ev}/complete",
        token=tok,
        body={"captionEn": "QA eng vid"},
    )
    print("vid complete:", s)
# happy sync on ENG-OIL-01 (now photo+video complete)
m1 = {
    "idempotencyKey": "qa-sync-101",
    "itemCode": "ENG-OIL-01",
    "baseVersion": 0,
    "clientRevision": 201,
    "resultCode": "NO_ISSUE_OBSERVED",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 201, "mutations": [m1]},
)
save("sync_happy", s, m1, b)
print("sync happy:", s, json.dumps(b, default=str)[:500])
# replay
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 201, "mutations": [m1]},
)
save("sync_replay", s, m1, b)
print("sync replay:", s, json.dumps(b, default=str)[:300])
# stale: bump via PUT then sync old base
s, b = call(
    "PUT",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01",
    token=tok,
    body={"resultCode": "NO_ISSUE_OBSERVED", "baseVersion": 1, "clientRevision": 202},
)
print("bump:", s)
m3 = {
    "idempotencyKey": "qa-sync-103",
    "itemCode": "ENG-OIL-01",
    "baseVersion": 0,
    "clientRevision": 203,
    "resultCode": "DEFECT_FOUND",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 203, "mutations": [m3]},
)
save("sync_stale", s, m3, b)
print("sync stale:", s, json.dumps(b, default=str)[:600])
print("done")
