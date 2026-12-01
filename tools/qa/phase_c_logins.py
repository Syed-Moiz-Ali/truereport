"""Phase C: verify fixture logins + requiresTwoFactor; capture tokens for harness."""

import json, urllib.request, urllib.error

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
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, j.loads(resp.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
for label, email, pw in [
    ("adminA", fix["adminA"]["email"], "QaTest#2026!"),
    ("adminB", fix["adminB"]["email"], "QaTest#2026!"),
    ("techA1", fix["techA1"]["email"], "QaTest#2026!"),
    ("platform", "x", "x"),
][:3]:
    s, b = login(email, pw)
    r2f = b.get("requiresTwoFactor") if isinstance(b, dict) else "N/A"
    role = (
        b.get("role") or b.get("user", {}).get("role") if isinstance(b, dict) else "N/A"
    )
    print(label, s, "requiresTwoFactor=", r2f, "role=", role)
    assert r2f is False, f"2FA CHALLENGE ACTIVE for {label}!"
print("no-2FA holds for workshop logins")
