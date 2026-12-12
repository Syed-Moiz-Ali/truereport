"""Phase B §4: platform API checks. Harness only. No 2FA calls. No product change."""

import json, os, urllib.request, urllib.error, csv

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/phase-b/api/requests"
os.makedirs(EV, exist_ok=True)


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
    rec = {
        "method": method,
        "path": path,
        "status": status,
        "request": reqb,
        "response": resb,
    }
    s = json.dumps(rec, default=str)
    for tok in ("accessToken", "refreshToken", "password", "secret"):
        pass
    with open(f"{EV}/{name}.json", "w", encoding="utf-8") as f:
        json.dump(rec, f, indent=2, default=str)


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return (b.get("accessToken") if isinstance(b, dict) else None), s, b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
plat, s, bl = login("platform@truereport.test", "Truereport#Local123")
admT, _, _ = login(fix["adminA"]["email"], "QaTest#2026!")
techT, _, _ = login(fix["techA1"]["email"], "QaTest#2026!")
rows = []


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    save(f"{group}_{scenario}", method, path, s, kw.get("body"), b)
    ok = ""
    rows.append(
        {
            "group": group,
            "method": method,
            "path": path,
            "scenario": scenario,
            "status": s,
            "result": ok,
            "notes": json.dumps(b, default=str)[:180],
        }
    )
    print(f"{group}/{scenario}: {method} {path} -> {s}")
    return s, b


# AUTH no-2FA
s, b = t(
    "auth",
    "login_ok",
    "POST",
    "/api/v1/auth/login",
    body={"email": "platform@truereport.test", "password": "Truereport#Local123"},
)
print(
    "requiresTwoFactor:", (b.get("requiresTwoFactor") if isinstance(b, dict) else "N/A")
)
s, b = t("auth", "me", "GET", "/api/v1/auth/me", token=plat)
s, b = t(
    "auth",
    "refresh",
    "POST",
    "/api/v1/auth/refresh",
    body={"refreshToken": bl.get("refreshToken")},
)
s, b = t("auth", "me_401", "GET", "/api/v1/auth/me")
s, b = t(
    "auth",
    "change_pw_validation",
    "POST",
    "/api/v1/auth/change-password",
    token=plat,
    body={},
)
# PLATFORM
wsA = fix["workshopA"]
s, b = t("platform", "hierarchy", "GET", "/api/v1/platform/hierarchy", token=plat)
s, b = t(
    "platform",
    "workshop_hierarchy",
    "GET",
    f"/api/v1/platform/workshops/{wsA}/hierarchy",
    token=plat,
)
s, b = t("platform", "list_workshops", "GET", "/api/v1/platform/workshops", token=plat)
# create disposable workshop C
s, b = t(
    "platform",
    "create_workshop_C",
    "POST",
    "/api/v1/platform/workshops",
    token=plat,
    body={
        "name": "QA Workshop C",
        "branchName": "QA Bay C",
        "contactEmail": "qa.workshopC@truereport.test",
        "timezone": "Asia/Dubai",
    },
)
wsC = b.get("id") if isinstance(b, dict) else None
s, b = t(
    "platform",
    "update_workshop_C",
    "PUT",
    f"/api/v1/platform/workshops/{wsC}",
    token=plat,
    body={
        "name": "QA Workshop C Renamed",
        "contactEmail": "qa.workshopC@truereport.test",
    },
)
s, b = t(
    "platform",
    "create_user_C_admin",
    "POST",
    "/api/v1/platform/users",
    token=plat,
    body={
        "email": f"qa.adminC+{fix['timestamp']}@truereport.test",
        "displayName": "QA Admin C",
        "temporaryPassword": "QaTest#2026!",
        "role": "WORKSHOP_ADMIN",
        "workshopId": wsC,
    },
    headers={"Idempotency-Key": f"qa-b-adminC-{fix['timestamp']}"},
)
uC = (b.get("userId") or b.get("id")) if isinstance(b, dict) else None
s, b = t(
    "platform",
    "create_user_idem_replay",
    "POST",
    "/api/v1/platform/users",
    token=plat,
    body={
        "email": f"qa.adminC+{fix['timestamp']}@truereport.test",
        "displayName": "QA Admin C",
        "temporaryPassword": "QaTest#2026!",
        "role": "WORKSHOP_ADMIN",
        "workshopId": wsC,
    },
    headers={"Idempotency-Key": f"qa-b-adminC-{fix['timestamp']}"},
)
print(
    "user idem replay same id:",
    uC == ((b.get("userId") or b.get("id")) if isinstance(b, dict) else None),
)
s, b = t(
    "platform",
    "password_reset_C",
    "POST",
    f"/api/v1/platform/users/{uC}/password-reset",
    token=plat,
    headers={"Idempotency-Key": f"qa-b-pwreset-{fix['timestamp']}"},
)
s, b = t(
    "platform",
    "disable_reactivate_C",
    "POST",
    f"/api/v1/platform/users/{uC}/disable",
    token=plat,
)
s, b = t(
    "platform",
    "reactivate_C",
    "POST",
    f"/api/v1/platform/users/{uC}/reactivate",
    token=plat,
)
s, b = t(
    "platform",
    "transfer_C_to_A",
    "POST",
    f"/api/v1/platform/users/{uC}/transfer",
    token=plat,
    body={"workshopId": wsA},
)
s, b = t(
    "platform",
    "audit_events",
    "GET",
    "/api/v1/platform/audit-events",
    token=plat,
    query="?page=0&size=5",
)
s, b = t(
    "platform",
    "audit_export_csv",
    "GET",
    "/api/v1/platform/audit-events/export",
    token=plat,
    query="?format=csv",
)
s, b = t(
    "platform",
    "audit_export_json",
    "GET",
    "/api/v1/platform/audit-events/export",
    token=plat,
    query="?format=json",
)
s, b = t(
    "platform",
    "deactivate_C",
    "POST",
    f"/api/v1/platform/workshops/{wsC}/deactivate",
    token=plat,
)
s, b = t(
    "platform",
    "reactivate_C_ws",
    "POST",
    f"/api/v1/platform/workshops/{wsC}/reactivate",
    token=plat,
)
s, b = t(
    "platform",
    "validation_bad_workshop",
    "POST",
    "/api/v1/platform/workshops",
    token=plat,
    body={},
)
s, b = t(
    "platform",
    "validation_bad_uuid",
    "GET",
    "/api/v1/platform/workshops/not-a-uuid/hierarchy",
    token=plat,
)
# MASTER DATA (read-heavy; writes disposable QA- prefixed)
s, b = t(
    "master", "categories", "GET", "/api/v1/platform/master/categories", token=plat
)
s, b = t(
    "master",
    "items",
    "GET",
    "/api/v1/platform/master/items",
    token=plat,
    query="?page=0&size=5",
)
items = b.get("items") or b.get("content") if isinstance(b, dict) else None
itemId = items[0].get("id") if items else None
print("sample itemId:", itemId)
if itemId:
    s, b = t(
        "master",
        "item_detail",
        "GET",
        f"/api/v1/platform/master/items/{itemId}",
        token=plat,
    )
    vers = b.get("versions") if isinstance(b, dict) else None
    verId = (vers[0].get("versionId") or vers[0].get("id")) if vers else None
    s, b = t(
        "master",
        "item_versions",
        "GET",
        f"/api/v1/platform/master/items/{itemId}/versions",
        token=plat,
    )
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
s, b = t("master", "reasons", "GET", "/api/v1/platform/master/reasons", token=plat)
s, b = t("master", "equipment", "GET", "/api/v1/platform/master/equipment", token=plat)
s, b = t("master", "dropdowns", "GET", "/api/v1/platform/master/dropdowns", token=plat)
s, b = t(
    "master", "guide_images", "GET", "/api/v1/platform/master/guide-images", token=plat
)
s, b = t(
    "master", "option_sets", "GET", "/api/v1/platform/master/option-sets", token=plat
)
s, b = t(
    "master",
    "create_option_set_QA",
    "POST",
    "/api/v1/platform/master/option-sets",
    token=plat,
    body={
        "code": "QA-OPT-001",
        "name": "QA Disposable Set",
        "values": [{"code": "QA-V1", "label": "QA Value 1"}],
    },
)
osId = b.get("id") if isinstance(b, dict) else None
print("optionset:", s, osId, json.dumps(b, default=str)[:200])
s, b = t("master", "templates", "GET", "/api/v1/platform/master/templates", token=plat)
tpls = b if isinstance(b, list) else (b.get("items") if isinstance(b, dict) else None)
tplId = tpls[0].get("id") if tpls else None
print("sample template:", tplId)
if tplId:
    s, b = t(
        "master",
        "template_detail",
        "GET",
        f"/api/v1/platform/master/templates/{tplId}",
        token=plat,
    )
# DOCUMENTS / DASHBOARD / OVERVIEW
s, b = t("docs", "doc_types", "GET", "/api/v1/platform/document-types", token=plat)
s, b = t(
    "docs",
    "create_doc_QA",
    "POST",
    "/api/v1/platform/document-types",
    token=plat,
    body={"code": "QA-DOC-001", "name": "QA Disposable Doc"},
)
dId = b.get("id") if isinstance(b, dict) else None
print("doctype:", s, dId, json.dumps(b, default=str)[:200])
if dId:
    s, b = t(
        "docs",
        "update_doc_QA",
        "PUT",
        f"/api/v1/platform/document-types/{dId}",
        token=plat,
        body={"name": "QA Disposable Doc Renamed"},
    )
    s, b = t(
        "docs",
        "retire_doc_QA",
        "POST",
        f"/api/v1/platform/document-types/{dId}/retire",
        token=plat,
    )
s, b = t("docs", "dashboard", "GET", "/api/v1/platform/dashboard", token=plat)
s, b = t("docs", "overview", "GET", "/api/v1/platform/overview", token=plat)
# I18N
s, b = t("i18n", "plat_languages", "GET", "/api/v1/platform/i18n/languages", token=plat)
s, b = t(
    "i18n", "catalog", "GET", "/api/v1/platform/i18n/languages/catalog", token=plat
)
s, b = t("i18n", "coverage", "GET", "/api/v1/platform/i18n/coverage", token=plat)
s, b = t(
    "i18n",
    "content_review",
    "GET",
    "/api/v1/platform/i18n/content/review",
    token=plat,
    query="?page=0&size=5",
)
s, b = t(
    "i18n", "content_units", "GET", "/api/v1/platform/i18n/content/units", token=plat
)
s, b = t(
    "i18n",
    "content_coverage",
    "GET",
    "/api/v1/platform/i18n/content/coverage",
    token=plat,
)
s, b = t("i18n", "glossary", "GET", "/api/v1/platform/i18n/glossary", token=plat)
s, b = t("i18n", "me", "GET", "/api/v1/i18n/me", token=plat)
s, b = t(
    "i18n",
    "bundle_technician",
    "GET",
    "/api/v1/i18n/ui-messages/technician/bundle",
    token=plat,
)
# GOVERNANCE / SEED / REFERENCE
s, b = t("gov", "config_health", "GET", "/api/v1/platform/config-health", token=plat)
s, b = t("gov", "releases", "GET", "/api/v1/platform/releases", token=plat)
s, b = t(
    "gov",
    "seed_rerun_idempotent",
    "POST",
    "/api/v1/platform/seed/default-checklist",
    token=plat,
    body={},
)
print("seed rerun:", json.dumps(b, default=str)[:200])
s, b = t("ref", "statuses_read", "GET", "/api/v1/reference/statuses/JOB", token=plat)
s, b = t("ref", "enums_read", "GET", "/api/v1/reference/enums/FUEL_TYPE", token=plat)
# NEGATIVE AUTHZ
s, b = t(
    "neg", "workshop_admin_on_platform", "GET", "/api/v1/platform/overview", token=admT
)
s, b = t("neg", "tech_on_platform", "GET", "/api/v1/platform/overview", token=techT)
s, b = t("neg", "platform_on_workshop_jobs", "GET", "/api/v1/workshop/jobs", token=plat)
s, b = t("neg", "platform_on_tech_jobs", "GET", "/api/v1/technician/jobs", token=plat)
s, b = t(
    "neg",
    "notech_on_platform_master",
    "GET",
    "/api/v1/platform/master/items",
    token=techT,
)
# QA-A1 recheck: timestamps
s, b = t(
    "x", "qa_a1_timestamps", "GET", f"/api/v1/workshop/jobs/{fix['jobId']}", token=admT
)
with open(
    "docs/evidence/qa-2026-11-30/phase-b/api_platform_checks.csv",
    "w",
    newline="",
    encoding="utf-8",
) as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("api checks done:", len(rows))
