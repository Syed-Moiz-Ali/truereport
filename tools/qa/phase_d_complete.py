"""Summary -> blocked complete (no signature) -> signature -> complete -> PENDING_REVIEW."""

import json, base64, urllib.request, urllib.error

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
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read()
            try:
                return resp.status, j.loads(b.decode() or "null")
            except:
                return resp.status, f"<{len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:600]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
job = fix["jobId"]


def save(n, m, p, s, rb, rs):
    open(f"{EV}/api/requests/{n}.json", "w").write(
        json.dumps(
            {"method": m, "path": p, "status": s, "request": rb, "response": rs},
            indent=2,
            default=str,
        )[:3000]
    )


s, b = call("GET", f"/api/v1/technician/jobs/{job}/summary", token=tok)
save("summary_full", "GET", "summary", s, None, b)
print("summary:", s, json.dumps(b, default=str)[:400])
s, b = call("POST", f"/api/v1/technician/jobs/{job}/complete", token=tok, body={})
save("complete_no_sig", "POST", "complete", s, {}, b)
print("complete w/o signature:", s, json.dumps(b, default=str)[:300])
sig = open("/tmp/qa_sig.png", "rb").read()
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{job}/signature",
    token=tok,
    body={
        "signerName": "QA Technician",
        "signatureBase64": base64.b64encode(sig).decode(),
        "mime": "image/png",
    },
)
save("signature", "POST", "signature", s, {"signerName": "QA Technician"}, b)
print("signature:", s, json.dumps(b, default=str)[:300])
s, b = call("POST", f"/api/v1/technician/jobs/{job}/complete", token=tok, body={})
save("complete_ok", "POST", "complete", s, None, b)
print("complete:", s, json.dumps(b, default=str)[:500])
open(f"{EV}/pending_review_job.txt", "w").write(job if False else "")
import os

print("done")
