"""Phase B §4 fix2: last-admin bypass via 2nd admin, option-set update/value, reference codes. Harness only."""

import json, urllib.request, urllib.error, csv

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
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:200]}")
    return s, b


uCid = json.load(open(f"{EV}/platform_create_user_C_admin.json"))["response"].get(
    "userId"
)
wsC = json.load(open(f"{EV}/platform_create_workshop_C.json"))["response"].get("id")
# second admin in C so C1 is no longer last admin
s, b = t(
    "platform",
    "create_user_C2_admin",
    "POST",
    "/api/v1/platform/users",
    token=plat,
    body={
        "email": f"qa.adminC2+{fix['timestamp']}@truereport.test",
        "displayName": "QA Admin C2",
        "temporaryPassword": "QaTest#2026!",
        "role": "WORKSHOP_ADMIN",
        "workshopId": wsC,
    },
    headers={"Idempotency-Key": f"qa-b-adminC2-{fix['timestamp']}"},
)
s, b = t(
    "platform",
    "disable_C1_ok",
    "POST",
    f"/api/v1/platform/users/{uCid}/disable",
    token=plat,
    body={"reason": "QA disposable disable test"},
)
s, b = t(
    "platform",
    "reactivate_C1_ok",
    "POST",
    f"/api/v1/platform/users/{uCid}/reactivate",
    token=plat,
    body={"reason": "QA disposable reactivate test"},
)
s, b = t(
    "platform",
    "transfer_C1_ok",
    "POST",
    f"/api/v1/platform/users/{uCid}/transfer",
    token=plat,
    body={"workshopId": fix["workshopA"], "reason": "QA transfer test"},
)
# option sets: update + value lifecycle on existing set
s, b = t(
    "master",
    "option_sets_list",
    "GET",
    "/api/v1/platform/master/option-sets",
    token=plat,
)
sets = b if isinstance(b, list) else []
openSet = next((x for x in sets if not x.get("codeLocked")), None)
print("editable set:", (openSet.get("code"), openSet.get("id")) if openSet else None)
if openSet:
    sid = openSet["id"]
    s, b = t(
        "master",
        "update_option_set",
        "PUT",
        f"/api/v1/platform/master/option-sets/{sid}",
        token=plat,
        body={"name": openSet.get("name"), "sortOrder": openSet.get("sortOrder", 0)},
    )
    s, v = t(
        "master",
        "add_value_QA",
        "POST",
        f"/api/v1/platform/master/option-sets/{sid}/values",
        token=plat,
        body={"code": "QA-V-001", "label": "QA Value 1"},
    )
    if s == 200:
        s, b = t(
            "master",
            "retire_value_QA",
            "POST",
            f"/api/v1/platform/master/option-sets/{sid}/values/QA-V-001/retire",
            token=plat,
            body={"reason": "QA test"},
        )
# reference valid codes
s, b = t("ref", "statuses_job", "GET", "/api/v1/reference/statuses/job", token=plat)
s, b = t("ref", "enums_role", "GET", "/api/v1/reference/enums/role", token=plat)
s, b = t(
    "ref", "transitions_job", "GET", "/api/v1/reference/transitions/job", token=plat
)
s, b = t(
    "ref",
    "create_status_QA",
    "POST",
    "/api/v1/reference/statuses/job",
    token=plat,
    body={"code": "QA-STATUS-1", "label": "QA Status 1"},
)
code = b.get("code") if isinstance(b, dict) else None
if code and s in (200, 201):
    s, b = t(
        "ref",
        "publish_status_QA",
        "POST",
        f"/api/v1/reference/statuses/job/{code}/publish",
        token=plat,
        body={},
    )
    s, b = t(
        "ref",
        "retire_status_QA",
        "POST",
        f"/api/v1/reference/statuses/job/{code}/retire",
        token=plat,
        body={"reason": "QA test"},
    )
# governance releases lifecycle (disposable)
s, b = t(
    "gov",
    "create_release",
    "POST",
    "/api/v1/platform/releases",
    token=plat,
    body={"title": "QA Release", "notes": "QA disposable"},
)
rid = b.get("id") if isinstance(b, dict) else None
print("release:", s, rid)
if rid:
    for act in ("submit", "approve", "publish"):
        s, b = t(
            "gov",
            f"release_{act}",
            "POST",
            f"/api/v1/platform/releases/{rid}/{act}",
            token=plat,
            body={},
        )
# deprecate after publish if published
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
