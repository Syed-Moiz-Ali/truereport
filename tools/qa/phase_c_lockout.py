"""Lockout (10 bad pw) + user enumeration probe on disposable tech."""

import json, urllib.request, urllib.error, time

BASE = "http://127.0.0.1:8080"


def login(e, pw):
    import json as j

    d = j.dumps({"email": e, "password": pw}).encode()
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=d,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    t0 = time.time()
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, round(time.time() - t0, 2), resp.read().decode()[:200]
    except urllib.error.HTTPError as e:
        return e.code, round(time.time() - t0, 2), e.read().decode()[:200]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
em = "qa.staffC+" + fix["timestamp"] + "@truereport.test"
print("--- 10 bad passwords (existing user) ---")
for i in range(10):
    s, dt, b = login(em, "WrongPass#9999")
    print(f"bad {i + 1}: {s} {dt}s {b[:120]}")
print("--- unknown email ---")
s, dt, b = login("nobody+xyz@truereport.test", "WrongPass#9999")
print(f"unknown: {s} {dt}s {b[:200]}")
s2, dt2, b2 = login(em, "WrongPass#9999")
print(f"known11: {s2} {dt2}s {b2[:200]}")
# can the real account still log in?
s, dt, b = login(em, "QaTest#2026!")
print(f"valid login after: {s} {b[:100]}")
open("docs/evidence/qa-2026-11-30/phase-c/api/requests/sec_lockout.json", "w").write(
    json.dumps(
        {
            "unknown_email": [s, dt, b[:200]],
            "known_bad": [s2, dt2, b2[:200]],
            "valid_after": [s, b[:100]],
        },
        indent=2,
    )
)
