import sys, os, re, json, uuid, time, urllib.request, urllib.error

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

rb_env = {}
for line in open(os.path.join(ROOT, "server/.env.local"), encoding="utf-8"):
    m = re.match(r"^([^#=]+)=(.*)$", line.strip())
    if m:
        rb_env[m.group(1)] = m.group(2).strip()
conn = pymysql.connect(
    host="127.0.0.1",
    user="truereport",
    password=rb_env["DB_PASSWORD"],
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


def uuid_str(hexval):
    h = str(hexval).strip()
    if len(h) == 32:
        return "-".join([h[0:8], h[8:12], h[12:16], h[16:20], h[20:32]]).lower()
    # VARCHAR column storing a hyphenated UUID: HEX() doubled the ASCII.
    return bytes.fromhex(h).decode("utf-8").lower()


# health wait
for i in range(30):
    try:
        s, h, _ = call("GET", "/actuator/health")
        if s == 200:
            print("health UP try", i + 1)
            break
    except Exception:
        pass
    time.sleep(5)

RUN = uuid.uuid4().hex[:8]
B_EMAIL = f"fix2.live.b.{RUN}@truereport.test"
B_PW = "Fix2Live#" + RUN + "X9"
TEMPLATE_CODE = "F2LIVE-" + RUN.upper()

R = []
created_admin_id = None
template_id = None
version_id = None


def rec(cid, desc, status, verdict, note):
    R.append(
        {"id": cid, "desc": desc, "status": status, "verdict": verdict, "note": note}
    )
    print(f"{cid}: {status} {verdict} {note}")


def cleanup():
    try:
        SQL("SET FOREIGN_KEY_CHECKS=0")
        # Restore seeded platform admins the guard probe disabled.
        SQL(
            "UPDATE users SET status='ACTIVE' WHERE platform_admin=1 AND email_normalized<>%s",
            (B_EMAIL,),
        )
        if template_id:
            vids = (
                [version_id]
                if version_id
                else [
                    r["id"]
                    for r in SQL(
                        "SELECT id FROM platform_template_versions WHERE template_id=%s",
                        (template_id,),
                    )
                    or []
                ]
            )
            for vid in vids:
                SQL(
                    "DELETE FROM platform_change_requests WHERE entity_type='TEMPLATE_VERSION' AND entity_id=%s",
                    (vid,),
                )
                SQL(
                    "DELETE FROM platform_template_items WHERE template_version_id=%s",
                    (vid,),
                )
                SQL(
                    "DELETE FROM platform_template_categories WHERE template_version_id=%s",
                    (vid,),
                )
                SQL("DELETE FROM platform_audit_events WHERE entity_id=%s", (vid,))
            SQL(
                "UPDATE platform_templates SET current_published_version_id=NULL WHERE id=%s",
                (template_id,),
            )
            SQL(
                "DELETE FROM platform_template_versions WHERE template_id=%s",
                (template_id,),
            )
            SQL(
                "DELETE FROM content_translation WHERE entity_type='TEMPLATE' AND entity_id=%s",
                (template_id,),
            )
            SQL("DELETE FROM platform_audit_events WHERE entity_id=%s", (template_id,))
            SQL("DELETE FROM platform_templates WHERE id=%s", (template_id,))
        if created_admin_id:
            hx = created_admin_id.replace("-", "").upper()
            SQL(
                "DELETE FROM account_idempotency_keys WHERE HEX(actor_user_id)=%s",
                (hx,),
            )
            SQL(
                "DELETE FROM audit_events WHERE HEX(actor_user_id)=%s OR HEX(entity_id)=%s",
                (hx, hx),
            )
            SQL("DELETE FROM refresh_tokens WHERE HEX(user_id)=%s", (hx,))
            SQL("DELETE FROM users WHERE email_normalized=%s", (B_EMAIL,))
        SQL("SET FOREIGN_KEY_CHECKS=1")
        print("cleanup done")
    except Exception as e:
        print("cleanup error", str(e)[:200])


try:
    login_a = login("platform@truereport.test")
    token_a = login_a["accessToken"]
    admin_a_id = login_a["user"]["id"]

    # --- Create second platform admin -------------------------------------
    s, created, _ = call(
        "POST",
        "/api/v1/platform/admins",
        token=token_a,
        body={
            "email": B_EMAIL,
            "displayName": "FIX2 Live Admin B",
            "temporaryPassword": B_PW,
        },
        headers={"Idempotency-Key": "fix2-live-" + RUN},
    )
    created_admin_id = created.get("userId") if isinstance(created, dict) else None
    no_pw = B_PW not in json.dumps(created)
    dbflag = SQL(
        "SELECT platform_admin, status FROM users WHERE email_normalized=%s", (B_EMAIL,)
    )
    audit = (
        SQL(
            "SELECT COUNT(*) n FROM audit_events WHERE action='PLATFORM_ADMIN_CREATED' "
            "AND HEX(entity_id)=REPLACE(UPPER(%s),'-','')",
            (created_admin_id,),
        )
        if created_admin_id
        else []
    )
    rec(
        "V-ADMIN-01",
        "create second platform admin (201, role/status, no password echoed, DB flag, audit row)",
        s,
        "PASS"
        if s == 201
        and created_admin_id
        and no_pw
        and isinstance(created, dict)
        and created.get("role") == "PLATFORM_ADMIN"
        and created.get("status") == "ACTIVE"
        and dbflag
        and dbflag[0]["platform_admin"] == 1
        and dbflag[0]["status"] == "ACTIVE"
        and audit
        and audit[0]["n"] >= 1
        else "FAIL",
        f"db={dbflag} audit={audit} pwEchoed={not no_pw}",
    )

    # Duplicate -> 409
    s, r, _ = call(
        "POST",
        "/api/v1/platform/admins",
        token=token_a,
        body={
            "email": B_EMAIL,
            "displayName": "Duplicate B",
            "temporaryPassword": B_PW,
        },
        headers={"Idempotency-Key": "fix2-live-dup-" + RUN},
    )
    rec(
        "V-ADMIN-02",
        "duplicate admin email -> 409 EMAIL_EXISTS",
        s,
        "PASS" if s == 409 and "EMAIL_EXISTS" in json.dumps(r) else "FAIL",
        brief(r, 160),
    )

    # Weak password -> 422 policy, no user
    weak_email = f"fix2.live.weak.{RUN}@truereport.test"
    s, r, _ = call(
        "POST",
        "/api/v1/platform/admins",
        token=token_a,
        body={
            "email": weak_email,
            "displayName": "Weak B",
            "temporaryPassword": "fix2admin12345",
        },
        headers={"Idempotency-Key": "fix2-live-weak-" + RUN},
    )
    weak_db = SQL(
        "SELECT COUNT(*) n FROM users WHERE email_normalized=%s", (weak_email,)
    )
    rec(
        "V-ADMIN-03",
        "weak temporary password -> 422 PASSWORD_POLICY_VIOLATION, no user",
        s,
        "PASS"
        if s == 422
        and "PASSWORD_POLICY_VIOLATION" in json.dumps(r)
        and weak_db
        and weak_db[0]["n"] == 0
        else "FAIL",
        f"dbCount={weak_db}",
    )

    # Workshop admin forbidden
    ws_tok = tok("workshopA")
    s1, r1, _ = call(
        "POST",
        "/api/v1/platform/admins",
        token=ws_tok,
        body={
            "email": f"fix2.live.forbidden.{RUN}@truereport.test",
            "displayName": "Forbidden",
            "temporaryPassword": B_PW,
        },
        headers={"Idempotency-Key": "fix2-live-forbidden-" + RUN},
    )
    s2, r2, _ = call("GET", "/api/v1/platform/admins", token=ws_tok)
    rec(
        "V-ADMIN-04",
        "workshop admin create/list admins -> 403",
        f"{s1}/{s2}",
        "PASS" if s1 == 403 and s2 == 403 else "FAIL",
        brief(r1, 120),
    )

    # B signs in; list contains B and seeded platform.b
    s, login_b, _ = call(
        "POST", "/api/v1/auth/login", body={"email": B_EMAIL, "password": B_PW}
    )
    token_b = login_b.get("accessToken") if isinstance(login_b, dict) else None
    is_pa = bool(
        isinstance(login_b, dict) and login_b.get("user", {}).get("platformAdmin")
    )
    s_list, admins, _ = call("GET", "/api/v1/platform/admins", token=token_b)
    emails = [a.get("email") for a in admins] if isinstance(admins, list) else []
    rec(
        "V-ADMIN-05",
        "B signs in as PLATFORM_ADMIN; list contains B + seeded platform.b",
        s,
        "PASS"
        if s == 200
        and is_pa
        and s_list == 200
        and B_EMAIL in emails
        and "platform.b@truereport.test" in emails
        else "FAIL",
        f"platformAdmin={is_pa} adminsSeen={len(emails)} seededB={'platform.b@truereport.test' in emails}",
    )

    # --- Template maker-checker -------------------------------------------
    items = SQL(
        "SELECT HEX(piv.id) AS ih, HEX(pi.category_id) AS ch "
        "FROM platform_item_versions piv JOIN platform_items pi ON pi.id = piv.item_id "
        "WHERE piv.status='PUBLISHED' AND pi.status='PUBLISHED' "
        "ORDER BY pi.category_id, pi.stable_code LIMIT 1"
    )
    if items and "ih" in items[0]:
        item_version_id = uuid_str(items[0]["ih"])
        category_id = uuid_str(items[0]["ch"])
    else:
        item_version_id = category_id = None
    rec(
        "V-TPL-01",
        "seeded published item/category available",
        200 if item_version_id else 0,
        "PASS" if item_version_id and category_id else "FAIL",
        f"item={items}",
    )

    s, tpl, _ = call(
        "POST",
        "/api/v1/platform/master/templates",
        token=token_a,
        body={
            "code": TEMPLATE_CODE,
            "name": "FIX2 Live Template " + RUN,
            "description": "FIX.2 live maker-checker proof",
            "translations": {
                "name": {"ar": "قالب FIX2 مباشر"},
                "description": {"ar": "وصف مباشر"},
            },
        },
    )
    template_id = tpl.get("id") if isinstance(tpl, dict) else None
    versions = tpl.get("versions") or [] if isinstance(tpl, dict) else []
    version_id = versions[0].get("id") if versions else None
    rec(
        "V-TPL-02",
        "admin A creates template + draft version",
        s,
        "PASS" if s in (200, 201) and template_id and version_id else "FAIL",
        brief(tpl, 160),
    )

    if template_id and version_id and category_id and item_version_id:
        s, r, _ = call(
            "PUT",
            f"/api/v1/platform/master/templates/{template_id}/versions/{version_id}/categories",
            token=token_a,
            body={
                "categories": [
                    {"categoryId": category_id, "included": True, "sortOrder": 0}
                ]
            },
        )
        rec(
            "V-TPL-03",
            "set template categories",
            s,
            "PASS" if s == 200 else "FAIL",
            brief(r, 140),
        )
        s, r, _ = call(
            "PUT",
            f"/api/v1/platform/master/templates/{template_id}/versions/{version_id}/items",
            token=token_a,
            body={
                "items": [
                    {
                        "categoryId": category_id,
                        "itemVersionId": item_version_id,
                        "included": True,
                        "sortOrder": 0,
                    }
                ]
            },
        )
        rec(
            "V-TPL-04",
            "set template items",
            s,
            "PASS" if s == 200 else "FAIL",
            brief(r, 140),
        )

        # Reviewed overlays for every live extended language (TranslationGate rule).
        default_row = SQL(
            "SELECT code FROM platform_languages WHERE is_default=TRUE LIMIT 1"
        )
        default_code = default_row[0]["code"] if default_row else "en"
        langs = (
            SQL(
                "SELECT code FROM platform_languages WHERE active=TRUE AND status='LIVE' "
                "AND LOWER(code)<>LOWER(%s)",
                (default_code,),
            )
            or []
        )
        extended = []
        for row in langs:
            code = row["code"]
            n = SQL(
                "SELECT COUNT(*) n FROM content_translation WHERE lang=%s AND status='REVIEWED'",
                (code,),
            )
            if n and n[0]["n"] > 0:
                extended.append(code)
        for lang in extended:
            for field in ("name", "description"):
                SQL(
                    "INSERT INTO content_translation "
                    "(id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at) "
                    "VALUES (%s,'TEMPLATE',%s,%s,%s,'Localized FIX2 live','AUTHORED','REVIEWED','en',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP) "
                    "ON DUPLICATE KEY UPDATE status='REVIEWED', body='Localized FIX2 live', updated_at=CURRENT_TIMESTAMP",
                    (str(uuid.uuid4()), template_id, field, lang),
                )
        print("extended languages gated:", extended)

        s, r, _ = call(
            "POST",
            f"/api/v1/platform/master/templates/{template_id}/versions/{version_id}/publish",
            token=token_a,
        )
        st = SQL(
            "SELECT status FROM platform_template_versions WHERE id=%s", (version_id,)
        )
        rec(
            "V-TPL-05",
            "A publishes (maker) -> PENDING_APPROVAL in DB",
            s,
            "PASS"
            if s == 200 and st and st[0]["status"] == "PENDING_APPROVAL"
            else "FAIL",
            f"DB={st} {brief(r, 120)}",
        )

        s, r, _ = call(
            "POST",
            f"/api/v1/platform/master/templates/{template_id}/versions/{version_id}/approve",
            token=token_a,
        )
        rec(
            "V-TPL-06",
            "A self-approve -> 409 MAKER_CHECKER_SELF_APPROVAL",
            s,
            "PASS"
            if s == 409 and "MAKER_CHECKER_SELF_APPROVAL" in json.dumps(r)
            else "FAIL",
            brief(r, 160),
        )

        s, r, _ = call(
            "POST",
            f"/api/v1/platform/master/templates/{template_id}/versions/{version_id}/approve",
            token=token_b,
        )
        st = SQL(
            "SELECT status FROM platform_template_versions WHERE id=%s", (version_id,)
        )
        rec(
            "V-TPL-07",
            "B approve -> 200 ACTIVE/PUBLISHED",
            s,
            "PASS"
            if s == 200
            and isinstance(r, dict)
            and r.get("status") == "ACTIVE"
            and r.get("currentPublishedVersionId") == version_id
            and st
            and st[0]["status"] == "PUBLISHED"
            else "FAIL",
            f"DB={st} {brief(r, 160)}",
        )

    # --- LAST_PLATFORM_ADMIN guard -----------------------------------------
    SQL(
        "UPDATE users SET status='DISABLED' WHERE platform_admin=1 "
        "AND email_normalized<>'platform@truereport.test'"
    )
    s, r, _ = call(
        "PATCH",
        f"/api/v1/platform/admins/{admin_a_id}/disable",
        token=token_a,
        body={"reason": "FIX.2 live last-admin guard probe"},
    )
    st = SQL(
        "SELECT status FROM users WHERE email_normalized='platform@truereport.test'"
    )
    rec(
        "V-ADMIN-06",
        "disable last active platform admin -> 409 LAST_PLATFORM_ADMIN, A still ACTIVE",
        s,
        "PASS"
        if s == 409
        and "LAST_PLATFORM_ADMIN" in json.dumps(r)
        and st
        and st[0]["status"] == "ACTIVE"
        else "FAIL",
        f"DB={st} {brief(r, 140)}",
    )

    # --- OpenAPI contract ---------------------------------------------------
    try:
        with urllib.request.urlopen(
            urllib.request.Request(BASE + "/v3/api-docs"), timeout=60
        ) as resp:
            spec = json.loads(resp.read().decode("utf-8"))
    except Exception as e:
        spec = {}
        rec("V-OPENAPI-00", "fetch /v3/api-docs", 0, "FAIL", str(e)[:160])

    if spec:
        paths = spec.get("paths", {})
        methods = {"get", "post", "put", "patch", "delete", "head", "options", "trace"}
        api_ops = []
        for path, item in paths.items():
            if not path.startswith("/api/"):
                continue
            for m, op in (item or {}).items():
                if m in methods:
                    api_ops.append((f"{m.upper()} {path}", op or {}))
        required = ["400", "401", "403", "404", "409", "422", "500"]
        missing = []
        for label, op in api_ops:
            responses = op.get("responses", {})
            for st_code in required:
                if st_code not in responses:
                    missing.append(f"{label} lacks {st_code}")
            refs = []
            for resp in responses.values():
                for mt in (resp.get("content", {}) or {}).values():
                    refs.append(((mt.get("schema", {}) or {}).get("$ref", "")))
            if not any("ProblemDetail" in x for x in refs):
                missing.append(f"{label} no ProblemDetail ref")
        rec(
            "V-OPENAPI-01",
            "every /api operation documents 400/401/403/404/409/422/500 + ProblemDetail ref",
            len(api_ops),
            "PASS" if api_ops and not missing else "FAIL",
            f"ops={len(api_ops)} missing={len(missing)} first={missing[:5]}",
        )

        props = set(
            (
                (
                    spec.get("components", {})
                    .get("schemas", {})
                    .get("ProblemDetail", {})
                    or {}
                ).get("properties", {})
                or {}
            ).keys()
        )
        need = {
            "type",
            "title",
            "status",
            "detail",
            "instance",
            "code",
            "messageKey",
            "traceId",
        }
        rec(
            "V-OPENAPI-02",
            "ProblemDetail schema carries code/messageKey/traceId",
            200,
            "PASS" if need.issubset(props) else "FAIL",
            f"props={sorted(props)}",
        )

        r_problems = []
        for prefix in ("/r", "/report"):
            for suffix in (
                "/unavailable",
                "/{token}",
                "/{token}/photo/{derivativeId}",
                "/{token}/video/{derivativeId}",
                "/{token}/pdf",
                "/{token}/vehicle-photo",
            ):
                p = prefix + suffix
                item = paths.get(p)
                if not item:
                    r_problems.append(f"{p} missing")
                    continue
                op = item.get("get", {})
                responses = op.get("responses", {})
                if "200" not in responses:
                    r_problems.append(f"{p} no 200")
                if not p.endswith("/unavailable") and "404" not in responses:
                    r_problems.append(f"{p} no 404")
                if "Public reports" not in (op.get("tags") or []):
                    r_problems.append(f"{p} no Public reports tag")
        page_resp = ((paths.get("/r/{token}", {}) or {}).get("get", {}) or {}).get(
            "responses", {}
        )
        if "503" not in page_resp:
            r_problems.append("/r/{token} no 503")
        rec(
            "V-OPENAPI-03",
            "/r/* + /report/* present, Public reports tag, 404/503 semantics",
            200,
            "PASS" if not r_problems else "FAIL",
            f"problems={r_problems[:6]}",
        )

        raw = json.dumps(spec)
        codes = [
            "BACKFILL_SCOPE_REQUIRED",
            "REASON_REQUIRED",
            "WORKSHOP_DISABLED",
            "MAKER_CHECKER_SELF_APPROVAL",
            "SYNC_CONFLICT",
        ]
        absent = [c for c in codes if c not in raw]
        rec(
            "V-OPENAPI-04",
            "domain codes documented in spec",
            200,
            "PASS" if not absent else "FAIL",
            f"absent={absent}",
        )

        summary = {
            "paths": len(paths),
            "apiOperations": len(api_ops),
            "missingErrorDocs": len(missing),
            "problemDetailProps": sorted(props),
            "publicReportPaths": [
                p for p in paths if p.startswith("/r/") or p.startswith("/report/")
            ],
        }
        print("openapi summary:", json.dumps(summary)[:600])
        R.append(
            {
                "id": "V-OPENAPI-SUMMARY",
                "desc": "spec summary counts",
                "status": 200,
                "verdict": "INFO",
                "note": json.dumps(summary),
            }
        )
finally:
    cleanup()

out_path = os.path.join(
    ROOT, "docs/qa/audit-2026-12/audit2/evidence/fix2/FIX2-verify.json"
)
os.makedirs(os.path.dirname(out_path), exist_ok=True)
with open(out_path, "w", encoding="utf-8") as f:
    json.dump(R, f, indent=2, ensure_ascii=False, default=str)
print("saved", out_path)
fails = [r for r in R if r["verdict"] == "FAIL"]
print(f"done: {len(R)} records, {len(fails)} FAIL")
for r in R:
    print(r["id"], r["verdict"], r["status"])
