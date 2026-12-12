"""Verify lifecycle change-password took effect; revert to keep fixture creds stable."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"


def login(e, p):
    import json as j

    d = j.dumps({"email": e, "password": p}).encode()
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=d,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = j.loads(resp.read().decode())
            return b.get("accessToken")
    except urllib.error.HTTPError as e:
        return f"HTTP {e.code}"


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
lc = "qa.lifecycle+" + fix["timestamp"] + "@truereport.test"
print("old pw:", login(lc, "QaTest#2026!"))
newtok = login(lc, "QaTest#2026!Z")
print(
    "new pw token:",
    bool(newtok)
    if isinstance(newtok, str) and not newtok.startswith("HTTP")
    else newtok,
)
# revert
if isinstance(newtok, str) and newtok.startswith("eyJ"):
    d = json.dumps(
        {"currentPassword": "QaTest#2026!Z", "newPassword": "QaTest#2026!"}
    ).encode()
    r = urllib.request.Request(
        BASE + "/api/v1/auth/change-password",
        data=d,
        headers={
            "Content-Type": "application/json",
            "Authorization": f"Bearer {newtok}",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            print("revert:", resp.status)
    except urllib.error.HTTPError as e:
        print("revert err:", e.code, e.read().decode()[:200])
print("final old-pw login:", bool(login(lc, "QaTest#2026!")))
