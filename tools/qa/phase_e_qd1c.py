"""Phase E QD-1c: upload+complete HTML evidence, serve headers, browser execution test."""

import json, urllib.request, urllib.error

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
m = json.load(open(EV + "/security/qd1_content_matrix.json"))
# find html evidence id: re-list evidence for item
s, cl, h = jcall(
    "GET",
    f"/api/v1/technician/jobs/{json.load(open(EV + '/spoof_job.json'))['id']}/checklist",
    token=techT,
)
job = json.load(open(EV + "/spoof_job.json"))["id"]
s, ev, h = call(
    "GET", f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence", token=techT
)
evl = json.loads(ev.decode())
htmlrow = [
    e
    for e in evl
    if e.get("captionEn") == "qd1-html"
    or (e.get("mime") == "image/jpeg" and e.get("bytes") == 51)
]
print("ev rows:", len(evl), "htmlrow:", bool(htmlrow), flush=True)
evid = htmlrow[0]["id"] if htmlrow else evl[0]["id"]
payload = (
    b"<html><body><script>document.title='PWNED-QD1'</script><h1>x</h1></body></html>"
)
s2, rb, h2 = call(
    "PUT",
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{evid}/content",
    token=techT,
    raw=payload,
    ct="application/octet-stream",
)
s3, b3, h3 = jcall(
    "POST",
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{evid}/complete",
    token=techT,
    body={"captionEn": "qd1-html"},
)
print("upload:", s2, "complete:", s3, flush=True)
s4, cb, h4 = call(
    "GET",
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{evid}/content",
    token=techT,
)
info = {
    "status": s4,
    "contentType": h4.get("Content-Type"),
    "disposition": h4.get("Content-Disposition"),
    "nosniff": h4.get("X-Content-Type-Options"),
    "cache": h4.get("Cache-Control"),
    "bytesMatch": cb == payload,
}
print("serve:", json.dumps(info, indent=1), flush=True)
open(EV + "/security/qd1_serve.json", "w").write(json.dumps(info, indent=2))
open(EV + "/security/qd1_content_url.txt", "w").write(
    f"/api/v1/technician/jobs/{job}/items/SUS-FRT-01/evidence/{evid}/content"
)
print("saved", flush=True)
