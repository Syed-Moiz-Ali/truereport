"""VIDEO init error detail."""

import json, hashlib, subprocess, tempfile, urllib.request, urllib.error, os

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None):
    import json as j

    data = j.dumps(body).encode()
    h = {
        "Accept": "application/json",
        "Content-Type": "application/json",
    }
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, resp.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return json.loads(b).get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
vp = os.path.join(tempfile.gettempdir(), "qae_v0.mp4")
subprocess.run(
    [
        "ffmpeg",
        "-y",
        "-v",
        "error",
        "-f",
        "lavfi",
        "-i",
        "testsrc=duration=1:size=1280x720:rate=10",
        "-pix_fmt",
        "yuv420p",
        vp,
    ],
    check=True,
)
vid = open(vp, "rb").read()
print("mp4 bytes:", len(vid))
init = {
    "type": "VIDEO",
    "mime": "video/mp4",
    "bytes": len(vid),
    "sha256": hashlib.sha256(vid).hexdigest(),
    "capturedAt": "2026-11-30T10:00:00Z",
    "captureSource": "CAMERA",
    "width": 1280,
    "height": 720,
    "durationMs": 1000,
    "captionEn": "QA vid",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{fix['jobId']}/items/ENG-OIL-01/evidence/init",
    token=tok,
    body=init,
)
print(s)
print(b[:1200])
