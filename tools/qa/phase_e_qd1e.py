"""Phase E QD-1e: exact-sha HTML evidence -> upload+complete -> serve headers."""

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
            return resp.status, resp.read(), dict(resp.headers)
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
        return s, b.decode("utf-8", "replace")[:400], h


def login(e, pw):
    s, b, h = jcall("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT = login(fix["techA1"]["email"], "QaTest#2026!")
job = json.load(open(EV + "/spoof_job.json"))["id"]
payload = (
    b"<html><body><script>document.title='PWNED-QD1'</script><h1>x</h1></body></html>"
)
init = {
    "type": "PHOTO",
    "mime": "image/jpeg",
    "bytes": len(payload),
    "sha256": hashlib.sha256(payload).hexdigest(),
    "capturedAt": "2026-11-30T10:00:00Z",
    "captureSource": "CAMERA",
    "width": 640,
    "height": 480,
    "captionEn": "qd1-exec",
}
s, b, h = jcall(
    "POST",
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/init",
    token=techT,
    body=init,
)
print("init:", s, flush=True)
ev = b["id"]
s2, rb, h2 = call(
    "PUT",
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{ev}/content",
    token=techT,
    raw=payload,
    ct="application/octet-stream",
)
s3, b3, h3 = jcall(
    "POST",
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{ev}/complete",
    token=techT,
    body={"captionEn": "qd1-exec"},
)
print("upload:", s2, "complete:", s3, json.dumps(b3, default=str)[:200], flush=True)
s4, cb, h4 = call(
    "GET",
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{ev}/content",
    token=techT,
)
info = {
    "status": s4,
    "contentType": h4.get("Content-Type"),
    "disposition": h4.get("Content-Disposition"),
    "nosniff": h4.get("X-Content-Type-Options"),
    "cache": h4.get("Cache-Control"),
    "bytesMatch": cb == payload,
    "bodyHead": cb[:60].decode("utf-8", "replace"),
}
print("serve:", json.dumps(info, indent=1), flush=True)
open(EV + "/security/qd1_serve.json", "w").write(json.dumps(info, indent=2))
open(EV + "/security/qd1_content_url.txt", "w").write(
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{ev}/content"
)
print("saved", flush=True)
