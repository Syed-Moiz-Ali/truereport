"""Batch 0 baseline: health, login, counts, build SHA."""

import json, urllib.request, urllib.error, subprocess

BASE = "http://127.0.0.1:8090"


def call(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=20) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


print("health:", call("GET", "/actuator/health"))
s, b = call(
    "POST",
    "/api/v1/auth/login",
    body={"email": "platform@truereport.test", "password": "Truereport#Local123"},
)
print(
    "platform login:",
    s,
    "requiresTwoFactor=",
    (b.get("requiresTwoFactor") if isinstance(b, dict) else None),
)
pt = b.get("accessToken") if isinstance(b, dict) else None
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
s, b = call(
    "POST",
    "/api/v1/auth/login",
    body={"email": fix["adminA"]["email"], "password": "QaTest#2026!"},
)
print("adminA login:", s)
at = b.get("accessToken") if isinstance(b, dict) else None
s, b = call("GET", "/api/v1/workshop/jobs/counts", tok=at)
print("counts:", s, json.dumps(b) if isinstance(b, dict) else b)
s, b = call("GET", "/api/v1/platform/overview", tok=pt)
print(
    "overview:",
    s,
    (
        "issues=%s healthy=%s"
        % (b.get("checklist", {}).get("issues"), b.get("checklist", {}).get("healthy"))
    )
    if isinstance(b, dict)
    else b,
)
print(
    "sha:",
    subprocess.run(
        ["git", "rev-parse", "--short", "HEAD"], capture_output=True, text=True, cwd="."
    ).stdout.strip(),
)
st = subprocess.run(
    ["git", "status", "--porcelain"], capture_output=True, text=True, cwd="."
).stdout
print("worktree dirty files:", len([l for l in st.splitlines() if l.strip()]))
print("flyway: V141 (per program brief; verify at Batch 1 code time)")
open("docs/evidence/qa-2026-11-30/remediation_tmp_baseline.json", "w").write(
    json.dumps({"ok": True}, indent=1)
)
