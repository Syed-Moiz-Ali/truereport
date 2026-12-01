"""Tech notifications, cross-tech assign, session reuse."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"


def call(method, path, token=None, body=None, headers=None, query=""):
    url = BASE + path + query
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return (b, b.get("accessToken") if isinstance(b, dict) else None)


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
bl, techT = login(fix["techA1"]["email"], "QaTest#2026!")
s, b = call("GET", "/api/v1/technician/jobs", token=techT, query="?page=0&size=3")
print("tech jobs:", s, (len(b.get("items", [])) if isinstance(b, dict) else b))
s, b = call(
    "POST", "/api/v1/auth/refresh", body={"refreshToken": bl.get("refreshToken")}
)
print("tech refresh:", s)
# assign tech from workshop B to job A -> expect 404/403
admA = login(fix["adminA"]["email"], "QaTest#2026!")[1]
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{fix['jobId']}/assign",
    token=admA,
    body={"technicianId": fix["techB"]["id"]},
)
print("assign B-tech to A-job:", s, json.dumps(b, default=str)[:200])
open(
    "docs/evidence/qa-2026-11-30/phase-c/api/requests/neg_assign_Btech.json", "w"
).write(json.dumps({"status": s, "response": b}, indent=2, default=str))
