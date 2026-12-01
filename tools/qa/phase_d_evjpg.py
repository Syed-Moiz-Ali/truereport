"""Bigger JPEG evidence."""

import json, hashlib, urllib.request, urllib.error
from PIL import Image

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None, raw=None, ct="application/json"):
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
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read()
            try:
                return resp.status, j.loads(b.decode() or "null")
            except:
                return resp.status, f"<{len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
img.save("/tmp/qa_ev.jpg", quality=85)
jpg = open("/tmp/qa_ev.jpg", "rb").read()
sha = hashlib.sha256(jpg).hexdigest()
print("jpg:", len(jpg), sha[:16])
init = {
    "type": "PHOTO",
    "mime": "image/jpeg",
    "bytes": len(jpg),
    "sha256": sha,
    "capturedAt": "2026-11-30T10:00:00Z",
    "captureSource": "CAMERA",
    "width": 1280,
    "height": 720,
    "captionEn": "QA engine oil photo",
}
job = fix["jobId"]
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/init",
    token=tok,
    body=init,
)
print("init:", s, json.dumps(b, default=str)[:300])
ev = b.get("id") if isinstance(b, dict) else None
open("docs/evidence/qa-2026-11-30/phase-d/api/requests/ev_init_jpg.json", "w").write(
    json.dumps(
        {"status": s, "request": {**init, "sha256": "***"}, "response": b},
        indent=2,
        default=str,
    )
)
