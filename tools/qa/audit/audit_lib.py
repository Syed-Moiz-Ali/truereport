import json, urllib.request, urllib.error, os, re, time

BASE = "http://127.0.0.1:8080"
PW = os.environ.get(
    "AUDIT_QA_PASSWORD", ""
)  # set locally; never commit credential values
ROOT = r"E:\syed_moiz_ali\bitlogix\truereport"
OUT = os.path.join(ROOT, "docs/qa/audit-2026-12")
EV = os.path.join(OUT, "evidence")


def evdir(wave):
    p = os.path.join(EV, wave)
    os.makedirs(p, exist_ok=True)
    return p


def save(wave_name, obj):
    p = os.path.join(EV, wave_name)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        json.dump(obj, f, indent=2, ensure_ascii=False, default=str)
    return p


def call(method, path, token=None, body=None, headers=None, timeout=60):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    if data:
        req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    if headers:
        for k, v in headers.items():
            req.add_header(k, v)
    t0 = time.time()
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            b = r.read()
            ms = round((time.time() - t0) * 1000)
            if not b:
                return r.status, None, ms
            try:
                return r.status, json.loads(b), ms
            except Exception:
                return r.status, b.decode("utf-8", "replace")[:2000], ms
    except urllib.error.HTTPError as e:
        b = e.read()
        ms = round((time.time() - t0) * 1000)
        try:
            return e.code, json.loads(b), ms
        except Exception:
            return e.code, b.decode("utf-8", "replace")[:2000], ms
    except Exception as e:
        return 0, str(e), round((time.time() - t0) * 1000)


TOKENS = {}


def login(email, pw=PW):
    s, j, _ = call("POST", "/api/v1/auth/login", body={"email": email, "password": pw})
    if s != 200:
        raise Exception(f"login {email} -> {s} {str(j)[:300]}")
    return j


def tok(role):
    if role not in TOKENS:
        emails = {
            "anon": None,
            "platform": "platform@truereport.test",
            "workshopA": "admin.a@truereport.test",
            "workshopB": "admin.b@truereport.test",
            "techA": "tech.a@truereport.test",
        }
        e = emails[role]
        TOKENS[role] = login(e)["accessToken"] if e else None
    return TOKENS[role]


def redact(obj):
    if isinstance(obj, dict):
        return {
            k: (
                "<redacted>"
                if k.lower() in ("accesstoken", "refreshtoken", "token", "password")
                and isinstance(v, str)
                and len(v) > 12
                else redact(v)
            )
            for k, v in obj.items()
        }
    if isinstance(obj, list):
        return [redact(x) for x in obj]
    return obj


def brief(j, n=400):
    s = json.dumps(j, default=str)[:n]
    return s
