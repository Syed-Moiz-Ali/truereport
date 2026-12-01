"""Phase E: review verify (correct fields) + QR with image Accept."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"


def call(
    method,
    path,
    token=None,
    body=None,
    headers=None,
    raw=None,
    ct="application/json",
    accept="application/json",
):
    url = BASE + path
    data = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": accept}
    if data is not None:
        h["Content-Type"] = ct
    if token:
        h["Authorization"] = "Bearer " + token
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            b = resp.read()
            return resp.status, b, dict(resp.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)


def login(e, pw):
    s, b, h = call(
        "POST",
        "/api/v1/auth/login",
        raw=json.dumps({"email": e, "password": pw}).encode(),
    )
    return json.loads(b.decode()).get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
jobA = fix["jobId"]
s, b, h = call("GET", f"/api/v1/workshop/jobs/{jobA}/review", token=admT)
rev = json.loads(b.decode())
print(
    "review:",
    s,
    "assessed:",
    rev.get("itemsAssessed"),
    "total:",
    rev.get("itemsTotal"),
    "score:",
    rev.get("scorePreview"),
    "grade:",
    rev.get("gradePreview"),
    "cap:",
    rev.get("safetyCapPreview"),
    "findings:",
    len(rev.get("findings", [])),
    "actions:",
    [
        a.get("action") if isinstance(a, dict) else a
        for a in rev.get("allowedActions", [])
    ],
    flush=True,
)
open(REQ + "/review_jobA_full.json", "w").write(
    json.dumps({"status": s, "response": rev}, indent=2, default=str)[:8000]
)
s, b, h = call(
    "GET", f"/api/v1/workshop/jobs/{jobA}/qr", token=admT, accept="image/png"
)
print(
    "qr:",
    s,
    h.get("Content-Type"),
    h.get("Cache-Control"),
    len(b) if isinstance(b, bytes) else b[:100],
    flush=True,
)
if s == 200:
    open(EV + "/qr/jobA.png", "wb").write(b)
    open(REQ + "/qr_get.json", "w").write(
        json.dumps(
            {
                "status": s,
                "bytes": len(b),
                "contentType": h.get("Content-Type"),
                "cache": h.get("Cache-Control"),
            }
        )
    )
print("done", flush=True)
