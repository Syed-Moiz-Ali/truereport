"""Phase E pre-checks: PUBLIC_BASE_URL, logins, job state."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None):
    url = BASE + path
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:500]


def login(email, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": email, "password": pw})
    return s, b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
for who in ["adminA", "techA1", "techB", "adminB"]:
    e = fix[who]["email"] if isinstance(fix[who], dict) else fix[who]
    pw = "QaTest#2026!"
    s, b = login(e, pw)
    print(
        who,
        s,
        ("requiresTwoFactor=" + str(b.get("requiresTwoFactor")))
        if isinstance(b, dict)
        else str(b)[:100],
    )
s, b = login("platform@truereport.test", "Truereport#Local123")
print(
    "platform",
    s,
    ("requiresTwoFactor=" + str(b.get("requiresTwoFactor")))
    if isinstance(b, dict)
    else str(b)[:100],
)
# job state
s, b = login(fix["adminA"]["email"], "QaTest#2026!")
tok = b.get("accessToken")
s2, j = call("GET", f"/api/v1/workshop/jobs/{fix['jobId']}", token=tok)
print("jobA status:", s2, (j.get("status") if isinstance(j, dict) else str(j)[:200]))
# try public-link creation to see host (record only)
s3, pl = call(
    "POST", f"/api/v1/workshop/jobs/{fix['jobId']}/public-link", token=tok, body={}
)
print(
    "public-link create:",
    s3,
    json.dumps(pl, default=str)[:400] if not isinstance(pl, str) else pl[:400],
)
# report GET
s4, rp = call("GET", f"/api/v1/workshop/jobs/{fix['jobId']}/report", token=tok)
print(
    "report GET:",
    s4,
    json.dumps(rp, default=str)[:400] if not isinstance(rp, str) else rp[:400],
)
import os

open(
    "docs/evidence/qa-2026-11-30/phase-e/api/requests/pre_public_base.json", "w"
).write(json.dumps({"publicLink": [s3, pl], "report": [s4, rp]}, indent=2, default=str))
print("saved pre_public_base.json")
