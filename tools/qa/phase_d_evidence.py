"""Evidence probe on ENG-OIL-01: init->upload->complete->assess."""

import json, hashlib, urllib.request, urllib.error, datetime

BASE = "http://127.0.0.1:8090"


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
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read()
            try:
                return resp.status, j.loads(b.decode() or "null"), dict(resp.headers)
            except:
                return (
                    resp.status,
                    f"<{resp.headers.get_content_type()} {len(b)}b>",
                    dict(resp.headers),
                )
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, j.loads(b), {}
        except:
            return e.code, b[:500], {}


def login(e, pw):
    s, b, h = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
job = fix["jobId"]
png = open("/tmp/qa_evidence.png", "rb").read()
sha = hashlib.sha256(png).hexdigest()
init = {
    "type": "PHOTO",
    "mime": "image/png",
    "bytes": len(png),
    "sha256": sha,
    "capturedAt": "2026-11-30T10:00:00Z",
    "captureSource": "CAMERA",
    "width": 64,
    "height": 64,
    "captionEn": "QA engine oil photo",
}
s, b, h = call(
    "POST",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/init",
    token=tok,
    body=init,
)
print("init:", s, json.dumps(b, default=str)[:400])
ev = b.get("id") if isinstance(b, dict) else None
if ev:
    s, b, h = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/{ev}/content",
        token=tok,
        raw=png,
        ct="image/png",
    )
    print("upload:", s, json.dumps(b, default=str)[:300])
    s, b, h = call(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/{ev}/complete",
        token=tok,
        body={"captionEn": "QA engine oil photo"},
    )
    print("complete:", s, json.dumps(b, default=str)[:400])
    s, b, h = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01",
        token=tok,
        body={"resultCode": "NO_ISSUE_OBSERVED", "baseVersion": 0, "clientRevision": 1},
    )
    print("assess:", s, json.dumps(b, default=str)[:400])
    open(
        "docs/evidence/qa-2026-11-30/phase-d/api/requests/ev_lifecycle.json", "w"
    ).write(json.dumps({"evidenceId": ev}, indent=2))
