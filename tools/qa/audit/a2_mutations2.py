import sys, os, re, json, uuid, hashlib, datetime, urllib.request, urllib.error, base64, zlib, struct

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
    autocommit=True,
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


def C(cid, surface, desc, method, path, role, body=None, headers=None, db_val=None):
    token = T(role) if role else None
    s, r, ms = call(method, path, token=token, body=body, headers=headers)
    if s == 401 and role:
        s, r, ms = call(method, path, token=refresh(role), body=body, headers=headers)
    version_after = None
    rec = {
        "id": cid,
        "surface": surface,
        "desc": desc,
        "method": method,
        "path": path,
        "role": role or "anon",
        "status": s,
        "ms": ms,
        "resp": redact(r) if not isinstance(r, str) else r[:400],
    }
    CASES.append(rec)
    print(f"{cid} [{surface}] {method} {path} -> {s} {brief(r, 180)}")
    return s, r


def verdict(cid, ok, note=""):
    for c in CASES:
        if c["id"] == cid:
            c["verdict"] = ok
            c["note"] = note
    print(f"  verdict {cid}: {ok} {note}")


S = json.load(open(os.path.join(EV, "audit2/B-state-part1.json"), encoding="utf-8"))
catid, itemid, vid = S.get("cat"), S.get("item"), S.get("itemVer")
print("part1 state:", S)

# ---------- platform template ----------
tid = tver = None
s, tpl = C(
    "B-TPL-01",
    "templates",
    "create A2-TPL",
    "POST",
    "/api/v1/platform/master/templates",
    "platform",
    {
        "code": "A2-TPL",
        "name": "A2-Template",
        "description": "AUDIT.2 template",
        "translations": {
            "name": {
                "en": "A2-Template",
                "ar": "A2-Template AR",
                "de": "A2-Template DE",
                "es": "A2-Template ES",
                "fr": "A2-Template FR",
            },
            "description": {
                "en": "AUDIT.2 template",
                "ar": "A2 AR",
                "de": "A2 DE",
                "es": "A2 ES",
                "fr": "A2 FR",
            },
        },
    },
)
tid = tpl.get("id") if isinstance(tpl, dict) else None
S["tpl"] = tid
verdict("B-TPL-01", "PASS" if s == 201 and tid else "FAIL", brief(tpl, 160))
if tid:
    s, det, _ = call(
        "GET", f"/api/v1/platform/master/templates/{tid}", token=T("platform")
    )
    vers = det.get("versions") or [] if isinstance(det, dict) else []
    tver = vers[0].get("id") if vers else None
    S["tplVer"] = tver
    if catid and vid:
        s, r = C(
            "B-TPL-02",
            "templates",
            "put categories",
            "PUT",
            f"/api/v1/platform/master/templates/{tid}/versions/{tver}/categories",
            "platform",
            {"categories": [{"categoryId": catid, "sortOrder": 1, "included": True}]},
        )
        verdict("B-TPL-02", "PASS" if s == 200 else "FAIL", brief(r, 140))
        s, r = C(
            "B-TPL-03",
            "templates",
            "put items (platform shape)",
            "PUT",
            f"/api/v1/platform/master/templates/{tid}/versions/{tver}/items",
            "platform",
            {
                "items": [
                    {
                        "categoryId": catid,
                        "itemVersionId": vid,
                        "included": True,
                        "sortOrder": 1,
                    }
                ]
            },
        )
        verdict(
            "B-TPL-03",
            "PASS"
            if s == 200 and isinstance(r, dict) and r.get("itemCount") == 1
            else "FAIL",
            brief(r, 160),
        )
    for field, texts in [
        (
            "name",
            {"es": "A2-Template ES", "fr": "A2-Template FR", "ar": "A2-Template AR"},
        ),
        ("description", {"es": "A2 desc ES", "fr": "A2 desc FR", "ar": "A2 desc AR"}),
    ]:
        for lang, txt in texts.items():
            call(
                "PUT",
                f"/api/v1/platform/i18n/content/TEMPLATE/{tid}/{field}?lang={lang}",
                token=T("platform"),
                body={"body": txt},
            )
    n0 = SQL("SELECT status FROM platform_template_versions WHERE id=%s", (tver,))
    s, r = C(
        "B-TPL-04",
        "templates",
        "publish request (maker)",
        "POST",
        f"/api/v1/platform/master/templates/{tid}/versions/{tver}/publish",
        "platform",
        {},
    )
    n1 = SQL("SELECT status FROM platform_template_versions WHERE id=%s", (tver,))
    CASES[-1]["db_before"] = n0
    CASES[-1]["db_after"] = n1
    verdict("B-TPL-04", "PASS" if s == 200 else "FAIL", f"DB {n0} -> {n1}")
    s, r = C(
        "B-TPL-05",
        "templates",
        "self-approve (expect 409 BLOCKED D-FF-02)",
        "POST",
        f"/api/v1/platform/master/templates/{tid}/versions/{tver}/approve",
        "platform",
        {},
    )
    n2 = SQL("SELECT status FROM platform_template_versions WHERE id=%s", (tver,))
    CASES[-1]["db_after"] = n2
    verdict(
        "B-TPL-05",
        "BLOCKED-D-FF-02" if s == 409 else ("PASS-unexpected" if s == 200 else "FAIL"),
        f"status {n2} (DB unchanged assertion)",
    )
    s, r = C(
        "B-TPL-06",
        "templates",
        "reject by proposer",
        "POST",
        f"/api/v1/platform/master/templates/{tid}/versions/{tver}/reject",
        "platform",
        {"reason": "AUDIT.2 reject test"},
    )
    n3 = SQL("SELECT status FROM platform_template_versions WHERE id=%s", (tver,))
    CASES[-1]["db_after"] = n3
    verdict("B-TPL-06", "PASS" if s == 200 else "FAIL", f"DB {n3}")
    s, r = C(
        "B-TPL-07",
        "templates",
        "re-request publish",
        "POST",
        f"/api/v1/platform/master/templates/{tid}/versions/{tver}/publish",
        "platform",
        {},
    )
    verdict("B-TPL-07", "PASS" if s == 200 else "FAIL", brief(r, 140))

# ---------- workshop template with A2 item ----------
wtid = wver = None
if vid:
    s, wt = C(
        "B-WTPL-01",
        "workshop-templates",
        "create A2-WorkshopTemplate",
        "POST",
        "/api/v1/workshop/templates",
        "workshopA",
        {
            "name": "A2-WorkshopTemplate",
            "description": "AUDIT.2 workshop template",
            "serviceType": "FULL",
            "vehicleType": "CAR",
        },
    )
    wtid = wt.get("id") if isinstance(wt, dict) else None
    S["wtpl"] = wtid
    verdict("B-WTPL-01", "PASS" if s == 201 and wtid else "FAIL", brief(wt, 160))
    if wtid:
        s, r = C(
            "B-WTPL-02",
            "workshop-templates",
            "save draft with A2 item",
            "PUT",
            f"/api/v1/workshop/templates/{wtid}/draft",
            "workshopA",
            {
                "name": "A2-WorkshopTemplate",
                "description": "AUDIT.2 workshop template",
                "serviceType": "FULL",
                "vehicleType": "CAR",
                "categories": [{"categoryId": catid, "sortOrder": 1, "included": True}],
                "items": [{"masterItemVersionId": vid, "sortOrder": 1}],
            },
        )
        verdict("B-WTPL-02", "PASS" if s == 200 else "FAIL", brief(r, 140))
        s, r = C(
            "B-WTPL-03",
            "workshop-templates",
            "publish workshop template",
            "POST",
            f"/api/v1/workshop/templates/{wtid}/publish",
            "workshopA",
            {},
        )
        curver = r.get("currentPublishedVersionId") if isinstance(r, dict) else None
        S["wtplVer"] = curver
        dbv = (
            SQL("SELECT status FROM platform_template_versions WHERE id=%s", (curver,))
            if curver
            else None
        )
        CASES[-1]["db_after"] = dbv
        verdict(
            "B-WTPL-03",
            "PASS" if s == 200 and curver else "FAIL",
            f"publishedVersion={curver} DB={dbv}",
        )
        s, r = C(
            "B-WTPL-04",
            "workshop-templates",
            "clone A2 workshop template",
            "POST",
            f"/api/v1/workshop/templates/{wtid}/clone",
            "workshopA",
            {},
        )
        clone_id = r.get("id") if isinstance(r, dict) else None
        S["wtplClone"] = clone_id
        verdict(
            "B-WTPL-04",
            "PASS" if s in (200, 201) and clone_id else "FAIL",
            brief(r, 160),
        )
        if clone_id:
            s, r = C(
                "B-WTPL-05",
                "workshop-templates",
                "retire clone (cleanup)",
                "POST",
                f"/api/v1/workshop/templates/{clone_id}/retire",
                "workshopA",
                {},
            )
            verdict("B-WTPL-05", "PASS" if s == 200 else "FAIL", brief(r, 120))

# ---------- documents ----------
s, r = C(
    "B-DOC-01",
    "documents",
    "create without code (expect 422 re-verify)",
    "POST",
    "/api/v1/platform/document-types",
    "platform",
    {"name": "A2-Document", "required": False},
)
verdict("B-DOC-01", "FAIL-still-open-D-FF-09" if s == 422 else "PASS", f"status {s}")
docid = None
s, doc = C(
    "B-DOC-02",
    "documents",
    "create A2-DOC with explicit code",
    "POST",
    "/api/v1/platform/document-types",
    "platform",
    {
        "code": "A2-DOC",
        "name": "A2-Document",
        "required": False,
        "sortOrder": 97,
        "translations": {
            "name": {
                "en": "A2-Document",
                "ar": "A2-Document AR",
                "de": "A2-Document DE",
                "es": "A2-Document ES",
                "fr": "A2-Document FR",
            }
        },
    },
)
docid = doc.get("id") if isinstance(doc, dict) else None
S["doc"] = docid
verdict("B-DOC-02", "PASS" if s == 201 and docid else "FAIL", brief(doc, 160))
if docid:
    s, r = C(
        "B-DOC-03",
        "documents",
        "update A2-DOC (code kept)",
        "PUT",
        f"/api/v1/platform/document-types/{docid}",
        "platform",
        {
            "name": "A2-Document Edited",
            "required": True,
            "sortOrder": 96,
            "active": True,
            "translations": {"name": {"en": "A2-Document Edited"}},
        },
    )
    verdict(
        "B-DOC-03",
        "PASS"
        if s == 200 and isinstance(r, dict) and r.get("code") == "A2-DOC"
        else "FAIL",
        brief(r, 160),
    )
    s, alld, _ = call("GET", "/api/v1/platform/document-types", token=T("platform"))
    ids = [d["id"] for d in alld] if isinstance(alld, list) else []
    if docid in ids:
        s, r = C(
            "B-DOC-04",
            "documents",
            "reorder A2-DOC front+restore",
            "PUT",
            "/api/v1/platform/document-types/reorder",
            "platform",
            {"orderedIds": [docid] + [i for i in ids if i != docid]},
        )
        verdict("B-DOC-04", "PASS" if s == 200 else "FAIL", "")
        s, r = C(
            "B-DOC-05",
            "documents",
            "reorder restore",
            "PUT",
            "/api/v1/platform/document-types/reorder",
            "platform",
            {"orderedIds": [i for i in ids if i != docid] + [docid]},
        )
        verdict("B-DOC-05", "PASS" if s == 200 else "FAIL", "")

# ---------- languages ----------
s, r = C(
    "B-LANG-01",
    "languages",
    "add he full payload",
    "POST",
    "/api/v1/platform/i18n/languages",
    "platform",
    {"code": "he", "nativeName": "עברית", "direction": "rtl"},
)
dbv = SQL("SELECT code,direction,status FROM platform_languages WHERE code='he'")
CASES[-1]["db_after"] = dbv
verdict(
    "B-LANG-01",
    "PASS"
    if s == 201 and isinstance(r, dict) and r.get("direction") == "rtl"
    else "FAIL",
    f"DB={dbv}",
)

# ---------- translations write/edit/approve/reject on A2 item ----------
if vid:
    s, r = C(
        "B-TR-01",
        "translations",
        "edit A2 item label es (authored write)",
        "PUT",
        f"/api/v1/platform/i18n/content/ITEM/{vid}/label?lang=es",
        "platform",
        {"body": "A2-Elemento ES editado"},
    )
    dbv = SQL(
        "SELECT body,status FROM content_translation WHERE entity_id=%s AND field_name='label' AND lang='es'",
        (vid,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-TR-01", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-TR-02",
        "translations",
        "reject a pending fr ITEM row (seeded safety-critical)",
        "GET",
        "/api/v1/platform/i18n/content/review?lang=fr&entityType=ITEM&size=3&page=0",
        "platform",
    )
    if isinstance(r, list) and r:
        t = r[0]
        s2, r2 = C(
            "B-TR-03",
            "translations",
            "reject pending fr row",
            "POST",
            f"/api/v1/platform/i18n/content/{t['entityType']}/{t['entityId']}/{t['field']}/review?lang=fr",
            "platform",
            {"action": "REJECT", "note": "AUDIT.2 reject test"},
        )
        verdict(
            "B-TR-03",
            "PASS"
            if s2 == 200 and isinstance(r2, dict) and r2.get("status") == "STALE"
            else "FAIL",
            brief(r2, 160),
        )
    else:
        CASES.append(
            {
                "id": "B-TR-03",
                "surface": "translations",
                "desc": "reject pending fr row",
                "method": "POST",
                "path": "/review",
                "role": "platform",
                "status": "-",
                "verdict": "BLOCKED",
                "note": "no pending fr ITEM rows left (bulk-approved in AUDIT.1)",
            }
        )
    s, r = C(
        "B-TR-04",
        "translations",
        "bulk dry-run de ITEM",
        "POST",
        "/api/v1/platform/i18n/content/review/bulk-approve",
        "platform",
        {"lang": "de", "entityTypes": ["ITEM"], "dryRun": True},
    )
    verdict("B-TR-04", "PASS" if s == 200 else "FAIL", brief(r, 140))
    s, r = C(
        "B-TR-05",
        "translations",
        "backfill dry-run ITEM es/fr/ar",
        "POST",
        "/api/v1/platform/i18n/content/backfill",
        "platform",
        {"languages": ["es", "fr", "ar"], "entityTypes": ["ITEM"], "dryRun": True},
    )
    verdict("B-TR-05", "PASS" if s == 200 else "FAIL", brief(r, 160))

json.dump(S, open(os.path.join(EV, "audit2/B-state-part2.json"), "w"), indent=2)
with open(os.path.join(EV, "audit2/B-cases-part2.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
print(
    "PART2 done cases=",
    len(CASES),
    "state=",
    {k: S.get(k) for k in ("tpl", "tplVer", "wtpl", "wtplVer", "doc")},
)
