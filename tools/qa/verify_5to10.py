"""Verify new 5-10s rule boundaries live."""

import json, hashlib, subprocess, tempfile, urllib.request, urllib.error, os

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None):
    import json as j

    data = j.dumps(body).encode()
    h = {"Accept": "application/json", "Content-Type": "application/json"}
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, resp.read().decode()[:400]
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:400]


def login(e, pw):
    import json as j
    import urllib.request as u
    import urllib.error as ue

    d = j.dumps({"email": e, "password": pw}).encode()
    r = u.Request(
        BASE + "/api/v1/auth/login",
        data=d,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with u.urlopen(r, timeout=20) as resp:
            return j.loads(resp.read().decode()).get("accessToken")
    except ue.HTTPError as e:
        print("login failed", e.code)
        return None


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
vp = os.path.join(tempfile.gettempdir(), "qa_v7.mp4")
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
        "-pix_fmt",
        "yuv420p",
        "-t",
        "7",
        vp,
    ],
    check=True,
)
vid = open(vp, "rb").read()
for ms, label in [
    (7000, "7s-in-window"),
    (4000, "4s-below"),
    (11000, "11s-above"),
    (5000, "5s-lower-edge"),
    (10000, "10s-upper-edge"),
]:
    init = {
        "type": "VIDEO",
        "mime": "video/mp4",
        "bytes": len(vid),
        "sha256": hashlib.sha256((vid + str(ms).encode())).hexdigest(),
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "durationMs": ms,
        "captionEn": "QA probe",
    }
    s, b = call(
        "POST",
        f"/api/v1/technician/jobs/{fix['jobId']}/items/ENG-OIL-01/evidence/init",
        token=tok,
        body=init,
    )
    print(label, "->", s, b[:160])
