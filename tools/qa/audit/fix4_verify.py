import sys, os, re, json, uuid, time

ROOT0 = r"E:\syed_moiz_ali\bitlogix\truereport"
rb_env = {}
for line in open(os.path.join(ROOT0, "server/.env.local"), encoding="utf-8"):
    m = re.match(r"^([^#=]+)=(.*)$", line.strip())
    if m:
        rb_env[m.group(1)] = m.group(2).strip()
os.environ.setdefault("AUDIT_QA_PASSWORD", rb_env.get("DEV_SEED_PASSWORD", ""))

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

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
PHASE = sys.argv[1] if len(sys.argv) > 1 else "prove"
R = []
STATE = {}


def rec(cid, desc, status, verdict, note):
    R.append(
        {"id": cid, "desc": desc, "status": status, "verdict": verdict, "note": note}
    )
    print(f"{cid}: {status} {verdict} {note}")


def as_uuid(v):
    if isinstance(v, bytes):
        return str(uuid.UUID(bytes=v))
    return str(v)


def cleanup_phase():
    p = os.path.join(evdir("fix4"), "pending.json")
    st = json.load(open(p, encoding="utf-8"))
    tid, vid = st["templateId"], st["versionId"]
    tok_b = login("platform.b@truereport.test")["accessToken"]
    s, j, _ = call(
        "POST",
        f"/api/v1/platform/master/templates/{tid}/versions/{vid}/approve",
        token=tok_b,
    )
    rec(
        "C1-CLEAN",
        "second admin approves after screenshot",
        s,
        str(j)[:160],
        "approve as platform.b",
    )
    SQL("SET FOREIGN_KEY_CHECKS=0")
    for t, w in (
        ("content_translation", "entity_id=%s"),
        ("platform_translations", "entity_id=%s"),
        ("platform_template_items", "template_version_id=%s"),
        ("platform_template_categories", "template_version_id=%s"),
        ("platform_template_versions", "id=%s"),
        ("platform_templates", "id=%s"),
        ("platform_change_requests", "entity_id=%s"),
        ("platform_audit_events", "entity_id=%s"),
    ):
        SQL(
            f"DELETE FROM {t} WHERE {w}",
            (vid if "version" in w or "template_version_id" in w else tid,),
        )
    for row in SQL("SELECT id FROM platform_templates WHERE code LIKE 'FX4T%%'") or []:
        oid = as_uuid(row["id"]) if isinstance(row, dict) else as_uuid(list(row.values())[0])
        for tt, ww, vv in (
            ("content_translation", "entity_id", oid),
            ("platform_template_items", "template_version_id IN (SELECT id FROM platform_template_versions WHERE template_id=%s)", oid),
            ("platform_template_categories", "template_version_id IN (SELECT id FROM platform_template_versions WHERE template_id=%s)", oid),
            ("platform_template_versions", "template_id", oid),
            ("platform_templates", "id", oid),
        ):
            if "IN (SELECT" in ww:
                SQL(f"DELETE FROM {tt} WHERE {ww}", (vv,))
            else:
                SQL(f"DELETE FROM {tt} WHERE {ww}=%s", (vv,))
    SQL("SET FOREIGN_KEY_CHECKS=1")
    save("fix4/FIX4-cleanup.json", redact(R))
    print("cleanup done")


if PHASE == "cleanup":
    cleanup_phase()
    sys.exit(0)

# ------------------------------------------------------------------ C1
tok_a = tok("platform")
login_a = login("platform@truereport.test")
admin_a_id = login_a["user"]["id"]
tok_b = login("platform.b@truereport.test")["accessToken"]

seeded = SQL(
    """
    SELECT piv.id AS item_version_id, pi.category_id AS category_id
    FROM platform_item_versions piv
    JOIN platform_items pi ON pi.id = piv.item_id
    WHERE piv.status = 'PUBLISHED' AND pi.status = 'PUBLISHED'
    ORDER BY pi.category_id, pi.stable_code
    LIMIT 1
    """
)
iv_id = (
    as_uuid(seeded[0]["item_version_id"])
    if seeded and "item_version_id" in seeded[0]
    else None
)
if not iv_id:
    # pymysql may return different keys; fall back to positional values
    row = list(seeded[0].values())
    iv_id, cat_id = as_uuid(row[0]), as_uuid(row[1])
else:
    cat_id = as_uuid(seeded[0]["category_id"])

s, template, _ = call(
    "POST",
    "/api/v1/platform/master/templates",
    token=tok_a,
    body={
        "code": "FX4T" + RUN,
        "name": "FIX4 Approvals Template " + RUN,
        "description": "FIX.4 approvals inbox live proof",
        "translations": {
            "name": {"ar": "قالب FIX4"},
            "description": {"ar": "وصف FIX4"},
        },
    },
)
tid = template["id"]
vid = template["versions"][0]["id"]
call(
    "PUT",
    f"/api/v1/platform/master/templates/{tid}/versions/{vid}/categories",
    token=tok_a,
    body={"categories": [{"categoryId": cat_id, "included": True, "sortOrder": 0}]},
)
call(
    "PUT",
    f"/api/v1/platform/master/templates/{tid}/versions/{vid}/items",
    token=tok_a,
    body={
        "items": [
            {
                "categoryId": cat_id,
                "itemVersionId": iv_id,
                "included": True,
                "sortOrder": 0,
            }
        ]
    },
)
for lang in ("es", "fr", "ar"):
    for field in ("name", "description"):
        SQL(
            """
            INSERT INTO content_translation
                (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
            VALUES (%s, 'TEMPLATE', %s, %s, %s, 'Localized FIX4', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
            ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized FIX4', updated_at = CURRENT_TIMESTAMP
            """,
            (str(uuid.uuid4()), tid, field, lang),
        )
s, pub, _ = call(
    "POST",
    f"/api/v1/platform/master/templates/{tid}/versions/{vid}/publish",
    token=tok_a,
    body={},
)
ver = SQL("SELECT status FROM platform_template_versions WHERE id=%s", (vid,))
pending = (ver[0]["status"] == "PENDING_APPROVAL") if ver else False

s2, lst, _ = call(
    "GET", "/api/v1/platform/master/templates?status=PENDING_APPROVAL", token=tok_a
)
entry = next((e for e in (lst or []) if e.get("id") == tid), None)
s3, bogus, _ = call(
    "GET", "/api/v1/platform/master/templates?status=BOGUS", token=tok_a
)
s4, selfapp, _ = call(
    "POST",
    f"/api/v1/platform/master/templates/{tid}/versions/{vid}/approve",
    token=tok_a,
    body={},
)
ok1 = (
    pending
    and entry is not None
    and entry.get("submittedById") == admin_a_id
    and bool(entry.get("submittedBy"))
    and bool(entry.get("submittedAt"))
    and s3 == 400
    and (bogus or {}).get("code") == "INVALID_STATUS_FILTER"
    and s4 == 409
    and (selfapp or {}).get("code") == "MAKER_CHECKER_SELF_APPROVAL"
)
rec(
    "C1-01",
    "approvals filter returns only pending with submitter; bogus filter 400; self-approve 409",
    s2,
    "PASS" if ok1 else "FAIL",
    f"pending={pending} entryBy={entry.get('submittedBy') if entry else None} "
    f"bogus={s3}/{(bogus or {}).get('code')} self={s4}/{(selfapp or {}).get('code')}",
)
STATE.update({"templateId": tid, "versionId": vid, "templateCode": "FX4T" + RUN})

# ------------------------------------------------------------------ C2
tok_w = tok("workshopA")


def raw_get(path, token):
    import urllib.request, urllib.error

    req = urllib.request.Request(BASE + path, method="GET")
    req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()


s, body = raw_get("/api/v1/workshop/delivery/readiness", tok_w)
try:
    readiness = json.loads(body)
except Exception:
    readiness = {}
leak = "@truereport.test" in body or "@" in body
rec(
    "C2-01",
    "readiness surfaces channels + allowlist counts, never addresses",
    s,
    "PASS"
    if s == 200
    and readiness.get("allowlistEnforced") is True
    and isinstance(readiness.get("emailRecipientCount"), int)
    and not leak
    else "FAIL",
    f"enforced={readiness.get('allowlistEnforced')} emailCount={readiness.get('emailRecipientCount')} "
    f"phoneCount={readiness.get('phoneRecipientCount')} emailEnabled={readiness.get('emailEnabled')} leak={leak}",
)

wa = SQL("SELECT id FROM workshops WHERE name='Workshop A'")
wa_id = as_uuid(wa[0]["id"]) if wa else None
pub_jobs = SQL(
    "SELECT id, workshop_id FROM platform_jobs WHERE publication_status='PUBLISHED' LIMIT 50"
)
job_id = next(
    (as_uuid(j["id"]) for j in (pub_jobs or []) if as_uuid(j["workshop_id"]) == wa_id),
    None,
)
STATE["jobId"] = job_id
if job_id:
    s, rj, _ = call(
        "GET", f"/api/v1/workshop/delivery/readiness?jobId={job_id}", token=tok_w
    )
    s2, sent, _ = call(
        "POST",
        f"/api/v1/workshop/jobs/{job_id}/deliveries",
        token=tok_w,
        body={"channel": "EMAIL", "language": "en"},
        headers={"Idempotency-Key": f"fx4-blocked-{RUN}"},
    )
    blocked = s2 == 403 and (sent or {}).get("code") == "RECIPIENT_NOT_ALLOWED"
    rec(
        "C2-02",
        "non-allowlisted recipient blocked at send with served reason",
        s2,
        "PASS" if blocked else "FAIL",
        f"verdict emailAllowed={rj.get('emailRecipientAllowed')} "
        f"send={s2}/{(sent or {}).get('code')} detail={str((sent or {}).get('detail'))[:110]}",
    )
else:
    rec(
        "C2-02",
        "non-allowlisted recipient blocked at send",
        0,
        "SKIP",
        "no published workshop A job found",
    )

# ------------------------------------------------------------------ C3
s, cat, _ = call(
    "POST",
    "/api/v1/platform/master/categories",
    token=tok_a,
    body={"code": "FX4C" + RUN, "name": "Brake pedal wear inspection"},
)
cat_id = cat["id"]
gen_path = f"/api/v1/platform/i18n/content/CATEGORY/{cat_id}/name/es/generate"
s, gen, _ = call("POST", gen_path, token=tok_a, body={})
body_es = (gen or {}).get("body") or ""
aud = SQL(
    "SELECT COUNT(*) c FROM platform_audit_events WHERE action_code='TRANSLATION_GENERATED' AND entity_id=%s",
    (cat_id,),
)
audit_n = aud[0]["c"] if aud else 0
s2, gen2, _ = call("POST", gen_path, token=tok_a, body={})
s3, appr, _ = call(
    "POST",
    f"/api/v1/platform/i18n/content/CATEGORY/{cat_id}/name/review?lang=es",
    token=tok_a,
    body={"action": "APPROVE"},
)
s4, again, _ = call("POST", gen_path, token=tok_a, body={})
ok3 = (
    s == 200
    and gen.get("provider") == "libretranslate"
    and gen.get("origin") == "MACHINE"
    and gen.get("status") == "PENDING_REVIEW"
    and body_es
    and body_es != "Brake pedal wear inspection"
    and "[[es]]" not in body_es
    and audit_n == 1
    and (gen2 or {}).get("body") == body_es
    and s3 == 200
    and (appr or {}).get("status") == "REVIEWED"
    and s4 == 409
    and (again or {}).get("code") == "TRANSLATION_ALREADY_REVIEWED"
)
rec(
    "C3-01",
    "LibreTranslate per-string generate -> PENDING_REVIEW + audit, idempotent, approve, then 409",
    s,
    "PASS" if ok3 else "FAIL",
    f"provider={gen.get('provider')} body={body_es[:80]!r} audit={audit_n} "
    f"approve={s3}/{(appr or {}).get('status')} again={s4}/{(again or {}).get('code')}",
)
SQL("SET FOREIGN_KEY_CHECKS=0")
SQL("DELETE FROM content_translation WHERE entity_id=%s", (cat_id,))
SQL("DELETE FROM platform_translations WHERE entity_id=%s", (cat_id,))
SQL("DELETE FROM platform_audit_events WHERE entity_id=%s", (cat_id,))
SQL("DELETE FROM platform_categories WHERE id=%s", (cat_id,))
SQL("SET FOREIGN_KEY_CHECKS=1")

# ------------------------------------------------------------------ C4
tok_t = tok("techA")
s, jobsj, _ = call("GET", "/api/v1/technician/jobs", token=tok_t)
job_list = (jobsj or {}).get("items") or (jobsj or {}).get("jobs") or []
tjob = None
item = None
for j in job_list:
    jid = j.get("id") or j.get("jobId")
    if not jid:
        continue
    s2, cl, _ = call("GET", f"/api/v1/technician/jobs/{jid}/checklist", token=tok_t)
    items = (cl or {}).get("items") or []
    cand = next((i for i in items if not i.get("assessment")), None)
    if cand:
        tjob, item = jid, cand
        break


def _jpeg(seed):
    import io
    from PIL import Image

    buf = io.BytesIO()
    Image.new("RGB", (1600, 1200), color=(seed % 255, 107, 79)).save(buf, format="JPEG")
    return buf.getvalue()


def _mp4(seed):
    import subprocess, tempfile

    fd, path = tempfile.mkstemp(suffix=".mp4", prefix=f"fx4_{seed}_")
    os.close(fd)
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-f", "lavfi",
         "-i", "testsrc=duration=6:size=1280x720:rate=10",
         "-pix_fmt", "yuv420p", path],
        check=True,
    )
    with open(path, "rb") as f:
        return f.read()


def _sha(b):
    import hashlib

    return hashlib.sha256(b).hexdigest()


def raw(method, path, headers=None, data=None):
    import urllib.request, urllib.error

    req = urllib.request.Request(BASE + path, data=data, method=method)
    for k, v in (headers or {}).items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()
    except Exception as e:
        return 0, str(e).encode()


evidence_ids = []


def add_evidence(code, blob, mime, typ, width, height, duration_ms=None):
    init = {
        "type": typ,
        "mime": mime,
        "bytes": len(blob),
        "sha256": _sha(blob),
        "capturedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "captureSource": "CAMERA",
        "deviceId": "fx4-live-driver",
        "width": width,
        "height": height,
    }
    if duration_ms is not None:
        init["durationMs"] = duration_ms
    s, inited, _ = call(
        "POST", f"/api/v1/technician/jobs/{tjob}/items/{code}/evidence/init",
        token=tok_t, body=init,
    )
    ev = inited.get("id") if isinstance(inited, dict) else None
    if not ev:
        return s
    evidence_ids.append(ev)
    ps, pb = raw(
        "PUT",
        f"/api/v1/technician/jobs/{tjob}/items/{code}/evidence/{ev}/content",
        {"Authorization": "Bearer " + tok_t, "Content-Type": "application/octet-stream"},
        blob,
    )
    if ps != 200:
        return ps
    s3, r3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{tjob}/items/{code}/evidence/{ev}/complete",
        token=tok_t, body={"captionEn": "fx4 live evidence"},
    )
    return s3


def assess_payload(result, base, rev, measure, severity=None):
    indexes = item.get("multiPointIndexes") or [None]
    unit = item.get("measurementUnit") or "mm"
    fields = item.get("issueFields") or []
    has_meas_field = any(f.get("fieldCode") == "MEASUREMENT" for f in fields)
    wants_meas = bool(item.get("measurementBands")) or has_meas_field or bool(item.get("measurementUnit"))
    issue_values = []
    for f in fields:
        code = f.get("fieldCode")
        if code == "MEASUREMENT":
            continue
        required = result in (f.get("requiredForStatuses") or []) or f.get("required") is True
        if not required:
            continue
        allowed = f.get("allowedOptionCodes") or [
            o.get("code") for o in (f.get("options") or [])
        ]
        if not allowed:
            continue
        pick = "MODERATE" if code == "SEVERITY" and "MODERATE" in allowed else allowed[0]
        issue_values.append({"fieldCode": code, "optionValueCode": pick})
    measurements = []
    if wants_meas:
        for ix in indexes:
            m = {"fieldCode": "MEASUREMENT", "numericValue": measure, "unitCode": unit}
            if ix is not None:
                m["valueIndex"] = ix
            measurements.append(m)
            if has_meas_field:
                issue_values.append(dict(m))
    body = {
        "resultCode": result,
        "baseVersion": base,
        "clientRevision": rev,
        "measurements": measurements,
        "issueValues": issue_values,
    }
    if severity and any(f.get("fieldCode") == "SEVERITY" for f in fields):
        body["severityCode"] = severity
    return body


if tjob and item:
    code = item["itemCode"]
    path = f"/api/v1/technician/jobs/{tjob}/items/{code}"
    e1 = add_evidence(code, _jpeg(11), "image/jpeg", "PHOTO", 1600, 1200)
    e2 = add_evidence(code, _jpeg(23), "image/jpeg", "PHOTO", 1600, 1200)
    e3 = add_evidence(code, _mp4(7), "video/mp4", "VIDEO", 1280, 720, duration_ms=6000)
    s1, r1, _ = call("PUT", path, token=tok_t, body=assess_payload("NO_ISSUE_OBSERVED", 0, 1, 8))
    ver1 = ((r1 or {}).get("assessment") or {}).get("version") or 1
    s2, r2, _ = call(
        "PUT", path, token=tok_t,
        body=assess_payload("ATTENTION_RECOMMENDED", ver1, 2, 4),
    )
    # Stale submit goes through the batch sync endpoint (the drain path):
    # it answers 200 with conflicts[] carrying BOTH payloads, which is what
    # the technician diff card renders.
    mut = assess_payload("DEFECT_FOUND", ver1, 3, 2, severity="MAJOR")
    mut["idempotencyKey"] = f"fx4-stale-{RUN}"
    mut["itemCode"] = code
    s3, r3, _ = call(
        "POST", f"/api/v1/technician/jobs/{tjob}/sync", token=tok_t,
        body={"clientRevision": 3, "mutations": [mut]},
    )
    conflicts = (r3 or {}).get("conflicts") or []
    conf = conflicts[0] if conflicts else {}

    def _pj(v):
        try:
            return json.loads(v) if isinstance(v, str) else (v or {})
        except Exception:
            return {}

    srv = _pj(conf.get("serverPayloadJson"))
    cli = _pj(conf.get("clientPayloadJson"))
    ok4 = (
        s3 == 200
        and srv.get("resultCode") == "ATTENTION_RECOMMENDED"
        and cli.get("resultCode") == "DEFECT_FOUND"
    )
    rec(
        "C4-01",
        "stale-base batch sync returns conflicts[] with server+client payloads",
        s3,
        "PASS" if ok4 else "FAIL",
        f"evidence={e1}/{e2}/{e3} v1={s1} v2={s2} sync={s3} "
        f"server={srv.get('resultCode')} client={cli.get('resultCode')} "
        f"resp={json.dumps(r3, default=str)[:220]}",
    )
    STATE.update({"techJobId": tjob, "techItemCode": code, "c4Response": r3})
    SQL("SET FOREIGN_KEY_CHECKS=0")
    SQL(
        "DELETE FROM platform_assessment_issue_values WHERE assessment_id IN "
        "(SELECT id FROM platform_assessments WHERE job_id=%s AND item_code=%s)",
        (tjob, code),
    )
    SQL(
        "DELETE FROM platform_assessment_measurements WHERE assessment_id IN "
        "(SELECT id FROM platform_assessments WHERE job_id=%s AND item_code=%s)",
        (tjob, code),
    )
    SQL("DELETE FROM platform_assessments WHERE job_id=%s AND item_code=%s", (tjob, code))
    SQL("DELETE FROM platform_sync_conflicts WHERE job_id=%s AND item_code=%s", (tjob, code))
    for ev in evidence_ids:
        rows = SQL("SELECT normalized_key k FROM platform_evidence_assets WHERE id=%s", (ev,)) or []
        for row in rows:
            k = row.get("k")
            if k:
                fp = os.path.join(ROOT, "server/.truereport-storage", k)
                try:
                    if os.path.exists(fp):
                        os.remove(fp)
                except Exception:
                    pass
        SQL("DELETE FROM platform_evidence_assets WHERE id=%s", (ev,))
    SQL("SET FOREIGN_KEY_CHECKS=1")
else:
    rec("C4-01", "stale-base submit answers 409 SYNC_CONFLICT", 0, "SKIP", "no unassessed item on tech jobs")

save("fix4/FIX4-verify.json", redact(R))
with open(os.path.join(evdir("fix4"), "pending.json"), "w", encoding="utf-8") as f:
    json.dump(STATE, f, indent=2)
print(
    "evidence written; pending template left for screenshot:", STATE.get("templateCode")
)
