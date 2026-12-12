"""Phase A part 3: 2FA lifecycle, lockout, JWT tamper, conventions. Harness only."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/api/phase-a"


def call(method, path, token=None, body=None, headers=None):
    url = BASE + path
    data = json.dumps(body).encode() if body is not None else None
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
            b = resp.read().decode("utf-8", "replace")
            try:
                jb = json.loads(b) if b else None
            except:
                jb = b[:500]
            return resp.status, jb
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b)
        except:
            jb = b[:800]
        return e.code, jb
    except Exception as e:
        return -1, str(e)[:300]


def save(name, method, path, s, reqb, resb):
    with open(f"{EV}/{method}__{name}.json", "w", encoding="utf-8") as f:
        json.dump(
            {
                "method": method,
                "path": path,
                "status": s,
                "request": reqb,
                "response": resb,
            },
            f,
            indent=2,
            default=str,
        )


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return (b.get("accessToken") if isinstance(b, dict) else None), s, b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admA, _s, _b = login(fix["adminA"]["email"], "QaTest#2026!")
# disposable 2FA account
em = f"qa.2fa+{fix['timestamp']}@truereport.test"
s, b = call(
    "POST",
    "/api/v1/workshop/technicians",
    token=admA,
    body={"email": em, "displayName": "2FA Tech", "initialPassword": "QaTest#2026!"},
    headers={"Idempotency-Key": "qa-2fa-1"},
)
save("2fa_create", "POST", "/api/v1/workshop/technicians", s, {"email": em}, b)
print("create 2fa acct:", s)
tok, sl, bl = login(em, "QaTest#2026!")
save("2fa_login", "POST", "/api/v1/auth/login", sl, {"email": em}, bl)
print("login:", sl)
s, b = call("POST", "/api/v1/auth/2fa/enroll", token=tok, body={})
save("2fa_enroll", "POST", "/api/v1/auth/2fa/enroll", s, {}, b)
print("enroll:", s, json.dumps(b, default=str)[:300])
secret = (
    (b.get("secret") or b.get("sharedSecret") or b.get("uri") or b)
    if isinstance(b, dict)
    else b
)
# try confirm with wrong code
s, b = call("POST", "/api/v1/auth/2fa/confirm", token=tok, body={"code": "000000"})
save("2fa_confirm_wrong", "POST", "/api/v1/auth/2fa/confirm", s, {"code": "***"}, b)
print("confirm wrong:", s, json.dumps(b, default=str)[:250])
# try verify without enrollment
s, b = call("POST", "/api/v1/auth/2fa/verify", body={"email": em, "code": "000000"})
save("2fa_verify_noenroll", "POST", "/api/v1/auth/2fa/verify", s, {"email": em}, b)
print("verify:", s, json.dumps(b, default=str)[:250])
# lockout: 6 bad passwords on disposable account
for i in range(6):
    s, b = call(
        "POST", "/api/v1/auth/login", body={"email": em, "password": "WrongPass#9999"}
    )
    print(f"bad login {i + 1}:", s, json.dumps(b, default=str)[:160])
    if i == 5:
        save("lockout_6th_bad", "POST", "/api/v1/auth/login", s, {"email": em}, b)
# tampered JWT
s, b = call("GET", "/api/v1/workshop/jobs", token=tok + "tampered")
save("jwt_tampered", "GET", "/api/v1/workshop/jobs", s, None, b)
print("tampered jwt:", s)
s, b = call(
    "GET", "/api/v1/workshop/jobs", token="eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ4In0.invalid"
)
save("jwt_malformed", "GET", "/api/v1/workshop/jobs", s, None, b)
print("malformed jwt:", s)
# conventions: check timestamps UTC ISO + no stack trace in 404 body
s, b = call(
    "GET", "/api/v1/workshop/jobs/00000000-0000-0000-0000-000000000000", token=admA
)
save("convention_404_shape", "GET", "/api/v1/workshop/jobs/zero-uuid", s, None, b)
txt = json.dumps(b, default=str)
print(
    "404 has stacktrace?",
    ("stackTrace" in txt or "at com." in txt or "Traceback" in txt),
)
print("404 keys:", list(b.keys()) if isinstance(b, dict) else type(b))
s, b = call(
    "GET",
    "/api/v1/platform/dashboard",
    token=login("platform@truereport.test", "Truereport#Local123")[0],
)
gen = b.get("generatedAt") if isinstance(b, dict) else None
print("dashboard generatedAt:", gen)
save(
    "convention_dashboard_ts",
    "GET",
    "/api/v1/platform/dashboard",
    s,
    None,
    {"generatedAt": gen},
)
