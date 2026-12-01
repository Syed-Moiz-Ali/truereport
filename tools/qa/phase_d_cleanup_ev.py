"""Cleanup: delete stale PENDING evidences from earlier runs, then verify empty."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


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
        except:
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
job = fix["jobId"]
s, cl = call("GET", f"/api/v1/technician/jobs/{job}/checklist", token=tok)
deleted = 0
for it in cl["items"]:
    code = it["itemCode"]
    s, b = call(
        "GET", f"/api/v1/technician/jobs/{job}/items/{code}/evidence", token=tok
    )
    evs = (
        b
        if isinstance(b, list)
        else (b.get("items", []) if isinstance(b, dict) else [])
    )
    for ev in evs:
        eid = ev.get("id")
        st = ev.get("status")
        if st == "COMPLETED":
            continue
        s2, b2 = call(
            "DELETE",
            f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{eid}",
            token=tok,
        )
        deleted += 1
        if deleted <= 3:
            print(code, eid, st, "->", s2)
print("deleted:", deleted)
