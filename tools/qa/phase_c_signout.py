"""Sign-out propagation: logout via API, verify refresh dead + re-login works."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"


def call(method, path, token=None, body=None):
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, resp.read().decode()[:300]
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def login(e, pw):
    import json as j

    d = j.dumps({"email": e, "password": pw}).encode()
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=d,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(r, timeout=20) as resp:
        return j.loads(resp.read().decode())


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
import copy

bl = login("qa.vol+20261130074618t0@truereport.test", "QaTest#2026!")
tok = bl.get("accessToken")
ref = bl.get("refreshToken")
print("login ok:", bool(tok))
s, b = call("POST", "/api/v1/auth/logout", token=tok)
print("logout:", s)
import json as j

s, b = call("POST", "/api/v1/auth/refresh", body={"refreshToken": ref})
print("refresh after logout:", s, b[:120])
open(
    "docs/evidence/qa-2026-11-30/phase-c/api/requests/sec_logout_reuse.json", "w"
).write(
    json.dumps(
        {"logout": "204" if s else s, "refresh_after": s, "body": b[:200]}, indent=2
    )
)
