import sys, os, re, json, uuid, hashlib, time, subprocess, tempfile
import urllib.request, urllib.error, io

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


def raw(method, path, headers=None, data=None):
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
PW_B = "Fx3Live#" + RUN + "X9"
ADMIN_E = f"qa.fx3live.admin.{RUN}@truereport.test"
TECH_E = f"qa.fx3live.tech.{RUN}@truereport.test"

R = []
job_id = None
category_id = None
item_id = None
version_id = None
field_id = None
link_job_id = None
created_users = []


def rec(cid, desc, status, verdict, note):
    R.append(
        {"id": cid, "desc": desc, "status": status, "verdict": verdict, "note": note}
    )
    print(f"{cid}: {status} {verdict} {note}")


def jpeg(seed):
    from PIL import Image

    buf = io.BytesIO()
    Image.new("RGB", (640, 480), color=(seed % 255, 107, 79)).save(buf, format="JPEG")
    return buf.getvalue()


def mp4(seed):
    fd, path = tempfile.mkstemp(suffix=".mp4", prefix=f"fx3_{seed}_")
    os.close(fd)
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-f",
            "lavfi",
            "-i",
            "testsrc=duration=6:size=320x240:rate=10",
            "-vf",
            f"hue=h={seed * 37 % 360}",
            "-pix_fmt",
            "yuv420p",
            path,
        ],
        check=True,
    )
    with open(path, "rb") as f:
        return f.read()


def sha(b):
    return hashlib.sha256(b).hexdigest()


def add_evidence(tok, code, blob, mime, typ, width, height, duration_ms=None):
    init = {
        "type": typ,
        "mime": mime,
        "bytes": len(blob),
        "sha256": sha(blob),
        "capturedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "captureSource": "CAMERA",
        "deviceId": "fx3-live-driver",
        "width": width,
        "height": height,
    }
    if duration_ms is not None:
        init["durationMs"] = duration_ms
    s, inited, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{job_id}/items/{code}/evidence/init",
        token=tok,
        body=init,
    )
    ev = inited.get("id") if isinstance(inited, dict) else None
    if not ev:
        return s, inited
    ps, pb = raw(
        "PUT",
        f"/api/v1/technician/jobs/{job_id}/items/{code}/evidence/{ev}/content",
        {"Authorization": "Bearer " + tok, "Content-Type": "application/octet-stream"},
        blob,
    )
    if ps != 200:
        return ps, pb[:200]
    s3, r3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{job_id}/items/{code}/evidence/{ev}/complete",
        token=tok,
        body={"captionEn": "fx3 live evidence"},
    )
    return s3, r3


def assess_body(item, result, measure):
    indexes = item.get("multiPointIndexes") or [None]
    unit = item.get("measurementUnit") or "MM"
    fields = item.get("issueFields") or []
    has_meas_field = any(f.get("fieldCode") == "MEASUREMENT" for f in fields)
    issue_values = []
    for f in fields:
        code = f.get("fieldCode")
        if code == "MEASUREMENT":
            continue
        required = (
            result in (f.get("requiredForStatuses") or []) or f.get("required") is True
        )
        if not required:
            continue
        allowed = f.get("allowedOptionCodes") or [
            o.get("code") for o in (f.get("options") or [])
        ]
        if not allowed:
            continue
        pick = allowed[0]
        if code == "SEVERITY" and "MODERATE" in allowed:
            pick = "MODERATE"
        issue_values.append({"fieldCode": code, "optionValueCode": pick})
    measurements = []
    for ix in indexes:
        m = {"fieldCode": "MEASUREMENT", "numericValue": measure, "unitCode": unit}
        if ix is not None:
            m["valueIndex"] = ix
        measurements.append(m)
        if has_meas_field:
            issue_values.append(dict(m))
    return {
        "resultCode": result,
        "baseVersion": 0,
        "clientRevision": 1,
        "measurements": measurements,
        "issueValues": issue_values,
    }


def put_assess(tok, item, result, measure):
    return call(
        "PUT",
        f"/api/v1/technician/jobs/{job_id}/items/{item['itemCode']}",
        token=tok,
        body=assess_body(item, result, measure),
    )


def cleanup():
    try:
        SQL("SET FOREIGN_KEY_CHECKS=0")
        if job_id:
            keys = (
                SQL(
                    "SELECT normalized_key k FROM platform_evidence_assets WHERE job_id=%s",
                    (job_id,),
                )
                or []
            )
            for row in keys:
                k = row.get("k")
                if k:
                    p = os.path.join(ROOT, "server/.truereport-storage", k)
                    try:
                        if os.path.exists(p):
                            os.remove(p)
                    except Exception:
                        pass
            for t in (
                "delivery_requests",
                "platform_assessments",
                "platform_evidence_assets",
                "platform_job_approvals",
                "platform_job_assignments",
                "platform_job_checklists",
                "platform_job_media",
                "platform_job_results",
                "platform_job_signatures",
                "platform_job_status_history",
                "platform_public_links",
                "platform_report_versions",
                "platform_sync_conflicts",
            ):
                SQL(f"DELETE FROM {t} WHERE job_id=%s", (job_id,))
            SQL("DELETE FROM platform_jobs WHERE id=%s", (job_id,))
        for email in created_users:
            SQL(
                "DELETE FROM workshop_memberships WHERE user_id IN (SELECT id FROM users WHERE email_normalized=%s)",
                (email,),
            )
            SQL(
                "DELETE FROM totp_recovery_codes WHERE user_id IN (SELECT id FROM users WHERE email_normalized=%s)",
                (email,),
            )
            SQL(
                "DELETE FROM refresh_tokens WHERE user_id IN (SELECT id FROM users WHERE email_normalized=%s)",
                (email,),
            )
            SQL("DELETE FROM users WHERE email_normalized=%s", (email,))
        if field_id:
            SQL("DELETE FROM content_translation WHERE entity_id=%s", (field_id,))
            SQL("DELETE FROM platform_translations WHERE entity_id=%s", (field_id,))
        if version_id:
            SQL(
                "DELETE FROM platform_issue_field_options WHERE issue_field_id IN "
                "(SELECT id FROM platform_issue_fields WHERE item_version_id=%s)",
                (version_id,),
            )
            SQL(
                "DELETE FROM platform_issue_fields WHERE item_version_id=%s",
                (version_id,),
            )
            SQL("DELETE FROM content_translation WHERE entity_id=%s", (version_id,))
            SQL("DELETE FROM platform_translations WHERE entity_id=%s", (version_id,))
            SQL("DELETE FROM platform_item_versions WHERE id=%s", (version_id,))
        if item_id:
            SQL("DELETE FROM platform_audit_events WHERE entity_id=%s", (item_id,))
            SQL("DELETE FROM platform_items WHERE id=%s", (item_id,))
        if category_id:
            SQL("DELETE FROM content_translation WHERE entity_id=%s", (category_id,))
            SQL("DELETE FROM platform_translations WHERE entity_id=%s", (category_id,))
            SQL("DELETE FROM platform_audit_events WHERE entity_id=%s", (category_id,))
            SQL("DELETE FROM platform_categories WHERE id=%s", (category_id,))
        if link_job_id:
            SQL("DELETE FROM platform_public_links WHERE job_id=%s", (link_job_id,))
            SQL("DELETE FROM platform_report_versions WHERE job_id=%s", (link_job_id,))
            SQL("DELETE FROM platform_jobs WHERE id=%s", (link_job_id,))
        SQL("SET FOREIGN_KEY_CHECKS=1")
        print("cleanup done")
    except Exception as e:
        print("cleanup error", str(e)[:200])


try:
    plat = tok("platform")

    # --- Multipart envelope (Commit 3) --------------------------------------
    multi_cases = [
        (
            "V-MULTI-01",
            "malformed multipart (no boundary) -> 400 BAD_MULTIPART",
            "multipart/form-data",
            b"not-a-multipart-body",
            400,
            "BAD_MULTIPART",
        ),
        (
            "V-MULTI-02",
            "JSON {} to guide-images -> 400 BAD_MULTIPART",
            "application/json",
            b"{}",
            400,
            "BAD_MULTIPART",
        ),
        (
            "V-MULTI-03",
            "missing file part -> 400 BAD_MULTIPART",
            "multipart/form-data; boundary=----fx3missing",
            b"------fx3missing--\r\n",
            400,
            "BAD_MULTIPART",
        ),
    ]
    for cid, desc, ctype, body, want_status, want_code in multi_cases:
        st, raw_body = raw(
            "POST",
            "/api/v1/platform/master/guide-images",
            {"Authorization": "Bearer " + plat, "Content-Type": ctype},
            body,
        )
        text = raw_body.decode("utf-8", "replace")
        ok = (
            st == want_status
            and f'"code":"{want_code}"' in text.replace(" ", "")
            and "timestamp" not in text
            and "traceId" in text
        )
        rec(cid, desc, st, "PASS" if ok else "FAIL", text[:180])

    boundary = "----fx3big"
    payload = b"a" * 1_500_000
    big = (
        (
            f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="big.png"\r\n'
            f"Content-Type: image/png\r\n\r\n"
        ).encode()
        + payload
        + f"\r\n--{boundary}--\r\n".encode()
    )
    st, raw_body = raw(
        "POST",
        "/api/v1/platform/master/guide-images",
        {
            "Authorization": "Bearer " + plat,
            "Content-Type": f"multipart/form-data; boundary={boundary}",
        },
        big,
    )
    text = raw_body.decode("utf-8", "replace")
    rec(
        "V-MULTI-04",
        "oversized upload -> 413 UPLOAD_TOO_LARGE envelope",
        st,
        "PASS"
        if st == 413 and '"code":"UPLOAD_TOO_LARGE"' in text.replace(" ", "")
        else "FAIL",
        text[:180],
    )

    # --- Aggregation + create-time translations (Commit 4) -------------------
    s, cat, _ = call(
        "POST",
        "/api/v1/platform/master/categories",
        token=plat,
        body={
            "code": "FX3LIVE" + RUN,
            "name": "FX3 Live Category",
            "nameAr": "فئة FX3 مباشر",
            "translations": {"name": {"es": "Categoría FX3", "fr": "Catégorie FX3"}},
        },
    )
    category_id = cat.get("id") if isinstance(cat, dict) else None
    rows = (
        SQL(
            "SELECT lang, status FROM content_translation WHERE entity_type='CATEGORY' "
            "AND entity_id=%s AND field_name='name' ORDER BY lang",
            (category_id,),
        )
        if category_id
        else []
    )
    by_lang = {r["lang"]: r["status"] for r in rows or []}
    rec(
        "V-TRANS-01",
        "category create-time ar/es/fr rows persist PENDING_REVIEW",
        s,
        "PASS"
        if s == 201
        and by_lang.get("ar") == "PENDING_REVIEW"
        and by_lang.get("es") == "PENDING_REVIEW"
        and by_lang.get("fr") == "PENDING_REVIEW"
        else "FAIL",
        f"rows={by_lang}",
    )

    s, queue, _ = call(
        "GET",
        "/api/v1/platform/i18n/content/review"
        "?lang=ar&state=PENDING_REVIEW&entityType=CATEGORY&size=50",
        token=plat,
    )
    desk = isinstance(queue, list) and any(
        q.get("entityId") == category_id and q.get("field") == "name" for q in queue
    )
    rec(
        "V-TRANS-02",
        "desk queue shows create-time ar row",
        s,
        "PASS" if desk else "FAIL",
        f"queueType={type(queue).__name__}",
    )

    if category_id:
        s, item_resp, _ = call(
            "POST",
            "/api/v1/platform/master/items",
            token=plat,
            body={
                "stableCode": "FX3-LIVE-" + RUN,
                "categoryId": category_id,
                "label": "FX3 Live Label",
                "instruction": "FX3 Live Instruction",
                "standardSpec": "FX3 live spec",
                "sampleData": False,
                "labelAr": "ملصق FX3 مباشر",
                "instructionAr": "تعليمات FX3 مباشر",
                "standardSpecAr": "مواصفة FX3 مباشر",
                "translations": {"label": {"es": "Etiqueta FX3"}},
                "resultOptions": ["NO_ISSUE_OBSERVED", "DEFECT_FOUND"],
            },
        )
        if (
            isinstance(item_resp, dict)
            and item_resp.get("item")
            and item_resp.get("versions")
        ):
            item_id = item_resp["item"]["id"]
            version_id = item_resp["versions"][0]["id"]
        irows = (
            SQL(
                "SELECT field_name, lang, status FROM content_translation "
                "WHERE entity_type='ITEM' AND entity_id=%s ORDER BY field_name, lang",
                (version_id,),
            )
            if version_id
            else []
        )
        ikeys = {(r["field_name"], r["lang"]): r["status"] for r in irows or []}
        rec(
            "V-TRANS-03",
            "item create-time rows persist (label ar/es, instruction ar, standardSpec ar)",
            s,
            "PASS"
            if s == 201
            and ikeys.get(("label", "ar")) == "PENDING_REVIEW"
            and ikeys.get(("label", "es")) == "PENDING_REVIEW"
            and ikeys.get(("instruction", "ar")) == "PENDING_REVIEW"
            and ikeys.get(("standardSpec", "ar")) == "PENDING_REVIEW"
            else "FAIL",
            f"rows={ikeys}",
        )

        if item_id and version_id:
            s, fields_resp, _ = call(
                "PUT",
                f"/api/v1/platform/master/items/{item_id}/versions/{version_id}/issue-fields",
                token=plat,
                body={
                    "fields": [
                        {
                            "fieldCode": "SEVERITY",
                            "label": "Severity",
                            "inputType": "TEXT",
                            "required": False,
                            "requiredForStatuses": [],
                            "sortOrder": 0,
                            "allowedValues": [],
                        }
                    ]
                },
            )
            if isinstance(fields_resp, list) and fields_resp:
                field_id = fields_resp[0].get("id")
            s, pub, _ = call(
                "POST",
                f"/api/v1/platform/master/items/{item_id}/versions/{version_id}/publish",
                token=plat,
            )
            issues = (
                pub.get("translationIssues") or pub.get("errors") or []
                if isinstance(pub, dict)
                else []
            )
            types = {i.get("entityType") for i in issues if isinstance(i, dict)}
            states_ok = all(i.get("state") for i in issues if isinstance(i, dict))
            rec(
                "V-AGG-01",
                "item publish -> one 409 aggregating ITEM+ISSUE_FIELD with state",
                s,
                "PASS"
                if s == 409
                and isinstance(pub, dict)
                and pub.get("code") == "TRANSLATION_REVIEW_REQUIRED"
                and len(issues) >= 3
                and "ITEM" in types
                and "ISSUE_FIELD" in types
                and states_ok
                else "FAIL",
                f"issues={len(issues)} types={types} sample={brief(issues[:2], 220)}",
            )

    # --- Drain wire proof + minVideos (Commits 1+2) --------------------------
    workshops = call("GET", "/api/v1/platform/workshops", token=plat)[1]
    workshop_b = next(w["id"] for w in workshops if w.get("name") == "Workshop B")
    s, adm, _ = call(
        "POST",
        "/api/v1/platform/users",
        token=plat,
        body={
            "email": ADMIN_E,
            "displayName": "FX3 Live Admin",
            "temporaryPassword": PW_B,
            "role": "WORKSHOP_ADMIN",
            "workshopId": workshop_b,
        },
        headers={"Idempotency-Key": "fx3-live-admin-" + RUN},
    )
    created_users.append(ADMIN_E)
    adm_tok = login(ADMIN_E, PW_B)["accessToken"]
    s, tech_created, _ = call(
        "POST",
        "/api/v1/workshop/technicians",
        token=adm_tok,
        body={
            "email": TECH_E,
            "displayName": "FX3 Live Tech",
            "initialPassword": PW_B,
        },
        headers={"Idempotency-Key": "fx3-live-tech-" + RUN},
    )
    created_users.append(TECH_E)
    tech_tok = login(TECH_E, PW_B)["accessToken"]
    tech_id = tech_created.get("userId") if isinstance(tech_created, dict) else None

    s, tpl_list, _ = call(
        "GET", "/api/v1/workshop/template-versions/available", token=adm_tok
    )
    template_version_id = (
        tpl_list[0]["versionId"] if isinstance(tpl_list, list) and tpl_list else None
    )
    s, created_job, _ = call(
        "POST",
        "/api/v1/workshop/jobs",
        token=adm_tok,
        body={
            "templateVersionId": template_version_id,
            "customerName": "FX3 Owner",
            "customerPhone": "+971500000099",
            "customerEmail": "fx3live@truereport.test",
            "vehicleVin": ("9BWZZZ377" + RUN + "VT123456")[:17].upper(),
            "vehicleMake": "Toyota",
            "vehicleModel": "Yaris",
            "vehicleYear": 2022,
            "vehiclePlate": "FX3-" + RUN[:4].upper(),
            "odometerValue": 10,
            "odometerUnit": "KM",
            "transmission": "AUTOMATIC",
            "fuelType": "PETROL",
            "preferredLanguage": "en",
            "assignedTechnicianId": tech_id,
        },
    )
    job_id = created_job.get("id") if isinstance(created_job, dict) else None
    s, acc, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{job_id}/accept",
        token=tech_tok,
        body={"version": created_job.get("version")},
    )
    # Persist snapshot, then rewrite published rules for three items.
    call("GET", f"/api/v1/technician/jobs/{job_id}/checklist", token=tech_tok)
    snap_rows = SQL(
        "SELECT snapshot_json sj FROM platform_job_checklists WHERE job_id=%s",
        (job_id,),
    )
    if snap_rows:
        snap = json.loads(snap_rows[0]["sj"])
        for entry in snap.get("itemConfigs", []):
            code = entry.get("item", {}).get("itemCode")
            for rule in entry.get("evidenceRules", []):
                if code == "BRK-PAD-01" and rule.get("resultCode") == "DEFECT_FOUND":
                    rule["minPhotos"] = 2
                    rule["minVideos"] = 0
                elif (
                    code == "TYRE-SET-01"
                    and rule.get("resultCode") == "ATTENTION_RECOMMENDED"
                ):
                    rule["minPhotos"] = 0
                    rule["minVideos"] = 0
                    rule["requiredEvidenceType"] = None
                elif code == "ENG-OIL-01" and rule.get("resultCode") == "DEFECT_FOUND":
                    rule["minPhotos"] = 2
                    rule["minVideos"] = 1
        SQL(
            "UPDATE platform_job_checklists SET snapshot_json=%s WHERE job_id=%s",
            (json.dumps(snap), job_id),
        )

    s, cl, _ = call(
        "GET", f"/api/v1/technician/jobs/{job_id}/checklist", token=tech_tok
    )
    items = (
        {it["itemCode"]: it for it in (cl.get("items") or [])}
        if isinstance(cl, dict)
        else {}
    )

    # Drain-shaped evidence uploads (octet-stream PUT) + assessment save.
    add_evidence(tech_tok, "BRK-PAD-01", jpeg(11), "image/jpeg", "PHOTO", 640, 480)
    add_evidence(tech_tok, "BRK-PAD-01", jpeg(12), "image/jpeg", "PHOTO", 640, 480)
    s, r, _ = put_assess(tech_tok, items["BRK-PAD-01"], "DEFECT_FOUND", 2.0)
    ev_rows = SQL(
        "SELECT COUNT(*) n FROM platform_evidence_assets WHERE job_id=%s "
        "AND item_code='BRK-PAD-01' AND status='VERIFIED'",
        (job_id,),
    )
    rec(
        "V-DRAIN-01",
        "drain uploads (octet-stream) + DEFECT assess with minVideos=0 accepted",
        s,
        "PASS" if s == 200 and ev_rows and ev_rows[0]["n"] == 2 else "FAIL",
        f"verifiedEvidence={ev_rows} resp={brief(r, 140)}",
    )

    s, r, _ = put_assess(tech_tok, items["TYRE-SET-01"], "ATTENTION_RECOMMENDED", 4.0)
    rec(
        "V-MINVID-01",
        "all-zero rule accepts assessment with no evidence",
        s,
        "PASS" if s == 200 else "FAIL",
        brief(r, 140),
    )

    add_evidence(tech_tok, "ENG-OIL-01", jpeg(21), "image/jpeg", "PHOTO", 640, 480)
    add_evidence(tech_tok, "ENG-OIL-01", jpeg(22), "image/jpeg", "PHOTO", 640, 480)
    s, r, _ = put_assess(tech_tok, items["ENG-OIL-01"], "DEFECT_FOUND", 2.0)
    fields = (
        r.get("fieldErrors") or r.get("errors") or [] if isinstance(r, dict) else []
    )
    has_videos = any(f.get("field") == "videos" for f in fields if isinstance(f, dict))
    rec(
        "V-MINVID-02",
        "minVideos=1 without video -> 422 videos-field issue",
        s,
        "PASS" if s == 422 and has_videos else "FAIL",
        brief(r, 220),
    )

    add_evidence(tech_tok, "ENG-OIL-01", mp4(23), "video/mp4", "VIDEO", 320, 240, 6000)
    s, r, _ = put_assess(tech_tok, items["ENG-OIL-01"], "DEFECT_FOUND", 2.0)
    rec(
        "V-MINVID-03",
        "adding the video satisfies the published rule",
        s,
        "PASS" if s == 200 else "FAIL",
        brief(r, 140),
    )

    # --- 410/404 link semantics (Commit 5) -----------------------------------
    snap_rows = SQL(
        "SELECT snapshot_json sj, customer_name cn, customer_phone cp, "
        "vehicle_vin vv, vehicle_plate vp FROM platform_report_versions v "
        "JOIN platform_jobs j ON j.id = v.job_id ORDER BY v.created_at DESC LIMIT 1"
    )
    if snap_rows:
        snapshot_json = snap_rows[0]["sj"]
        link_job_id = str(uuid.uuid4())
        enc = snap_rows[0]
        tpl_id = SQL("SELECT id FROM platform_template_versions LIMIT 1")[0]["id"]
        SQL(
            "INSERT INTO platform_jobs (id, workshop_id, reference, status, review_status, "
            "publication_status, template_version_id, assigned_technician_id, customer_name, "
            "customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate, "
            "odometer_value, odometer_unit, transmission, fuel_type, consent_granted, created_by, "
            "created_at, updated_at) VALUES (%s,%s,%s,'PUBLISHED','APPROVED','PUBLISHED',%s,%s,"
            "%s,%s,%s,'Toyota','Yaris',2022,%s,100,'KM','AUTOMATIC','PETROL',TRUE,%s,"
            "UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))",
            (
                link_job_id,
                str(uuid.uuid4()),
                "FX3-LINK-" + RUN[:8],
                str(tpl_id),
                str(uuid.uuid4()),
                enc["cn"],
                enc["cp"],
                enc["vv"],
                enc["vp"],
                str(uuid.uuid4()),
            ),
        )
        link_version_id = str(uuid.uuid4())
        snap_hash = hashlib.sha256(snapshot_json.encode()).hexdigest()
        SQL(
            "INSERT INTO platform_report_versions (id, job_id, version_no, snapshot_json, "
            "snapshot_hash, created_by, created_at) VALUES (%s,%s,1,%s,%s,%s,UTC_TIMESTAMP(6))",
            (link_version_id, link_job_id, snapshot_json, snap_hash, str(uuid.uuid4())),
        )

        def insert_link(token):
            lid = str(uuid.uuid4())
            SQL(
                "INSERT INTO platform_public_links (id, job_id, report_version_id, token_hash, "
                "token_encrypted, status, pdf_download_enabled, activated_at, expires_at, "
                "created_at, updated_at, version) VALUES (%s,%s,%s,%s,'x','ACTIVE',1,"
                "UTC_TIMESTAMP(6),DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 30 DAY),"
                "UTC_TIMESTAMP(6),UTC_TIMESTAMP(6),0)",
                (
                    lid,
                    link_job_id,
                    link_version_id,
                    hashlib.sha256(token.encode()).hexdigest(),
                ),
            )
            return lid

        token1 = "fx3-live-token-" + RUN + "-one"
        link1 = insert_link(token1)
        st, body = raw("GET", f"/r/{token1}")
        st_pdf, _b = raw("GET", f"/r/{token1}/pdf")
        rec(
            "V-LINK-01",
            "active link page+pdf -> 200",
            f"{st}/{st_pdf}",
            "PASS" if st == 200 and st_pdf == 200 else "FAIL",
            body[:120].decode("utf-8", "replace"),
        )

        st, body = raw("GET", "/r/fx3-unknown-token-does-not-exist")
        text = body.decode("utf-8", "replace")
        rec(
            "V-LINK-02",
            "unknown token -> 404 unavailable page",
            st,
            "PASS" if st == 404 and "This link is unavailable" in text else "FAIL",
            text[:140],
        )

        SQL("UPDATE platform_public_links SET status='REVOKED' WHERE id=%s", (link1,))
        st, body = raw("GET", f"/r/{token1}")
        text = body.decode("utf-8", "replace")
        st_pdf, pdf_body = raw("GET", f"/r/{token1}/pdf")
        rec(
            "V-LINK-03",
            "revoked token -> 410 gone page, pdf bodyless 410",
            f"{st}/{st_pdf}",
            "PASS"
            if st == 410
            and "no longer available" in text
            and "Ask the workshop for a new link" in text
            and st_pdf == 410
            and len(pdf_body) == 0
            else "FAIL",
            text[:160],
        )

        token2 = "fx3-live-token-" + RUN + "-two"
        link2 = insert_link(token2)
        st, body = raw("GET", f"/r/{token2}")
        rec(
            "V-LINK-04",
            "rotated/new token -> 200",
            st,
            "PASS" if st == 200 else "FAIL",
            body[:100].decode("utf-8", "replace"),
        )

        SQL(
            "UPDATE platform_public_links SET expires_at=DATE_SUB(UTC_TIMESTAMP(6),INTERVAL 1 SECOND) "
            "WHERE id=%s",
            (link2,),
        )
        st, body = raw("GET", f"/r/{token2}")
        rec(
            "V-LINK-05",
            "expired token -> 410",
            st,
            "PASS" if st == 410 else "FAIL",
            body[:120].decode("utf-8", "replace"),
        )
    else:
        rec(
            "V-LINK-00",
            "seeded snapshot for link fixture",
            0,
            "FAIL",
            "no platform_report_versions rows",
        )
finally:
    cleanup()

out_path = os.path.join(
    ROOT, "docs/qa/audit-2026-12/audit2/evidence/fix3/FIX3-verify.json"
)
os.makedirs(os.path.dirname(out_path), exist_ok=True)
with open(out_path, "w", encoding="utf-8") as f:
    json.dump(R, f, indent=2, ensure_ascii=False, default=str)
print("saved", out_path)
fails = [r for r in R if r["verdict"] == "FAIL"]
print(f"done: {len(R)} records, {len(fails)} FAIL")
for r in R:
    print(r["id"], r["verdict"], r["status"])
