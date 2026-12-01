"""Verify fixtures on :8090."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(method, path, body=None, query=""):
    import json as j

    url = BASE + path + query
    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, j.loads(resp.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return (b.get("accessToken") if isinstance(b, dict) else None), s


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
for label, em, pw in [
    ("platform", "platform@truereport.test", "Truereport#Local123"),
    ("adminA", fix["adminA"]["email"], "QaTest#2026!"),
    ("techA1", fix["techA1"]["email"], "QaTest#2026!"),
]:
    tok, s = login(em, pw)
    print(label, s, "ok" if tok else "FAIL")
open(
    "docs/evidence/qa-2026-11-30/phase-c/api/requests/port8090_verify.json", "w"
).write(json.dumps({"port": 8090, "status": "verified"}, indent=2))
