"""Phase B §4 fix3: release lifecycle, reorder, translation approve, change-password, impact, doc-types reorder."""

import json, csv, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/phase-b"
REQ = EV + "/api/requests"


def call(m, p, token=None, body=None, headers=None, query=""):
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


def save(name, method, path, status, reqb, resb):
    open(f"{REQ}/{name}.json", "w", encoding="utf-8").write(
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
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    save(f"{group}_{scenario}", method, path, s, kw.get("body"), b)
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:200]}")
    return s, b


# release with entity shape
s, b = t(
    "gov",
    "template_detail_for_release",
    "GET",
    "/api/v1/platform/master/templates/01a22b6b-4212-7bb2-afd2-dcd6a7885c95",
    token=plat,
)
s, b = t(
    "gov",
    "create_release_tpl",
    "POST",
    "/api/v1/platform/releases",
    token=plat,
    body={
        "entityType": "TEMPLATE",
        "entityId": "01a22b6b-4212-7bb2-afd2-dcd6a7885c95",
        "versionId": fix["templateVersionId"],
        "notes": "QA disposable release",
    },
)
rid = b.get("id") if isinstance(b, dict) else None
if rid and s in (200, 201):
    for act in ("submit", "approve", "publish"):
        s, b = t(
            "gov",
            f"release_{act}",
            "POST",
            f"/api/v1/platform/releases/{rid}/{act}",
            token=plat,
            body={},
        )
    s, b = t(
        "gov",
        "release_deprecate",
        "POST",
        f"/api/v1/platform/releases/{rid}/deprecate",
        token=plat,
        body={"reason": "QA done"},
    )
else:
    print("release not created; checking required shape in openapi is already saved")
# impact + config-health entity
s, b = t(
    "gov",
    "impact_template",
    "GET",
    "/api/v1/platform/master/TEMPLATE/01a22b6b-4212-7bb2-afd2-dcd6a7885c95/impact",
    token=plat,
)
s, b = t(
    "gov",
    "config_health_template",
    "GET",
    "/api/v1/platform/config-health/TEMPLATE",
    token=plat,
)
# doc-types reorder
s, b = t("docs", "doctypes_list", "GET", "/api/v1/platform/document-types", token=plat)
ids = [d.get("id") for d in b] if isinstance(b, list) else []
print(
    "doctype ids:",
    [(d.get("code"), d.get("status")) for d in b][:8] if isinstance(b, list) else b,
)
if len(ids) >= 2:
    s, b = t(
        "docs",
        "reorder_doctypes",
        "PUT",
        "/api/v1/platform/document-types/reorder",
        token=plat,
        body={"orderedIds": ids},
    )
# translation approve disposable unit (QA-DOC-001 es name)
s, b = t(
    "i18n",
    "approve_QA_unit",
    "POST",
    "/api/v1/platform/i18n/content/DOCUMENT_TYPE/01a22b74-12e1-7958-98ad-1fa04f9fb034/name/review",
    token=plat,
    body={"lang": "es", "decision": "APPROVE"},
)
# change-password on disposable lifecycle tech
lc = "qa.lifecycle+" + fix["timestamp"] + "@truereport.test"
lcTok = login(lc, "QaTest#2026!")
s, b = t(
    "auth",
    "change_pw_disposable",
    "POST",
    "/api/v1/auth/change-password",
    token=lcTok,
    body={"currentPassword": "QaTest#2026!", "newPassword": "QaTest#2026!Z"},
)
print("change-pw:", s)
if s == 200:
    print("login with new:", login(lc, "QaTest#2026!Z") is not None)
# audit export row counts
s, b = call(
    "GET", "/api/v1/platform/audit-events/export", token=plat, query="?format=json"
)
open(REQ + "/platform_audit_export_json.json", "w").write(
    json.dumps(
        {"status": s, "count": (len(b) if isinstance(b, list) else "?")},
        indent=2,
        default=str,
    )[:500]
    + json.dumps(b, default=str)[:3000]
    if isinstance(b, (list, dict))
    else str(b)[:500]
)
print("audit export json:", s, "n=", (len(b) if isinstance(b, list) else "?"))
# create language with invalid code -> expect 422 (no junk data)
s, b = t(
    "i18n",
    "create_lang_invalid",
    "POST",
    "/api/v1/platform/i18n/languages",
    token=plat,
    body={"code": "xx-invalid!", "name": "QA Invalid"},
)
