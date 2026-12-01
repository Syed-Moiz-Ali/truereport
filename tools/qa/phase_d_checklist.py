"""Inspect checklist shape for job A + evidence rules."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(method, path, token=None, body=None, query=""):
    url = BASE + path + query
    import json as j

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
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken"), b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok, bl = login(fix["techA1"]["email"], "QaTest#2026!")
print("2FA:", bl.get("requiresTwoFactor"))
s, b = call("GET", f"/api/v1/technician/jobs/{fix['jobId']}/checklist", token=tok)
print("checklist:", s)
open("/tmp/cl.json", "w").write(json.dumps(b, indent=1, default=str))
items = b.get("items") or b.get("categories", [])
print(type(b), list(b.keys()) if isinstance(b, dict) else len(b))
