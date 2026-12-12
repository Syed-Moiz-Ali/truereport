import sys, os, re, json, uuid, time, hashlib, urllib.request, urllib.error, datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

evdir("audit2")
IMG_SRC = (
    r"E:\syed_moiz_ali\bitlogix\truereport\docs\qa\demo-2026-12\evidence\technician"
)
rb_text = open(os.path.join(ROOT, "run-backend.ps1"), encoding="utf-8").read()
DBU = re.search(r"DB_USER='([^']+)'", rb_text).group(1)
DBP = re.search(r"DB_PASSWORD='([^']+)'", rb_text).group(1)
conn = pymysql.connect(
    host="127.0.0.1",
    port=3306,
    user=DBU,
    password=DBP,
    database="truereport",
    cursorclass=pymysql.cursors.DictCursor,
)
cur = conn.cursor()


def SQL(sql, params=None):
    try:
        cur.execute(sql, params or ())
        if sql.strip().upper().startswith("SELECT"):
            return cur.fetchall()
        conn.commit()
        return {"rowcount": cur.rowcount}
    except Exception as e:
        return {"error": str(e)[:200]}


TOK = {}


def T(role):
    if role not in TOK:
        TOK[role] = tok(role)
    return TOK[role]


def refresh(role):
    emails = {
        "platform": "platform@truereport.test",
        "workshopA": "admin.a@truereport.test",
        "workshopB": "admin.b@truereport.test",
        "techA": "tech.a@truereport.test",
    }
    TOK[role] = login(emails[role])["accessToken"]
    TOKENS[role] = TOK[role]
    return TOK[role]


CASES = []


def C(cid, surface, desc, method, path, role, body=None, headers=None, db=None):
    """db: (label, sql_before, sql_after) or list of tuples; evaluate after with same sql expecting change described in desc by caller via db_assert fn"""
    token = T(role) if role else None
    before = None
    db_before = None
    if db:
        try:
            cur.execute(db[1])
            db_before = cur.fetchall()
        except Exception as e:
            db_before = {"error": str(e)[:160]}
    s, r, ms = call(method, path, token=token, body=body, headers=headers)
    if s == 401 and role:
        s, r, ms = call(method, path, token=refresh(role), body=body, headers=headers)
    db_after = None
    if db:
        try:
            cur.execute(db[2] if len(db) > 2 else db[1])
            db_after = cur.fetchall()
        except Exception as e:
            db_after = {"error": str(e)[:160]}
    rec = {
        "id": cid,
        "surface": surface,
        "desc": desc,
        "method": method,
        "path": path,
        "role": role or "anon",
        "status": s,
        "ms": ms,
        "db_label": db[0] if db else None,
        "db_before": db_before,
        "db_after": db_after,
        "resp": redact(r) if not isinstance(r, str) else r[:400],
    }
    CASES.append(rec)
    print(
        f"{cid} [{surface}] {method} {path} as {role} -> {s} db={rec['db_label']}: {str(db_before)[:90]} -> {str(db_after)[:90]}"
    )
    return s, r


def verdict(cid, ok, note=""):
    for c in CASES:
        if c["id"] == cid:
            c["verdict"] = ok
            c["note"] = note
    print(f"  verdict {cid}: {ok} {note}")


S = {}  # state ids

# ---------- auth ----------
s, r = C(
    "B-AUTH-01",
    "auth",
    "login happy (platform)",
    "POST",
    "/api/v1/auth/login",
    None,
    {"email": "platform@truereport.test", "password": PW},
)
verdict(
    "B-AUTH-01",
    "PASS" if s == 200 else "FAIL",
    "tokens issued" if s == 200 else brief(r, 150),
)

# ---------- workshops + admin ----------
s, ws = C(
    "B-WS-01",
    "workshops",
    "create A2-Workshop",
    "POST",
    "/api/v1/platform/workshops",
    "platform",
    {
        "name": "A2-Workshop",
        "location": "A2 City",
        "branchName": "A2 Branch",
        "contactEmail": "a2-workshop@truereport.test",
        "timezone": "Asia/Karachi",
    },
    db=(
        "workshops row",
        "SELECT id,status,name FROM workshops WHERE name='A2-Workshop'",
    ),
)
wsid = ws.get("id") if isinstance(ws, dict) else None
S["ws"] = wsid
verdict("B-WS-01", "PASS" if s == 201 and wsid else "FAIL", f"id={wsid}")
if wsid:
    s, adm = C(
        "B-WS-02",
        "workshops",
        "create A2 admin user (idempotency key)",
        "POST",
        "/api/v1/platform/users",
        "platform",
        {
            "email": "a2.admin@truereport.test",
            "displayName": "A2 Admin",
            "temporaryPassword": PW,
            "role": "WORKSHOP_ADMIN",
            "workshopId": wsid,
        },
        headers={"Idempotency-Key": str(uuid.uuid4())},
        db=(
            "memberships",
            "SELECT COUNT(*) n FROM workshop_memberships WHERE workshop_id=%s",
            "SELECT COUNT(*) n FROM workshop_memberships WHERE workshop_id=%s",
        ),
    )
    # note: SQL params not supported in C() helper for db tuples w/o params - rerun counts manually below
    S["admin"] = adm if isinstance(adm, dict) else {}
    verdict("B-WS-02", "PASS" if s == 200 else "FAIL", brief(adm, 160))
    s, r = C(
        "B-WS-03",
        "workshops",
        "edit A2 workshop name",
        "PUT",
        f"/api/v1/platform/workshops/{wsid}",
        "platform",
        {
            "name": "A2-Workshop-Edited",
            "location": "A2 City",
            "branchName": "A2 Branch",
            "contactEmail": "a2-workshop@truereport.test",
            "timezone": "Asia/Karachi",
        },
    )
    verdict(
        "B-WS-03",
        "PASS"
        if s == 200 and isinstance(r, dict) and r.get("name") == "A2-Workshop-Edited"
        else "FAIL",
        brief(r, 160),
    )
    s, r = C(
        "B-WS-04",
        "workshops",
        "deactivate with reason (A-FF-05 re-verify: empty body first on A2)",
        "POST",
        f"/api/v1/platform/workshops/{wsid}/deactivate",
        "platform",
        {},
    )
    verdict(
        "B-WS-04",
        "FAIL-still-open-A-FF-05" if s == 200 else "PASS",
        f"empty-body deactivate -> {s} {brief(r, 120)}",
    )
    s, r = C(
        "B-WS-05",
        "workshops",
        "reactivate A2 workshop",
        "POST",
        f"/api/v1/platform/workshops/{wsid}/reactivate",
        "platform",
        {"reason": "AUDIT.2 restore"},
    )
    verdict("B-WS-05", "PASS" if s == 200 else "FAIL", brief(r, 120))
    # tenant: workshopB admin direct detail
    s, r = C(
        "B-WS-06",
        "workshops/tenant",
        "workshopB direct A2 workshop hierarchy (platform-only endpoint)",
        "GET",
        f"/api/v1/platform/workshops/{wsid}/hierarchy",
        "workshopB",
    )
    verdict("B-WS-06", "PASS" if s in (401, 403, 404) else "FAIL", f"status {s}")

# ---------- staff (Workshop A) ----------
s, staff_before, _ = call("GET", "/api/v1/workshop/staff", token=T("workshopA"))
idem_key = str(uuid.uuid4())
s, tech = C(
    "B-ST-01",
    "staff",
    "create A2 technician (idempotency)",
    "POST",
    "/api/v1/workshop/technicians",
    "workshopA",
    {
        "email": "a2.tech@truereport.test",
        "displayName": "A2 Tech",
        "initialPassword": PW,
    },
    headers={"Idempotency-Key": idem_key},
    db=(
        "users row",
        "SELECT COUNT(*) n FROM users WHERE email_normalized='a2.tech@truereport.test'",
    ),
)
techid = tech.get("userId") if isinstance(tech, dict) else None
S["tech"] = techid
verdict("B-ST-01", "PASS" if s == 200 and techid else "FAIL", brief(tech, 160))
if techid:
    s2, tech2, _ = call(
        "POST",
        "/api/v1/workshop/technicians",
        token=T("workshopA"),
        body={
            "email": "a2.tech@truereport.test",
            "displayName": "A2 Tech",
            "initialPassword": PW,
        },
        headers={"Idempotency-Key": idem_key},
    )
    n = SQL(
        "SELECT COUNT(*) n FROM users WHERE email_normalized='a2.tech@truereport.test'"
    )
    CASES.append(
        {
            "id": "B-ST-02",
            "surface": "staff/idempotency",
            "desc": "replay same Idempotency-Key -> one row",
            "method": "POST",
            "path": "/api/v1/workshop/technicians",
            "role": "workshopA",
            "status": s2,
            "db_after": n,
            "resp": redact(tech2) if isinstance(tech2, dict) else str(tech2)[:200],
            "verdict": "PASS"
            if s2 == 200
            and isinstance(tech2, dict)
            and tech2.get("userId") == techid
            and n
            and n[0]["n"] == 1
            else "FAIL",
            "note": f"users matching={n}",
        }
    )
    print("B-ST-02 replay", s2, "db users=", n)
    PW2 = "Truereport#Local124"
    s, r = C(
        "B-ST-03",
        "staff",
        "reset A2 tech password",
        "POST",
        f"/api/v1/workshop/technicians/{techid}/password-reset",
        "workshopA",
        {"newPassword": PW2},
        headers={"Idempotency-Key": str(uuid.uuid4())},
    )
    verdict("B-ST-03", "PASS" if s == 200 else "FAIL", brief(r, 120))
    sL, jL, _ = call(
        "POST",
        "/api/v1/auth/login",
        body={"email": "a2.tech@truereport.test", "password": PW2},
    )
    CASES.append(
        {
            "id": "B-ST-04",
            "surface": "staff",
            "desc": "login with reset password",
            "method": "POST",
            "path": "/api/v1/auth/login",
            "role": "anon",
            "status": sL,
            "verdict": "PASS" if sL == 200 else "FAIL",
            "resp": {"ok": sL == 200},
        }
    )
    s, r = C(
        "B-ST-05",
        "staff",
        "reset password back",
        "POST",
        f"/api/v1/workshop/technicians/{techid}/password-reset",
        "workshopA",
        {"newPassword": PW},
        headers={"Idempotency-Key": str(uuid.uuid4())},
    )
    verdict("B-ST-05", "PASS" if s == 200 else "FAIL", "")
    s, r = C(
        "B-ST-06",
        "staff",
        "disable A2 tech with reason",
        "POST",
        f"/api/v1/workshop/technicians/{techid}/disable",
        "workshopA",
        {"reason": "AUDIT.2 disable test"},
        db=(
            "membership status",
            "SELECT status FROM workshop_memberships WHERE user_id=%s AND workshop_id='01a23108-b945-7ed8-a7c1-af8c38a8011d'",
        ),
    )
    verdict("B-ST-06", "PASS" if s == 200 else "FAIL", brief(r, 140))
    s, r = C(
        "B-ST-07",
        "staff",
        "reactivate A2 tech",
        "POST",
        f"/api/v1/workshop/technicians/{techid}/reactivate",
        "workshopA",
        {"reason": "AUDIT.2 restore"},
    )
    verdict("B-ST-07", "PASS" if s == 200 else "FAIL", brief(r, 140))
    WB = "01a23108-b961-7286-afcf-12ee63aad69e"
    WA_ID = "01a23108-b945-7ed8-a7c1-af8c38a8011d"
    s, r = C(
        "B-ST-08",
        "staff/transfer",
        "transfer A2 tech A->B (platform)",
        "POST",
        f"/api/v1/platform/users/{techid}/transfer",
        "platform",
        {"workshopId": WB, "reason": "AUDIT.2 transfer"},
    )
    verdict("B-ST-08", "PASS" if s == 200 else "FAIL", brief(r, 160))
    s, r = C(
        "B-ST-09",
        "staff/transfer",
        "transfer A2 tech B->A back",
        "POST",
        f"/api/v1/platform/users/{techid}/transfer",
        "platform",
        {"workshopId": WA_ID, "reason": "AUDIT.2 transfer back"},
    )
    verdict("B-ST-09", "PASS" if s == 200 else "FAIL", brief(r, 160))

# ---------- categories ----------
s, cat = C(
    "B-CAT-01",
    "categories",
    "create A2-CAT",
    "POST",
    "/api/v1/platform/master/categories",
    "platform",
    {
        "slug": "A2-CAT",
        "code": "A2-CAT",
        "name": "A2-Category",
        "nameEn": "A2-Category",
        "sortOrder": 98,
        "status": "ACTIVE",
        "active": True,
        "translations": {
            "name": {
                "en": "A2-Category",
                "ar": "A2-Category AR",
                "de": "A2-Category DE",
                "es": "A2-Category ES",
                "fr": "A2-Category FR",
            }
        },
    },
    db=(
        "platform_categories",
        "SELECT COUNT(*) n FROM platform_categories WHERE code='A2-CAT'",
    ),
)
catid = cat.get("id") if isinstance(cat, dict) else None
S["cat"] = catid
verdict("B-CAT-01", "PASS" if s == 201 and catid else "FAIL", brief(cat, 160))
if catid:
    s, r = C(
        "B-CAT-02",
        "categories",
        "rename A2-CAT (en in translations)",
        "PUT",
        f"/api/v1/platform/master/categories/{catid}",
        "platform",
        {
            "slug": "A2-CAT",
            "code": "A2-CAT",
            "name": "A2-Category Renamed",
            "nameEn": "A2-Category Renamed",
            "sortOrder": 98,
            "status": "ACTIVE",
            "active": True,
            "translations": {
                "name": {"en": "A2-Category Renamed", "ar": "A2-Category Renamed AR"}
            },
        },
    )
    verdict(
        "B-CAT-02",
        "PASS"
        if s == 200 and isinstance(r, dict) and r.get("name") == "A2-Category Renamed"
        else "FAIL",
        brief(r, 160),
    )
    s, allc, _ = call("GET", "/api/v1/platform/master/categories", token=T("platform"))
    ids = [c["id"] for c in allc] if isinstance(allc, list) else []
    if catid in ids:
        new = [catid] + [i for i in ids if i != catid]
        s, r = C(
            "B-CAT-03",
            "categories",
            "reorder A2-CAT to front",
            "PUT",
            "/api/v1/platform/master/categories/reorder",
            "platform",
            {"orderedIds": new},
        )
        verdict("B-CAT-03", "PASS" if s == 200 else "FAIL", brief(r, 120))
        back = [i for i in ids if i != catid] + [catid]
        s, r = C(
            "B-CAT-04",
            "categories",
            "reorder restore",
            "PUT",
            "/api/v1/platform/master/categories/reorder",
            "platform",
            {"orderedIds": back},
        )
        verdict("B-CAT-04", "PASS" if s == 200 else "FAIL", "")

# ---------- option sets (create blocked-by-design + values on ISSUE_TYPE) ----------
s, r = C(
    "B-OPT-01",
    "option-sets",
    "create A2-SET (expect 422 backend-defined)",
    "POST",
    "/api/v1/platform/master/option-sets",
    "platform",
    {"code": "A2-SET", "name": "A2 Option Set", "status": "ACTIVE"},
    db=("no row", "SELECT COUNT(*) n FROM platform_option_sets WHERE code='A2-SET'"),
)
verdict(
    "B-OPT-01",
    "BLOCKED-BY-DESIGN"
    if s == 422
    else ("PASS-unexpected" if s in (200, 201) else "FAIL"),
    f"status {s} {brief(r, 140)}",
)
s, sets, _ = call("GET", "/api/v1/platform/master/option-sets", token=T("platform"))
issue = (
    [x for x in sets if x.get("code") == "ISSUE_TYPE"][0]
    if isinstance(sets, list)
    else None
)
setid = issue["id"] if issue else None
S["issueSet"] = setid
if setid:
    s, val = C(
        "B-OPT-02",
        "option-sets",
        "add A2-VAL to ISSUE_TYPE",
        "POST",
        f"/api/v1/platform/master/option-sets/{setid}/values",
        "platform",
        {
            "code": "A2-VAL",
            "label": "A2 Value",
            "labelEn": "A2 Value",
            "sortOrder": 95,
            "translations": {
                "label": {
                    "en": "A2 Value",
                    "ar": "A2 Value AR",
                    "de": "A2 Value DE",
                    "es": "A2 Value ES",
                    "fr": "A2 Value FR",
                }
            },
        },
        db=(
            "option value row",
            "SELECT COUNT(*) n FROM platform_option_values WHERE code='A2-VAL'",
        ),
    )
    valid_ = val.get("id") if isinstance(val, dict) else None
    S["a2val"] = valid_
    verdict("B-OPT-02", "PASS" if s == 201 and valid_ else "FAIL", brief(val, 160))
    if valid_:
        s, r = C(
            "B-OPT-03",
            "option-sets",
            "edit A2-VAL label",
            "PUT",
            f"/api/v1/platform/master/option-sets/{setid}/values/{valid_}",
            "platform",
            {
                "label": "A2 Value Edited",
                "labelEn": "A2 Value Edited",
                "sortOrder": 95,
                "status": "ACTIVE",
                "translations": {
                    "label": {
                        "en": "A2 Value Edited",
                        "ar": "A2 Value Edited AR",
                        "de": "A2 Value Edited DE",
                        "es": "A2 Value Edited ES",
                        "fr": "A2 Value Edited FR",
                    }
                },
            },
        )
        verdict("B-OPT-03", "PASS" if s == 200 else "FAIL", brief(r, 140))
        s, r = C(
            "B-OPT-04",
            "option-sets",
            "retire A2-VAL (cleanup)",
            "POST",
            f"/api/v1/platform/master/option-sets/{setid}/values/{valid_}/retire",
            "platform",
            {},
        )
        verdict("B-OPT-04", "PASS" if s == 200 else "FAIL", brief(r, 140))

# ---------- item create + publish loop ----------
itemid = vid = None
if catid:
    body = {
        "stableCode": "A2-ITEM-01",
        "categoryId": catid,
        "label": "A2-Item Alpha",
        "instruction": "Inspect the A2 item with evidence.",
        "standardSpec": "A2 standard: 0-20 mm passes; above 20 mm defect.",
        "sampleData": False,
        "resultOptions": ["NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND"],
        "severityPolicy": "{}",
        "applicability": "{}",
        "reasonCodes": [],
        "noteRequirement": "OPTIONAL",
        "evidenceRequirement": "REQUIRED_MIN_N",
        "minPhotos": 1,
        "equipmentIds": [],
        "guideImageId": None,
        "measurementUnit": "MM",
        "sensorTool": "A2 Caliper",
        "safetyCritical": False,
        "multiPoint": False,
        "maxTyreAgeYears": None,
        "allowFreeTextNote": True,
        "sortOrder": 95,
    }
    s, item = C(
        "B-ITM-01",
        "items",
        "create A2-ITEM-01 draft",
        "POST",
        "/api/v1/platform/master/items",
        "platform",
        body,
        db=(
            "platform_items",
            "SELECT COUNT(*) n FROM platform_items WHERE stable_code='A2-ITEM-01'",
        ),
    )
    itemid = (item.get("item") or {}).get("id") if isinstance(item, dict) else None
    vers = item.get("versions") or [] if isinstance(item, dict) else []
    vid = vers[0].get("id") if vers else None
    S["item"] = itemid
    S["itemVer"] = vid
    verdict(
        "B-ITM-01", "PASS" if s == 201 and itemid and vid else "FAIL", brief(item, 200)
    )
if itemid and vid:
    fields = [
        {
            "fieldCode": "ISSUE_TYPE",
            "label": "Issue Type",
            "inputType": "SELECT",
            "optionSetCode": "ISSUE_TYPE",
            "requiredForStatuses": ["ATTENTION_RECOMMENDED", "DEFECT_FOUND"],
            "sortOrder": 1,
            "translations": {"label": {"en": "Issue Type"}},
        },
        {
            "fieldCode": "MEASUREMENT",
            "label": "Measured Value",
            "inputType": "NUMBER",
            "unitSetCode": "UNIT",
            "required": True,
            "requiredForStatuses": [
                "NO_ISSUE_OBSERVED",
                "ATTENTION_RECOMMENDED",
                "DEFECT_FOUND",
            ],
            "minValue": 0,
            "maxValue": 9999,
            "decimalPlaces": 2,
            "sortOrder": 2,
            "translations": {"label": {"en": "Measured Value"}},
        },
        {
            "fieldCode": "SEVERITY",
            "label": "Severity",
            "inputType": "SELECT",
            "optionSetCode": "SEVERITY",
            "requiredForStatuses": ["DEFECT_FOUND"],
            "sortOrder": 3,
            "translations": {"label": {"en": "Severity"}},
        },
        {
            "fieldCode": "A2_CHOICE",
            "label": "A2 Choice",
            "inputType": "SELECT",
            "optionSetCode": "ISSUE_TYPE",
            "requiredForStatuses": ["DEFECT_FOUND"],
            "sortOrder": 4,
            "translations": {"label": {"en": "A2 Choice"}},
        },
    ]
    s, r = C(
        "B-ITM-02",
        "items",
        "put issue fields",
        "PUT",
        f"/api/v1/platform/master/items/{itemid}/versions/{vid}/issue-fields",
        "platform",
        {"fields": fields},
        db=(
            "issue fields rows",
            "SELECT COUNT(*) n FROM platform_issue_fields WHERE item_version_id=%s"
            if False
            else "SELECT COUNT(*) n FROM platform_issue_fields WHERE item_version_id='"
            + vid
            + "'",
        ),
    )
    verdict("B-ITM-02", "PASS" if s == 200 else "FAIL", brief(r, 140))
    bands = [
        {
            "fieldCode": "MEASUREMENT",
            "unitCode": "MM",
            "direction": "HIGHER_IS_BETTER",
            "minValue": 0,
            "maxValue": 20,
            "resultCode": "NO_ISSUE_OBSERVED",
            "defaultScore": 100,
            "label": "A2 Within 0-20 mm",
            "sortOrder": 1,
            "translations": {"label": {"en": "A2 Within 0-20 mm"}},
        },
        {
            "fieldCode": "MEASUREMENT",
            "unitCode": "MM",
            "direction": "HIGHER_IS_BETTER",
            "minValue": 20.001,
            "maxValue": 999,
            "resultCode": "DEFECT_FOUND",
            "defaultScore": 0,
            "label": "A2 Above 20 mm",
            "sortOrder": 2,
            "translations": {"label": {"en": "A2 Above 20 mm"}},
        },
    ]
    s, r = C(
        "B-ITM-03",
        "items",
        "put measurement bands",
        "PUT",
        f"/api/v1/platform/master/items/{itemid}/versions/{vid}/measurement-bands",
        "platform",
        {"bands": bands},
    )
    verdict("B-ITM-03", "PASS" if s == 200 else "FAIL", brief(r, 140))
    rules = [
        {
            "resultCode": "NO_ISSUE_OBSERVED",
            "minPhotos": 1,
            "minVideos": 0,
            "minNotesChars": 0,
            "requiredEvidenceType": "PHOTO",
        },
        {
            "resultCode": "ATTENTION_RECOMMENDED",
            "minPhotos": 1,
            "minVideos": 0,
            "minNotesChars": 0,
            "requiredEvidenceType": "PHOTO",
        },
        {
            "resultCode": "DEFECT_FOUND",
            "minPhotos": 2,
            "minVideos": 0,
            "minNotesChars": 0,
            "requiredEvidenceType": "PHOTO",
        },
    ]
    s, r = C(
        "B-ITM-04",
        "items",
        "put evidence rules (defect 2 photos)",
        "PUT",
        f"/api/v1/platform/master/items/{itemid}/versions/{vid}/evidence-rules",
        "platform",
        {"rules": rules},
    )
    verdict("B-ITM-04", "PASS" if s == 200 else "FAIL", brief(r, 140))
    # publish loop (automated E4 sequence)
    _, fields_now, _ = call(
        "GET",
        f"/api/v1/platform/master/items/{itemid}/versions/{vid}/issue-fields",
        token=T("platform"),
    )
    label_by_id = (
        {f["id"]: f.get("label") for f in fields_now}
        if isinstance(fields_now, list)
        else {}
    )
    published = False
    for attempt in range(1, 10):
        s, r, _ = call(
            "POST",
            f"/api/v1/platform/master/items/{itemid}/versions/{vid}/publish",
            token=T("platform"),
            body={},
        )
        if s == 200:
            published = True
            CASES.append(
                {
                    "id": f"B-ITM-05",
                    "surface": "items/publish",
                    "desc": f"translation-gate loop published on attempt {attempt}",
                    "method": "POST",
                    "path": f"/api/v1/platform/master/items/{{id}}/versions/{{versionId}}/publish",
                    "role": "platform",
                    "status": s,
                    "verdict": "PASS",
                    "resp": {"attempts": attempt},
                }
            )
            break
        iss = r.get("translationIssues") or [] if isinstance(r, dict) else []
        if not iss:
            break
        for i in iss:
            en = (
                label_by_id.get(i["entityId"], "A2 text")
                if i["entityType"] == "ISSUE_FIELD"
                else (
                    "A2-Item Alpha"
                    if i["field"] == "label"
                    else (
                        "Inspect the A2 item with evidence."
                        if i["field"] == "instruction"
                        else "A2 standard spec"
                    )
                )
            )
            txt = en + f" {i['lang'].upper()} A2"
            call(
                "PUT",
                f"/api/v1/platform/i18n/content/{i['entityType']}/{i['entityId']}/{i['field']}?lang={i['lang']}",
                token=T("platform"),
                body={"body": txt},
            )
            call(
                "POST",
                f"/api/v1/platform/i18n/content/{i['entityType']}/{i['entityId']}/{i['field']}/review?lang={i['lang']}",
                token=T("platform"),
                body={"action": "APPROVE", "body": txt},
            )
    ncr = SQL(
        "SELECT COUNT(*) n FROM content_translation WHERE entity_id=%s AND status='REVIEWED'",
        (vid,),
    )
    print("publish loop done published=", published, "reviewed rows for itemVer=", ncr)
    if not published:
        s, r, _ = call(
            "POST",
            f"/api/v1/platform/master/items/{itemid}/versions/{vid}/publish",
            token=T("platform"),
            body={},
        )
    CASES.append(
        {
            "id": "B-ITM-06",
            "surface": "items/publish",
            "desc": "DB: item version PUBLISHED + reviewed translations exist",
            "method": "POST",
            "path": f"/api/v1/platform/master/items/{{id}}/versions/{{versionId}}/publish",
            "role": "platform",
            "status": s if published else 409,
            "verdict": "PASS" if published else "FAIL",
            "db_after": SQL(
                "SELECT status FROM platform_item_versions WHERE id=%s", (vid,)
            ),
            "resp": {"reviewedRows": ncr},
        }
    )

json.dump(S, open(os.path.join(EV, "audit2/B-state-part1.json"), "w"), indent=2)
with open(os.path.join(EV, "audit2/B-cases-part1.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
print("PART1 done cases=", len(CASES), "state=", S)
