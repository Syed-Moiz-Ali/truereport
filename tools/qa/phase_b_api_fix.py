"""Phase B §4 retries with correct shapes + reference codes. Harness only."""

import json, os, urllib.request, urllib.error, csv

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/phase-b/api/requests"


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
        with urllib.request.urlopen(r, timeout=25) as resp:
            b = resp.read().decode("utf-8", "replace")
            try:
                jb = json.loads(b) if b.strip() else None
            except:
                jb = b[:400]
            return resp.status, jb
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b)
        except:
            jb = b[:600]
        return e.code, jb
    except Exception as e:
        return -1, str(e)[:300]


def save(name, method, path, status, reqb, resb):
    with open(f"{EV}/{name}.json", "w", encoding="utf-8") as f:
        json.dump(
            {
                "method": method,
                "path": path,
                "status": status,
                "request": reqb,
                "response": resb,
            },
            f,
            indent=2,
            default=str,
        )


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return b.get("accessToken") if isinstance(b, dict) else None


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
plat = login("platform@truereport.test", "Truereport#Local123")
rows = list(
    csv.DictReader(
        open(
            "docs/evidence/qa-2026-11-30/phase-b/api_platform_checks.csv",
            encoding="utf-8",
        )
    )
)


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    save(f"{group}_{scenario}", method, path, s, kw.get("body"), b)
    rows.append(
        {
            "group": group,
            "method": method,
            "path": path,
            "scenario": scenario,
            "status": str(s),
            "result": "",
            "notes": json.dumps(b, default=str)[:180],
        }
    )
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:220]}")
    return s, b


# find user C id from earlier evidence
uC = json.load(open(f"{EV}/platform_create_user_C_admin.json"))["response"]
uCid = uC.get("userId") or uC.get("id")
wsA = fix["workshopA"]
s, b = t(
    "platform",
    "password_reset_C_ok",
    "POST",
    f"/api/v1/platform/users/{uCid}/password-reset",
    token=plat,
    body={"newPassword": "QaTest#2026!Z"},
    headers={"Idempotency-Key": "qa-b-pwreset2"},
)
s, b = t(
    "platform",
    "disable_C_ok",
    "POST",
    f"/api/v1/platform/users/{uCid}/disable",
    token=plat,
    body={"reason": "QA disposable disable test"},
)
s, b = t(
    "platform",
    "reactivate_C_ok",
    "POST",
    f"/api/v1/platform/users/{uCid}/reactivate",
    token=plat,
    body={"reason": "QA disposable reactivate test"},
)
s, b = t(
    "platform",
    "transfer_C_ok",
    "POST",
    f"/api/v1/platform/users/{uCid}/transfer",
    token=plat,
    body={"workshopId": wsA, "reason": "QA transfer test"},
)
# master item detail + versions
s, b = t(
    "master",
    "items_list",
    "GET",
    "/api/v1/platform/master/items",
    token=plat,
    query="?page=0&size=5",
)
itemId = b[0]["id"] if isinstance(b, list) and b else None
print("itemId:", itemId)
s, b = t(
    "master",
    "item_detail",
    "GET",
    f"/api/v1/platform/master/items/{itemId}",
    token=plat,
)
s, b = t(
    "master",
    "item_versions",
    "GET",
    f"/api/v1/platform/master/items/{itemId}/versions",
    token=plat,
)
verId = None
if isinstance(b, list) and b:
    verId = b[0].get("versionId") or b[0].get("id")
print("verId:", verId)
if verId:
    for sub in ("config", "evidence-rules", "issue-fields", "measurement-bands"):
        s, b = t(
            "master",
            f"ver_{sub}",
            "GET",
            f"/api/v1/platform/master/items/{itemId}/versions/{verId}/{sub}",
            token=plat,
        )
s, b = t(
    "master",
    "item_metadata",
    "GET",
    f"/api/v1/platform/master/items/{itemId}/metadata",
    token=plat,
)
s, b = t(
    "master",
    "create_draft",
    "POST",
    f"/api/v1/platform/master/items/{itemId}/draft",
    token=plat,
    body={},
)
print("draft:", s)
s, b = t(
    "master",
    "create_option_set_QA2",
    "POST",
    "/api/v1/platform/master/option-sets",
    token=plat,
    body={"code": "QA-OPT-002", "name": "QA Disposable Set 2"},
)
osId = b.get("id") if isinstance(b, dict) else None
if osId:
    s, b = t(
        "master",
        "add_value_QA",
        "POST",
        f"/api/v1/platform/master/option-sets/{osId}/values",
        token=plat,
        body={"code": "QA-V1", "label": "QA Value 1"},
    )
    s, b = (
        t(
            "master",
            "retire_value_QA",
            "POST",
            f"/api/v1/platform/master/option-sets/{osId}/values/QA-V1/retire",
            token=plat,
            body={},
        )
        if s == 200
        else (None, None)
    )
    s, b = t(
        "master",
        "retire_set_QA",
        "POST",
        f"/api/v1/platform/master/option-sets/{osId}/retire",
        token=plat,
        body={},
    )
# content with lang
s, b = t(
    "i18n",
    "content_review_es",
    "GET",
    "/api/v1/platform/i18n/content/review",
    token=plat,
    query="?lang=es&page=0&size=5",
)
s, b = t(
    "i18n",
    "content_units_es",
    "GET",
    "/api/v1/platform/i18n/content/units",
    token=plat,
    query="?lang=es&page=0&size=5",
)
s, b = t(
    "i18n",
    "content_coverage_es",
    "GET",
    "/api/v1/platform/i18n/content/coverage",
    token=plat,
    query="?lang=es",
)
s, b = t(
    "i18n",
    "backlog_es",
    "GET",
    "/api/v1/platform/i18n/languages/es/backlog",
    token=plat,
)
s, b = t(
    "i18n",
    "readiness_es",
    "GET",
    "/api/v1/platform/i18n/languages/es/readiness",
    token=plat,
)
# reference: discover valid codes via migration
with open(
    "docs/evidence/qa-2026-11-30/phase-b/api_platform_checks.csv",
    "w",
    newline="",
    encoding="utf-8",
) as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("done, total rows:", len(rows))
