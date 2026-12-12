import sys, os, re, json, hashlib, datetime, urllib.request, urllib.error, base64, zlib, struct, time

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


def C(cid, surface, desc, method, path, role, body=None, headers=None):
    token = T(role) if role else None
    s, r, ms = call(method, path, token=token, body=body, headers=headers)
    if s == 401 and role:
        s, r, ms = call(method, path, token=refresh(role), body=body, headers=headers)
    CASES.append(
        {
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
    )
    print(f"{cid} [{surface}] {method} {path} -> {s} {brief(r, 180)}")
    return s, r


def verdict(cid, ok, note=""):
    for c in CASES:
        if c["id"] == cid:
            c["verdict"] = ok
            c["note"] = note
    print(f"  verdict {cid}: {ok} {note}")


S3 = (
    json.load(open(os.path.join(EV, "audit2/B-state-part3.json"), encoding="utf-8"))
    if os.path.exists(os.path.join(EV, "audit2/B-state-part3.json"))
    else {}
)
S1 = json.load(open(os.path.join(EV, "audit2/B-state-part1.json"), encoding="utf-8"))
S2 = json.load(open(os.path.join(EV, "audit2/B-state-part2.json"), encoding="utf-8"))
jobA = S3.get("jobA")
techid = S1.get("tech")
catid = S1.get("cat")
itemid = S1.get("item")
print("continuing jobA=", jobA, "tech=", techid, "cat=", catid)
# checklist snapshot DB check (binary vs varchar probe)
print(
    "checklist varchar:",
    SQL("SELECT COUNT(*) n FROM platform_job_checklists WHERE job_id=%s", (jobA,)),
)
print(
    "checklist binary:",
    SQL(
        "SELECT COUNT(*) n FROM platform_job_checklists WHERE job_id=UNHEX(REPLACE(%s,'-',''))",
        (jobA,),
    ),
)
print(
    "job row:",
    SQL("SELECT status,vehicle_plate FROM platform_jobs WHERE id=%s", (jobA,)),
)


def rawcall(method, path, token, data, ctype):
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token)
    if ctype:
        req.add_header("Content-Type", ctype)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()


def add_ev(et, jobid, itemcode, label, filename, etype, mime, caption, duration=None):
    data = open(f"{IMG_SRC}\\{filename}", "rb").read()
    sha = hashlib.sha256(data).hexdigest()
    body = {
        "type": etype,
        "mime": mime,
        "bytes": len(data),
        "sha256": sha,
        "capturedAt": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "captureSource": "FILE",
        "deviceId": "A2-DEVICE",
        "captionEn": caption,
    }
    if etype == "PHOTO":
        body.update({"width": 1920, "height": 1080})
    if duration:
        body["durationMs"] = duration
    s, j, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{jobid}/items/{itemcode}/evidence/init",
        token=et,
        body=body,
    )
    eid = j.get("id") if isinstance(j, dict) else None
    print(f"  ev {label} init {s} id={eid}")
    if eid:
        s2, b = rawcall(
            "PUT",
            f"/api/v1/technician/jobs/{jobid}/items/{itemcode}/evidence/{eid}/content",
            et,
            data,
            "application/octet-stream",
        )
        s3, j3, _ = call(
            "POST",
            f"/api/v1/technician/jobs/{jobid}/items/{itemcode}/evidence/{eid}/complete",
            token=et,
            body={"captionEn": caption},
        )
        print(f"  ev {label} upload {s2} complete {s3}")
    return eid


def sig_b64():
    def chunk(t, data):
        c = struct.pack(">I", len(data)) + t + data
        return c + struct.pack(">I", zlib.crc32(t + data) & 0xFFFFFFFF)

    rows = []
    for y in range(60):
        row = bytearray(b"\x00")
        for x in range(200):
            v = (
                0
                if (20 < x < 180 and abs(y - (30 + int(10 * ((x - 20) / 160)))) < 3)
                else 255
            )
            row += bytes([v, v, v])
        rows.append(bytes(row))
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", 200, 60, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(b"".join(rows)))
        + chunk(b"IEND", b"")
    )
    return base64.b64encode(png).decode()


if jobA and techid:
    s, fresh, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}", token=T("workshopA"))
    ver = fresh.get("version") if isinstance(fresh, dict) else 0
    print(
        "fresh version",
        ver,
        "status",
        fresh.get("status") if isinstance(fresh, dict) else fresh,
    )
    s, r = C(
        "B-JOBA-ASSIGN2",
        "jobs",
        "assign A2 tech with fresh version",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/assign",
        "workshopA",
        {"technicianId": techid, "version": ver},
    )
    dbv = SQL(
        "SELECT assigned_technician_id,status FROM platform_jobs WHERE id=%s", (jobA,)
    )
    CASES[-1]["db_after"] = dbv
    verdict(
        "B-JOBA-ASSIGN2",
        "PASS" if s == 200 else "FAIL",
        f"DB={dbv} (supersedes B-JOBA-ASSIGN stale-version fail in part3 run1)",
    )
    at = login("a2.tech@truereport.test")["accessToken"]
    TOK["a2tech"] = at
    s, det, _ = call("GET", f"/api/v1/technician/jobs/{jobA}", token=at)
    print("tech detail after assign:", s, brief(det, 200))
    s, r = C(
        "B-TEC-01B",
        "technician",
        "A2 tech accept assignment",
        "POST",
        f"/api/v1/technician/jobs/{jobA}/accept",
        "a2tech",
        {"version": det.get("version") if isinstance(det, dict) else 0},
    )
    verdict("B-TEC-01B", "PASS" if s == 200 else "FAIL", brief(r, 140))
    e1 = add_ev(
        at,
        jobA,
        "A2-ITEM-01",
        "photo1",
        "upload-source.jpg",
        "PHOTO",
        "image/jpeg",
        "A2 photo one",
    )
    dbv = SQL(
        "SELECT COUNT(*) n FROM platform_evidence_assets WHERE job_id=%s AND deleted_at IS NULL",
        (jobA,),
    )
    CASES.append(
        {
            "id": "B-TEC-02B",
            "surface": "evidence",
            "desc": "evidence row persisted (DB count)",
            "method": "POST",
            "path": "/technician/jobs/{id}/items/{itemCode}/evidence/init",
            "role": "a2tech",
            "status": 201 if e1 else 404,
            "verdict": "PASS" if e1 and dbv and dbv[0]["n"] >= 1 else "FAIL",
            "db_after": dbv,
            "resp": {"evidenceId": e1},
        }
    )
    print("B-TEC-02B db", dbv)
    issue_defect = [
        {"fieldCode": "ISSUE_TYPE", "valueIndex": "0", "optionValueCode": "WORN"},
        {"fieldCode": "SEVERITY", "valueIndex": "0", "optionValueCode": "MAJOR"},
        {"fieldCode": "A2_CHOICE", "valueIndex": "0", "optionValueCode": "WORN"},
    ]
    body1 = {
        "baseVersion": 0,
        "clientRevision": int(time.time() * 1000) % 100000000,
        "resultCode": "DEFECT_FOUND",
        "score": 0,
        "notesEn": "A2 defect note",
        "issueValues": issue_defect,
        "measurements": [
            {
                "fieldCode": "MEASUREMENT",
                "valueIndex": "0",
                "numericValue": 25,
                "unitCode": "MM",
            }
        ],
    }
    s, r = C(
        "B-TEC-03B",
        "assessments/evidence-rule",
        "defect save with 1 photo (expect blocked 422)",
        "PUT",
        f"/api/v1/technician/jobs/{jobA}/items/A2-ITEM-01",
        "a2tech",
        body1,
    )
    verdict("B-TEC-03B", "PASS" if s == 422 else "FAIL", f"status {s}")
    e2 = add_ev(
        at,
        jobA,
        "A2-ITEM-01",
        "photo2",
        "upload-source2.jpg",
        "PHOTO",
        "image/jpeg",
        "A2 photo two",
    )
    e3 = add_ev(
        at,
        jobA,
        "A2-ITEM-01",
        "video1",
        "upload-source6.mp4",
        "VIDEO",
        "video/mp4",
        "A2 video one",
        duration=6000,
    )
    edel = add_ev(
        at,
        jobA,
        "A2-ITEM-01",
        "photo-delete",
        "upload-source4.jpg",
        "PHOTO",
        "image/jpeg",
        "A2 delete me",
    )
    if edel:
        s2, b = rawcall(
            "DELETE",
            f"/api/v1/technician/jobs/{jobA}/items/A2-ITEM-01/evidence/{edel}",
            at,
            None,
            None,
        )
        dbv = SQL(
            "SELECT deleted_at IS NOT NULL deleted FROM platform_evidence_assets WHERE id=%s",
            (edel,),
        )
        CASES.append(
            {
                "id": "B-TEC-04B",
                "surface": "evidence",
                "desc": "evidence delete (DB deleted_at set)",
                "method": "DELETE",
                "path": "/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}",
                "role": "a2tech",
                "status": s2,
                "verdict": "PASS" if s2 in (200, 204) else "FAIL",
                "db_after": dbv,
            }
        )
        print("B-TEC-04B delete", s2, dbv)
    body1["clientRevision"] = int(time.time() * 1000) % 100000000
    s, r = C(
        "B-TEC-05B",
        "assessments",
        "defect save meas25 with 2 photos + video",
        "PUT",
        f"/api/v1/technician/jobs/{jobA}/items/A2-ITEM-01",
        "a2tech",
        body1,
    )
    dbv = SQL(
        "SELECT result_code,score,server_revision FROM platform_assessments WHERE job_id=%s AND item_code='A2-ITEM-01'",
        (jobA,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-TEC-05B", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, rev, _ = call(
        "GET", f"/api/v1/workshop/jobs/{jobA}/review", token=T("workshopA")
    )
    CASES.append(
        {
            "id": "B-TEC-06B",
            "surface": "workshop-review",
            "desc": "pre-submission review snapshot",
            "method": "GET",
            "path": "/workshop/jobs/{id}/review",
            "role": "workshopA",
            "status": s,
            "verdict": "INFO",
            "resp": {
                "itemsAssessed": rev.get("itemsAssessed")
                if isinstance(rev, dict)
                else None,
                "finding": (
                    {
                        k: rev["findings"][0].get(k)
                        for k in (
                            "resultCode",
                            "evidencePhotos",
                            "evidenceVideos",
                            "notesEn",
                            "issueValuesJson",
                        )
                    }
                    if isinstance(rev, dict) and rev.get("findings")
                    else None
                ),
            },
        }
    )
    print("B-TEC-06B", CASES[-1]["resp"])
    body2 = {
        "baseVersion": 0,
        "clientRevision": int(time.time() * 1000) % 100000000,
        "resultCode": "NO_ISSUE_OBSERVED",
        "score": 100,
        "notesEn": "A2 updated pass 12mm",
        "issueValues": [
            {"fieldCode": "A2_CHOICE", "valueIndex": "0", "optionValueCode": "WORN"}
        ],
        "measurements": [
            {
                "fieldCode": "MEASUREMENT",
                "valueIndex": "0",
                "numericValue": 12,
                "unitCode": "MM",
            }
        ],
    }
    s, r = C(
        "B-TEC-07B",
        "assessments",
        "update to NO_ISSUE meas12",
        "PUT",
        f"/api/v1/technician/jobs/{jobA}/items/A2-ITEM-01",
        "a2tech",
        body2,
    )
    dbv = SQL(
        "SELECT result_code,score,server_revision FROM platform_assessments WHERE job_id=%s AND item_code='A2-ITEM-01'",
        (jobA,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-TEC-07B", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-TEC-08B",
        "sync",
        "sync empty",
        "POST",
        f"/api/v1/technician/jobs/{jobA}/sync",
        "a2tech",
        {"clientRevision": 555001, "mutations": []},
    )
    verdict("B-TEC-08B", "PASS" if s == 200 else "FAIL", brief(r, 140))
    mut = {
        "idempotencyKey": "a2-conflict-1",
        "itemCode": "A2-ITEM-01",
        "baseVersion": 0,
        "clientRevision": 555002,
        "resultCode": "DEFECT_FOUND",
        "score": 0,
        "notesEn": "A2 stale sync",
        "issueValues": issue_defect,
        "measurements": [
            {
                "fieldCode": "MEASUREMENT",
                "valueIndex": "0",
                "numericValue": 30,
                "unitCode": "MM",
            }
        ],
    }
    s, r = C(
        "B-TEC-09B",
        "sync/conflict",
        "stale sync mutation (D-FF-11 re-verify)",
        "POST",
        f"/api/v1/technician/jobs/{jobA}/sync",
        "a2tech",
        {"clientRevision": 555002, "mutations": [mut]},
    )
    nconf = SQL(
        "SELECT COUNT(*) n FROM platform_sync_conflicts WHERE job_id=%s", (jobA,)
    )
    dbv = SQL(
        "SELECT result_code,server_revision FROM platform_assessments WHERE job_id=%s AND item_code='A2-ITEM-01'",
        (jobA,),
    )
    CASES[-1]["db_after"] = {"conflicts": nconf, "assessment": dbv}
    verdict(
        "B-TEC-09B",
        "FAIL-still-open-D-FF-11" if s == 200 else "PASS",
        f"sync {s} conflicts={nconf} assessment={dbv}",
    )
    body2["clientRevision"] = int(time.time() * 1000) % 100000000
    s, r = C(
        "B-TEC-10B",
        "assessments",
        "restore NO_ISSUE meas12",
        "PUT",
        f"/api/v1/technician/jobs/{jobA}/items/A2-ITEM-01",
        "a2tech",
        body2,
    )
    verdict("B-TEC-10B", "PASS" if s == 200 else "FAIL", brief(r, 140))
    s, r = C(
        "B-TEC-11B",
        "signature",
        "submit signature",
        "POST",
        f"/api/v1/technician/jobs/{jobA}/signature",
        "a2tech",
        {
            "signerName": "A2 Tech",
            "deviceId": "A2-DEVICE",
            "method": "DRAWN",
            "signatureBase64": sig_b64(),
            "mime": "image/png",
        },
    )
    dbv = SQL("SELECT COUNT(*) n FROM platform_job_signatures WHERE job_id=%s", (jobA,))
    CASES[-1]["db_after"] = dbv
    verdict("B-TEC-11B", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-TEC-12B",
        "sign-off",
        "complete job",
        "POST",
        f"/api/v1/technician/jobs/{jobA}/complete",
        "a2tech",
        {"clientRevision": int(time.time() * 1000) % 100000000},
    )
    dbv = SQL(
        "SELECT status,review_status,score,grade_code FROM platform_jobs WHERE id=%s",
        (jobA,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-TEC-12B", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    # workshop lifecycle
    s, r = C(
        "B-JOBA-APPROVE2",
        "reports",
        "approve submitted",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/approve",
        "workshopA",
        {},
    )
    dbv = SQL("SELECT status,review_status FROM platform_jobs WHERE id=%s", (jobA,))
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-APPROVE2", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-ACK2",
        "reports",
        "acknowledge post-approve",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/acknowledge",
        "workshopA",
        {},
    )
    verdict("B-JOBA-ACK2", "PASS" if s == 200 else "FAIL", f"status {s}")
    s, r = C(
        "B-JOBA-LINK2",
        "reports/public-links",
        "activate link",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/report/link",
        "workshopA",
        {},
    )
    dbv = SQL(
        "SELECT status FROM platform_public_links WHERE job_id=%s ORDER BY created_at DESC LIMIT 1",
        (jobA,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-LINK2", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-PDFTOGGLE-B",
        "reports",
        "pdf toggle off",
        "PUT",
        f"/api/v1/workshop/jobs/{jobA}/report/pdf-download",
        "workshopA",
        {"enabled": False},
    )
    dbv = SQL(
        "SELECT pdf_download_enabled FROM platform_public_links WHERE job_id=%s ORDER BY created_at DESC LIMIT 1",
        (jobA,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-PDFTOGGLE-B", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-PDFTOGGLE2-B",
        "reports",
        "pdf toggle on",
        "PUT",
        f"/api/v1/workshop/jobs/{jobA}/report/pdf-download",
        "workshopA",
        {"enabled": True},
    )
    verdict("B-JOBA-PDFTOGGLE2-B", "PASS" if s == 200 else "FAIL", brief(r, 120))
    s, r = C(
        "B-JOBA-PUBLISH2",
        "reports/public-links",
        "publish",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/publish",
        "workshopA",
        {},
    )
    tokA = r.get("token") if isinstance(r, dict) else None
    dbv = SQL(
        "SELECT status,publication_status FROM platform_jobs WHERE id=%s", (jobA,)
    )
    CASES[-1]["db_after"] = dbv
    verdict(
        "B-JOBA-PUBLISH2",
        "PASS" if s == 200 and tokA else "FAIL",
        f"DB={dbv} token redacted",
    )
    if tokA:
        try:
            with urllib.request.urlopen(
                urllib.request.Request(f"http://127.0.0.1:8080/r/{tokA}"), timeout=30
            ) as resp:
                code = resp.status
                ln = len(resp.read())
        except urllib.error.HTTPError as e:
            code = e.code
            ln = 0
        CASES.append(
            {
                "id": "B-JOBA-PUBLIC2",
                "surface": "public-links",
                "desc": "public page no-auth",
                "method": "GET",
                "path": "/r/<token>",
                "role": "anon",
                "status": code,
                "verdict": "PASS" if code == 200 else "FAIL",
                "resp": {"bytes": ln},
            }
        )
        s, r = C(
            "B-JOBA-RETRY2",
            "reports",
            "report retry",
            "POST",
            f"/api/v1/workshop/jobs/{jobA}/report/retry",
            "workshopA",
            {},
        )
        verdict("B-JOBA-RETRY2", "PASS" if s == 200 else "FAIL", brief(r, 140))
        req = urllib.request.Request(BASE + f"/api/v1/workshop/jobs/{jobA}/report/pdf")
        req.add_header("Authorization", "Bearer " + T("workshopA"))
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                pdf = resp.read()
                pcode = resp.status
        except urllib.error.HTTPError as e:
            pdf = b""
            pcode = e.code
        CASES.append(
            {
                "id": "B-JOBA-PDF2",
                "surface": "reports",
                "desc": "workshop PDF bytes",
                "method": "GET",
                "path": "/workshop/jobs/{id}/report/pdf",
                "role": "workshopA",
                "status": pcode,
                "verdict": "PASS" if pcode == 200 and len(pdf) > 10000 else "FAIL",
                "resp": {"bytes": len(pdf)},
            }
        )
        s, r = C(
            "B-JOBA-ROTATE2",
            "reports/public-links",
            "rotate token",
            "POST",
            f"/api/v1/workshop/jobs/{jobA}/rotate-token",
            "workshopA",
            {},
        )
        verdict("B-JOBA-ROTATE2", "PASS" if s == 200 else "FAIL", "rotated (redacted)")
        s, r = C(
            "B-JOBA-REVOKE2",
            "reports/public-links",
            "revoke CUSTOMER_REQUEST",
            "POST",
            f"/api/v1/workshop/jobs/{jobA}/report/link/revoke",
            "workshopA",
            {"reasonCode": "CUSTOMER_REQUEST", "note": "AUDIT.2 cleanup"},
        )
        dbv = SQL(
            "SELECT status,publication_status FROM platform_jobs WHERE id=%s", (jobA,)
        )
        CASES[-1]["db_after"] = dbv
        verdict("B-JOBA-REVOKE2", "PASS" if s == 200 else "FAIL", f"DB={dbv}")

# remaining cleanups not reached in run1 (cat/lang/wtpl/staff/ws)
if catid:
    s, r = C(
        "B-CLEAN-CAT2",
        "categories",
        "retire A2-CAT after item retire (D-FF-10 re-verify)",
        "POST",
        f"/api/v1/platform/master/categories/{catid}/retire",
        "platform",
        {},
    )
    verdict(
        "B-CLEAN-CAT2",
        "FAIL-still-open-D-FF-10" if s == 409 else ("PASS" if s == 200 else "FAIL"),
        f"status {s}",
    )
s, r = C(
    "B-CLEAN-LANG2",
    "languages",
    "retire he (cleanup)",
    "DELETE",
    "/api/v1/platform/i18n/languages/he",
    "platform",
)
verdict("B-CLEAN-LANG2", "PASS" if s == 200 else "FAIL", brief(r, 120))
if S2.get("wtpl"):
    s, r = C(
        "B-CLEAN-WTPL2",
        "workshop-templates",
        "retire A2 workshop template (cleanup)",
        "POST",
        f"/api/v1/workshop/templates/{S2['wtpl']}/retire",
        "workshopA",
        {},
    )
    verdict("B-CLEAN-WTPL2", "PASS" if s == 200 else "FAIL", brief(r, 120))
if techid:
    s, r = C(
        "B-CLEAN-STAFF2",
        "staff",
        "disable A2 tech (cleanup)",
        "POST",
        f"/api/v1/workshop/technicians/{techid}/disable",
        "workshopA",
        {"reason": "AUDIT.2 cleanup"},
    )
    verdict("B-CLEAN-STAFF2", "PASS" if s == 200 else "FAIL", brief(r, 120))
if S1.get("ws"):
    s, r = C(
        "B-CLEAN-WS2",
        "workshops",
        "deactivate A2 workshop (cleanup)",
        "POST",
        f"/api/v1/platform/workshops/{S1['ws']}/deactivate",
        "platform",
        {"reason": "AUDIT.2 cleanup"},
    )
    verdict("B-CLEAN-WS2", "PASS" if s == 200 else "FAIL", brief(r, 120))

with open(os.path.join(EV, "audit2/B-cases-part3b.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
from collections import Counter

print("PART3B done cases=", len(CASES), Counter(c.get("verdict") for c in CASES))
