"""Check gate job status + allowed actions."""

import json, urllib.request


def login(e, pw):
    r = urllib.request.Request(
        "http://127.0.0.1:8090/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.load(urllib.request.urlopen(r, timeout=20))["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
t = login(fix["adminA"]["email"], "QaTest#2026!")
gate = json.load(open("docs/evidence/qa-2026-12-01/release-gate/gate_job.json"))
jid = gate["jobId"]
r = urllib.request.Request(
    "http://127.0.0.1:8090/api/v1/workshop/jobs/" + jid,
    headers={"Authorization": "Bearer " + t},
)
d = json.load(urllib.request.urlopen(r, timeout=20))
print("status:", d["status"], "| version:", d.get("version"))
print(
    "allowedActions:", json.dumps(d.get("allowedActions", "ABSENT"), default=str)[:500]
)
