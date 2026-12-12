"""QA-E1 acceptance: unpublish then re-publish jobA to mint a fresh link on the new build."""

import json, urllib.request, urllib.error, time

BASE = "http://127.0.0.1:8090"


def call(m, p, body=None, tok=None, hdrs=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    if hdrs:
        h.update(hdrs)
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read().decode())
        except Exception:
            return e.code, e.read().decode()[:300]


import json as j

ct = "application/json"
fix = j.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
t = j.loads(
    urllib.request.urlopen(
        urllib.request.Request(
            BASE + "/api/v1/auth/login",
            data=j.dumps(
                {"email": fix["adminA"]["email"], "password": "QaTest#2026!"}
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    )
    .read()
    .decode()
).get("accessToken")
jobA = fix["jobId"]
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/unpublish",
    tok=t,
    body={"reason": "QA-E1 reissue"},
)
print("unpublish:", s, str(b)[:150], flush=True)
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/publish",
    tok=t,
    body={"pdfDownloadEnabled": True},
    hdrs={"Idempotency-Key": "rem-b1-pub2"},
)
print("publish:", s, flush=True)
pub = b if isinstance(b, dict) else {}
print("publicUrl:", pub.get("publicUrl"), flush=True)
open("docs/evidence/qa-2026-11-30/remediation/batch1/qa_e1_publish.json", "w").write(
    j.dumps({"status": s, "publicUrl": pub.get("publicUrl")}, indent=1)
)
# old revoked token still dead
s, b = call("GET", "/r/uyi1zEzXFgBBR5LsJOXQmyYaV1ouYXoOVec_pQ-Z364")
print("old token after re-publish:", s, flush=True)
