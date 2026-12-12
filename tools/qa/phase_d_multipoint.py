"""Multi-point measurements FL/FR/RL/RR."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None):
    import json as j

    data = j.dumps(body).encode()
    h = {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "Authorization": "Bearer " + token,
    }
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, resp.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:600]


def login(e, pw):
    import json as j, urllib.request as u

    d = j.dumps({"email": e, "password": pw}).encode()
    r = u.Request(
        BASE + "/api/v1/auth/login",
        data=d,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with u.urlopen(r, timeout=20) as resp:
        return j.loads(resp.read().decode()).get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
for code, v, u in [("BRK-PAD-01", 8.0, "MM"), ("TYRE-SET-01", 7.0, "MM")]:
    ms = [
        {
            "fieldCode": "MEASUREMENT",
            "valueIndex": idx,
            "numericValue": v,
            "unitCode": u,
        }
        for idx in ["FL", "FR", "RL", "RR"]
    ]
    body = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": 100,
        "notesEn": "",
        "measurements": ms,
        "issueValues": [dict(m) for m in ms],
    }
    s, b = call(
        "PUT",
        f"/api/v1/technician/jobs/{fix['jobId']}/items/{code}",
        token=tok,
        body=body,
    )
    print(code, s, b[:300])
open("x", "w") if False else None
