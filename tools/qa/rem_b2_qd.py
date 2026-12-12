"""Batch 2 live: QD-1 spoof matrix + QD-2 signature matrix."""

import json, urllib.request, urllib.error, hashlib, base64

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/remediation/batch2"
import os

os.makedirs(EV, exist_ok=True)


def call(m, p, body=None, tok=None, hdrs=None, raw=None, ct="application/json"):
    url = BASE + p
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    if hdrs:
        h.update(hdrs)
    r = urllib.request.Request(url, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            b = x.read()
            try:
                return x.status, json.loads(b.decode() or "null"), dict(x.headers)
            except Exception:
                return x.status, b, dict(x.headers)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b), dict(e.headers)
        except Exception:
            return e.code, b[:400], dict(e.headers)


def login(e, pw):
    s, b, h = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT = login(fix["techA1"]["email"], "QaTest#2026!")
job = json.load(open("docs/evidence/qa-2026-11-30/phase-e/spoof_job.json"))["id"]
out = {}
# QD-1: init + upload spoof variants
variants = {
    "html-as-jpeg": (
        "image/jpeg",
        b"<!--b2--><html><body><script>alert(1)</script></body></html>",
    ),
    "svg-as-jpeg": (
        "image/jpeg",
        b'<!--b2--><svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"/>',
    ),
    "png-as-jpeg": (
        "image/jpeg",
        bytes.fromhex("89504e470d0a1a0a") + b"B2PAD" + bytes(20),
    ),
}
from PIL import Image

img = Image.new("RGB", (640, 480), color=(9, 9, 9))
img.save("/tmp/real2.jpg", quality=85)
variants["valid-jpeg"] = ("image/jpeg", open("/tmp/real2.jpg", "rb").read())
for name, (mime, payload) in variants.items():
    init = {
        "type": "PHOTO",
        "mime": mime,
        "bytes": len(payload),
        "sha256": hashlib.sha256(payload).hexdigest(),
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 640,
        "height": 480,
        "captionEn": "qd1-" + name,
    }
    s, b, h = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/init",
        tok=techT,
        body=init,
    )
    if s != 201:
        out["QD-1-" + name] = {"init": s}
        print("QD-1", name, "init:", s, flush=True)
        continue
    ev = b["id"]
    s2, rb, h2 = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{ev}/content",
        tok=techT,
        raw=payload,
        ct="application/octet-stream",
    )
    code = rb.get("code") if isinstance(rb, dict) else rb
    out["QD-1-" + name] = {"init": s, "upload": s2, "code": code}
    print(
        "QD-1",
        name,
        "init:",
        s,
        "upload:",
        s2,
        code if isinstance(code, str) else "",
        flush=True,
    )
# QD-2 signature matrix
cases = {
    "empty": {
        "signerName": "QA",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": "",
        "mime": "image/png",
    },
    "one-char": {
        "signerName": "X",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(b"zzzz").decode(),
        "mime": "image/png",
    },
    "wrong-mime": {
        "signerName": "QA",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(b"abc").decode(),
        "mime": "text/plain",
    },
    "oversize": {
        "signerName": "QA",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(b"Z" * 2000000).decode(),
        "mime": "image/png",
    },
    "garbage-png": {
        "signerName": "QA Tester",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(os.urandom(5000)).decode(),
        "mime": "image/png",
    },
}
img2 = Image.new("RGB", (400, 150), color=(1, 2, 3))
img2.save("/tmp/sig2.png")
cases["valid"] = {
    "signerName": "QA Tester",
    "deviceId": "D1",
    "method": "DRAWN",
    "signatureBase64": base64.b64encode(open("/tmp/sig2.png", "rb").read()).decode(),
    "mime": "image/png",
}
for name, bd in cases.items():
    s, b, h = call(
        "POST", f"/api/v1/technician/jobs/{job}/signature", tok=techT, body=bd
    )
    code = b.get("code") if isinstance(b, dict) else None
    det = ""
    if isinstance(b, dict) and b.get("details"):
        det = str(b["details"])[:120]
    out["QD-2-" + name] = {"status": s, "code": code, "detail": det}
    print("QD-2", name, s, code, det[:80] if isinstance(det, str) else "", flush=True)
open(EV + "/qd_acceptance.json", "w").write(json.dumps(out, indent=1, default=str))
print("saved", flush=True)
