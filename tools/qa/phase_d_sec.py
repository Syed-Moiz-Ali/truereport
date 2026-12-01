"""Spoof follow-through: upload html bytes, oversize bytes, xss caption read-back."""

import json, hashlib, urllib.request, urllib.error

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
                return resp.status, f"<{resp.headers.get_content_type()} {len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
off = json.load(open(EV + "/offline_job.json"))["id"]


def ev_init(code, mime, payload, cap):
    return call(
        "POST",
        f"/api/v1/technician/jobs/{off}/items/{code}/evidence/init",
        token=tok,
        body={
            "type": "PHOTO",
            "mime": mime,
            "bytes": len(payload),
            "sha256": hashlib.sha256(payload).hexdigest(),
            "capturedAt": "2026-11-30T10:00:00Z",
            "captureSource": "CAMERA",
            "width": 1280,
            "height": 720,
            "captionEn": cap,
        },
    )


# 1. html bytes declared as jpeg
html = b"<html><script>alert(1)</script></html>"
s, b = ev_init("ENG-OIL-01", "image/jpeg", html, "spoof-test")
eid = b.get("id") if isinstance(b, dict) else None
print("spoof init:", s, eid)
if eid:
    s2, b2 = call(
        "PUT",
        f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/{eid}/content",
        token=tok,
        raw=html,
        ct="application/octet-stream",
    )
    print("spoof upload:", s2, json.dumps(b2, default=str)[:300])
# 2. oversize actual bytes (11MB random)
big = b"x" * (11 * 1024 * 1024)
s, b = ev_init("BRK-PAD-01", "image/jpeg", big, "big-test")
eid2 = b.get("id") if isinstance(b, dict) else None
print("oversize init:", s, eid2)
if eid2:
    s2, b2 = call(
        "PUT",
        f"/api/v1/technician/jobs/{off}/items/BRK-PAD-01/evidence/{eid2}/content",
        token=tok,
        raw=big,
        ct="application/octet-stream",
    )
    print("oversize upload:", s2, json.dumps(b2, default=str)[:300])
# 3. xss caption read-back
s, b = ev_init("SUS-FRT-01", "image/jpeg", html, "<script>alert(1)</script>")
eid3 = b.get("id") if isinstance(b, dict) else None
print("xss init:", s, eid3)
if eid3:
    s2, b2 = call(
        "GET", f"/api/v1/technician/jobs/{off}/items/SUS-FRT-01/evidence", token=tok
    )
    print("xss readback:", s2, json.dumps(b2, default=str)[:400])
print("done sec")
