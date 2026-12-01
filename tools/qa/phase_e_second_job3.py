"""Phase E: fix 5 measurement items on second job -> complete."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"


def call(method, path, token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT = login(fix["techA1"]["email"], "QaTest#2026!")
job = json.load(open(EV + "/second_job.json"))["id"]
meas = {
    "ELE-BAT-01": (95, "PERCENT"),
    "ROA-STR-01": (700, "RPM"),
    "BRK-ROT-01": (30, "MM"),
    "BRK-HYD-01": (1.0, "PERCENT"),
    "INT-AC-01": (5, "DEG_C"),
}
for code, (v, u) in meas.items():
    m = {"fieldCode": "MEASUREMENT", "numericValue": v, "unitCode": u}
    s, b = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/{code}",
        token=techT,
        body={
            "resultCode": "NO_ISSUE_OBSERVED",
            "baseVersion": 0,
            "clientRevision": 60,
            "notesEn": "",
            "measurements": [m],
            "issueValues": [dict(m)],
        },
    )
    print(code, s, flush=True)
s, b = call("POST", f"/api/v1/technician/jobs/{job}/complete", token=techT, body={})
print("complete:", s, json.dumps(b, default=str)[:300], flush=True)
open(EV + "/second_job.json", "w").write(
    json.dumps(
        {"id": job, "status": b.get("status") if isinstance(b, dict) else s}, indent=2
    )
)
open(EV + "/api/requests/second_job_complete.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:2000]
)
