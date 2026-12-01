"""Retry 7 measurement items with in-band values."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None):
    import json as j

    url = BASE + path
    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except Exception:
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["adminA"]["email"] if False else fix["techA1"]["email"], "QaTest#2026!")
job = fix["jobId"]
meas = {
    "BRK-PAD-01": (8.0, "MM"),
    "ELE-BAT-01": (95, "PERCENT"),
    "ROA-STR-01": (700, "RPM"),
    "BRK-ROT-01": (30, "MM"),
    "BRK-HYD-01": (1.0, "PERCENT"),
    "INT-AC-01": (5, "DEG_C"),
    "TYRE-SET-01": (7, "MM"),
}
ok = 0
for code, vu in meas.items():
    v, u = vu
    m = {"fieldCode": "MEASUREMENT", "numericValue": v, "unitCode": u}
    body = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": 99,
        "notesEn": "",
        "measurements": [m],
        "issueValues": [dict(m)],
    }
    s, b = call(
        "PUT", "/api/v1/technician/jobs/" + job + "/items/" + code, token=tok, body=body
    )
    print(code, s, "OK" if s == 200 else json.dumps(b, default=str)[:250])
    open(EV + "/api/requests/assess2_" + code + ".json", "w").write('{"status":%d}' % s)
    if s == 200:
        ok += 1
print("ok:", ok)
s, b = call("GET", "/api/v1/technician/jobs/" + job + "/summary", token=tok)
print("summary:", s, json.dumps(b, default=str)[:800])
open(EV + "/api/requests/summary3.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:3000]
)
