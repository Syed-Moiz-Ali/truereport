"""Maker-checker: 2nd platform admin approves release; translation approve with lang param."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"
REQ = "docs/evidence/qa-2026-11-30/phase-b/api/requests"


def call(m, p, token=None, body=None, query="", headers=None):
    url = BASE + p + query
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, json.loads(b)
        except:
            return e.code, b[:400]


def save(name, method, path, status, reqb, resb):
    open(f"{REQ}/{name}.json", "w").write(
        json.dumps(
            {
                "method": method,
                "path": path,
                "status": status,
                "request": reqb,
                "response": resb,
            },
            indent=2,
            default=str,
        )
    )


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return b.get("accessToken") if isinstance(b, dict) else None


plat = login("platform@truereport.test", "Truereport#Local123")
rid = json.load(open(f"{REQ}/gov_create_release_tpl.json"))["response"]["id"]
print("release:", rid)
# try create 2nd platform admin (no workshop)
s, b = call(
    "POST",
    "/api/v1/platform/users",
    token=plat,
    body={
        "email": "qa.platform2@truereport.test",
        "displayName": "QA Platform 2",
        "temporaryPassword": "QaTest#2026!",
        "role": "PLATFORM_ADMIN",
    },
    headers={"Idempotency-Key": "qa-b-platform2"},
)
print("create platform2:", s, json.dumps(b, default=str)[:250])
save(
    "platform_create_platform2",
    "POST",
    "/api/v1/platform/users",
    s,
    {"email": "qa.platform2@truereport.test"},
    b,
)
if s == 200:
    p2 = login("qa.platform2@truereport.test", "QaTest#2026!")
    for act in ("approve", "publish", "deprecate"):
        body = {} if act != "deprecate" else {"reason": "QA done"}
        s, b = call(
            "POST", f"/api/v1/platform/releases/{rid}/{act}", token=p2, body=body
        )
        print(act, s, json.dumps(b, default=str)[:150])
        save(
            f"gov_release_{act}_p2",
            "POST",
            f"/api/v1/platform/releases/{rid}/{act}",
            s,
            body,
            b,
        )
# translation approve with lang query param
s, b = call(
    "POST",
    "/api/v1/platform/i18n/content/DOCUMENT_TYPE/01a22b74-12e1-7958-98ad-1fa04f9fb034/name/review",
    token=plat,
    body={"decision": "APPROVE"},
    query="?lang=es",
)
print("approve es:", s, json.dumps(b, default=str)[:250])
save(
    "i18n_approve_QA_unit2",
    "POST",
    "content review",
    s,
    {"lang": "es", "decision": "APPROVE"},
    b,
)
