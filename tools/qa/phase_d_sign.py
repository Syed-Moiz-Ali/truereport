"""Signature with deviceId/method + complete."""

import json, base64, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None):
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {
        "Accept": "application/json",
        "Content-Type": "application/json",
    }
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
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
job = fix["jobId"]
sig = open("/tmp/qa_sig.png", "rb").read()
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{job}/signature",
    token=tok,
    body={
        "signerName": "QA Technician",
        "deviceId": "QA-DEVICE-1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(sig).decode(),
        "mime": "image/png",
    },
)
print("signature:", s, json.dumps(b, default=str)[:400])
open(f"{EV}/api/requests/signature2.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:1500]
)
if s == 200:
    s, b = call("POST", f"/api/v1/technician/jobs/{job}/complete", token=tok, body={})
    print("complete:", s, json.dumps(b, default=str)[:600])
    open(f"{EV}/api/requests/complete2.json", "w").write(
        json.dumps({"status": s, "response": b}, indent=2, default=str)[:2500]
    )
    open(f"{EV}/pending_review_job.txt", "w").write(
        job
        if s == 200
        and isinstance(b, dict)
        and b.get("reviewStatus") == "PENDING_REVIEW"
        else "NOT-YET"
    )
