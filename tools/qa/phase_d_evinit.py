"""Init error detail."""

import json, hashlib, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None):
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json", "Content-Type": "application/json"}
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
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{fix['jobId']}/items/ENG-OIL-01/evidence/init",
    token=tok,
    body=init,
)
print(s)
print(b[:1500])
