"""Who approved the gate job?"""

import json, urllib.request


def login(e, pw):
    r = urllib.request.Request(
        "http://127.0.0.1:8090/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.load(urllib.request.urlopen(r, timeout=20))["accessToken"]


gate = json.load(open("docs/evidence/qa-2026-12-01/release-gate/gate_job.json"))
jid = gate["jobId"]
t = login("platform@truereport.test", "Truereport#Local123")
r = urllib.request.Request(
    "http://127.0.0.1:8090/api/v1/platform/audit-events?search=" + jid,
    headers={"Authorization": "Bearer " + t},
)
d = json.load(urllib.request.urlopen(r, timeout=60))
items = d if isinstance(d, list) else d.get("items", [])
for e in items:
    print(
        e.get("occurredAt"),
        "|",
        e.get("action"),
        "|",
        e.get("actorRole"),
        "|",
        str(e.get("reason"))[:60],
    )
