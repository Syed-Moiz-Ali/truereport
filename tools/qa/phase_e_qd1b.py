"""Phase E QD-1b: spoof content variants as image/jpeg; capture full validation detail."""

import json, urllib.request, urllib.error, hashlib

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
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read()
            return resp.status, b, dict(resp.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)


def jcall(method, path, token=None, body=None, headers=None):
    s, b, h = call(
        method,
        path,
        token,
        raw=json.dumps(body).encode() if body is not None else None,
        headers=headers,
    )
    try:
        return s, json.loads(b.decode()), h
    except Exception:
        return s, b.decode("utf-8", "replace")[:500], h


def login(e, pw):
    s, b, h = jcall("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT = login(fix["techA1"]["email"], "QaTest#2026!")
job = json.load(open(EV + "/spoof_job.json"))["id"]
s, cl, h = jcall("GET", f"/api/v1/technician/jobs/{job}/checklist", token=techT)
code = cl["items"][1]["itemCode"]
from PIL import Image

img = Image.new("RGB", (640, 480), color=(1, 2, 3))
img.save("/tmp/real.jpg", quality=85)
real = open("/tmp/real.jpg", "rb").read()
variants = {
    "html": b"<html><body><script>alert(1)</script></body></html>",
    "svg": b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"/>',
    "png_bytes": bytes.fromhex("89504e470d0a1a0a") * 20,
    "truncated_jpeg": real[:200],
    "valid_jpeg": real,
}
out = {}
for name, payload in variants.items():
    init = {
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": len(payload),
        "sha256": hashlib.sha256(payload).hexdigest(),
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 640,
        "height": 480,
        "captionEn": f"qd1-{name}",
    }
    s, b, h = jcall(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/init",
        token=techT,
        body=init,
    )
    out[name] = {"status": s, "response": b}
    print(name, s, json.dumps(b, default=str)[:350], flush=True)
open(EV + "/security/qd1_content_matrix.json", "w").write(
    json.dumps(out, indent=2, default=str)
)
print("saved qd1b", flush=True)
