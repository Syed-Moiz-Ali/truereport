"""Phase A: full OpenAPI auth/validation sweep. Harness only, no product change."""

import json, os, urllib.request, urllib.error, csv

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/api/phase-a"
os.makedirs(EV, exist_ok=True)
spec = json.load(open(os.path.join(os.environ["TEMP"], "openapi.json")))
paths = spec["paths"]


def call(method, path, token=None, body=None, headers=None, query=""):
    url = BASE + path + query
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
            return resp.status, (
                json.loads(b) if b.strip().startswith(("{", "[")) else b[:500]
            )
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b)
        except:
            jb = b[:800]
        return e.code, jb
    except Exception as e:
        return -1, str(e)[:300]


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    tok = b.get("accessToken") if isinstance(b, dict) else None
    return tok, b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
plat, _ = login("platform@truereport.test", "Truereport#Local123")
admA, _ = login(fix["adminA"]["email"], "QaTest#2026!")
admB, _ = login(fix["adminB"]["email"], "QaTest#2026!")
tech, _ = login(fix["techA1"]["email"], "QaTest#2026!")
print("tokens:", bool(plat), bool(admA), bool(admB), bool(tech))
# public/anon allowlist prefixes
ALLOW = [
    "/api/v1/auth/login",
    "/api/v1/auth/refresh",
    "/api/v1/auth/2fa",
    "/r/",
    "/report/",
    "/api/v1/delivery/webhooks",
    "/actuator",
    "/v3/api-docs",
    "/swagger",
]


def is_public(path):
    return any(
        path.startswith(a) or a in path
        for a in [
            "/api/v1/auth/login",
            "/api/v1/auth/refresh",
            "/api/v1/auth/2fa",
            "/api/v1/delivery/webhooks",
            "/actuator",
            "/v3/api-docs",
            "/swagger-ui",
        ]
    )


rows = []
for path, ops in sorted(paths.items()):
    for method, op in ops.items():
        m = method.upper()
        # substitute path params with fixtures
        p2 = path
        subs = {
            "workshopId": fix["workshopA"],
            "workshopA": fix["workshopA"],
            "id": fix["workshopA"],
            "jobId": fix.get("jobId"),
            "jobid": fix.get("jobId"),
            "{id}": fix.get("jobId"),
            "userId": fix["techA1"]["id"],
            "versionId": fix.get("templateVersionId"),
            "versionNo": "1",
            "token": "invalid-token-123",
            "provider": "test",
            "photoId": "00000000-0000-0000-0000-000000000000",
            "deliveryId": "00000000-0000-0000-0000-000000000000",
            "documentId": "00000000-0000-0000-0000-000000000000",
            "entityType": "test",
            "field": "test",
            "entityId": "00000000-0000-0000-0000-000000000000",
            "code": "TEST",
            "statusType": "test",
            "enumCode": "test",
            "setCode": "test",
            "key": "test",
            "domain": "test",
            "client": "technician",
            "locale": "en",
            "conflictId": "x",
            "itemCode": "x",
            "evidenceId": "x",
            "type": "test",
            "locale2": "en",
        }
        import re

        def repl(mo):
            name = mo.group(1)
            return subs.get(name, "00000000-0000-0000-0000-000000000000")

        pTest = re.sub(r"\{([^}]+)\}", repl, p2)
        # 1) unauthenticated
        s_unauth, b_unauth = call(m, pTest)
        # 2) wrong-role probes: pick token likely forbidden
        # platform endpoints -> tech token; workshop/technician endpoints -> plat token
        probe_tok = tech if path.startswith("/api/v1/platform") else plat
        # technician-only endpoints -> admin token as wrong role
        if path.startswith("/api/v1/technician"):
            probe_tok = admA
        s_role, b_role = call(
            m,
            pTest,
            token=probe_tok,
            body={} if m in ("POST", "PUT", "PATCH") else None,
            headers={"Idempotency-Key": "qa-sweep"} if m == "POST" else None,
        )

        # normalize body preview
        def prev(b):
            s = json.dumps(b, default=str) if not isinstance(b, str) else b
            return s[:220]

        exp_unauth = (
            "OPEN"
            if (
                is_public(path) or path.startswith("/r/") or path.startswith("/report/")
            )
            else 401
        )
        rows.append(
            {
                "path": path,
                "method": m,
                "operationId": op.get("operationId", ""),
                "unauth_status": s_unauth,
                "unauth_ok": (s_unauth == 401) if exp_unauth == 401 else "OPEN",
                "wrongrole_status": s_role,
                "wrongrole_preview": prev(b_role),
                "tested_path": pTest,
                "unauth_preview": prev(b_unauth),
            }
        )
print(f"ops swept: {len(rows)}")
with open(
    "docs/evidence/qa-2026-11-30/api/phase-a_matrix.csv",
    "w",
    newline="",
    encoding="utf-8",
) as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
# summary
from collections import Counter

c = Counter(r["unauth_status"] for r in rows)
print("unauth status distribution:", dict(c))
c2 = Counter(r["wrongrole_status"] for r in rows)
print("wrongrole status distribution:", dict(c2))
anoms = [r for r in rows if r["unauth_ok"] == False]
print("unauth anomalies (expected 401, got other):", len(anoms))
for r in anoms[:40]:
    print(r["method"], r["path"], r["unauth_status"], r["unauth_preview"][:120])
