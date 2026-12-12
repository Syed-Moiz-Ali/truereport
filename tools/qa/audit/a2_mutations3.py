import sys, os, re, json, uuid, hashlib, datetime, urllib.request, urllib.error, base64, zlib, struct, time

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


S = json.load(open(os.path.join(EV, "audit2/B-state-part2.json"), encoding="utf-8"))
S1 = json.load(open(os.path.join(EV, "audit2/B-state-part1.json"), encoding="utf-8"))
techid = S1.get("tech")
wtver = S.get("wtplVer")
itemid = S1.get("item")
vid = S1.get("itemVer")
WA_ID = "01a23108-b945-7ed8-a7c1-af8c38a8011d"


def rawcall(method, path, token, data, ctype):
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token)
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


# A2 tech token (fresh login, password reset back to PW in part1)
try:
    at = login("a2.tech@truereport.test")["accessToken"]
    TOK["a2tech"] = at
except Exception as e:
    print("a2tech login failed", e)
    at = None


def make_job(label, cid_prefix, plate):
    body = {
        "templateVersionId": wtver,
        "customerName": "A2-Customer",
        "customerPhone": "+971500000077",
        "customerEmail": "a2.customer@truereport.test",
        "vehicleVin": "1HGCM82633A004352",
        "vehicleMake": "Toyota",
        "vehicleModel": "Land Cruiser",
        "vehicleYear": 2024,
        "vehiclePlate": plate,
        "odometerValue": 22222,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "preferredLanguage": "en",
        "consentGranted": True,
    }
    s, job = C(
        cid_prefix + "-CREATE",
        "jobs",
        f"create {label} from A2 workshop template",
        "POST",
        "/api/v1/workshop/jobs",
        "workshopA",
        body,
        headers={"Idempotency-Key": str(uuid.uuid4())},
    )
    jid = job.get("id") if isinstance(job, dict) else None
    dbv = (
        SQL("SELECT status,template_version_id FROM platform_jobs WHERE id=%s", (jid,))
        if jid
        else None
    )
    dbc = (
        SQL("SELECT COUNT(*) n FROM platform_job_checklists WHERE job_id=%s", (jid,))
        if jid
        else None
    )
    CASES[-1]["db_after"] = {"job": dbv, "checklistRows": dbc}
    verdict(
        cid_prefix + "-CREATE",
        "PASS" if s == 201 and jid else "FAIL",
        f"DB job={dbv} checklist={dbc}",
    )
    return (
        jid,
        (job.get("reference") if isinstance(job, dict) else None),
        (job.get("version") if isinstance(job, dict) else 0),
    )


# --- Job A: full lifecycle to publish/revoke ---
jobA, refA, verA = make_job("A2-JobA", "B-JOBA", "A2-001")
S["jobA"] = jobA
if jobA:
    s, r = C(
        "B-JOBA-EDIT",
        "jobs",
        "edit plate via PATCH",
        "PATCH",
        f"/api/v1/workshop/jobs/{jobA}",
        "workshopA",
        {"vehiclePlate": "A2-001-EDITED"},
    )
    dbv = SQL("SELECT vehicle_plate FROM platform_jobs WHERE id=%s", (jobA,))
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-EDIT", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-ASSIGN",
        "jobs",
        "assign A2 tech",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/assign",
        "workshopA",
        {"technicianId": techid, "version": verA},
    )
    dbv = SQL(
        "SELECT assigned_technician_id,status FROM platform_jobs WHERE id=%s", (jobA,)
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-ASSIGN", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    # stale assign version replay
    s, r = C(
        "B-JOBA-ASSIGN-STALE",
        "jobs/version",
        "stale assign version=999",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/assign",
        "workshopA",
        {"technicianId": techid, "version": 999},
    )
    verdict("B-JOBA-ASSIGN-STALE", "PASS" if s == 409 else "FAIL", f"status {s}")
    # reschedule
    s, r0, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}", token=T("workshopA"))
    s, r = C(
        "B-JOBA-RESCHED",
        "jobs",
        "reschedule",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/reschedule",
        "workshopA",
        {
            "scheduledAt": "2026-12-25T09:00:00Z",
            "reason": "AUDIT.2 reschedule",
            "version": r0.get("version"),
            "durationMinutes": 45,
        },
    )
    dbv = SQL(
        "SELECT scheduled_at,duration_minutes FROM platform_jobs WHERE id=%s", (jobA,)
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-RESCHED", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    # tenant: workshopB direct
    s, r = C(
        "B-JOBA-TENANT",
        "jobs/tenant",
        "workshopB direct A2 job",
        "GET",
        f"/api/v1/workshop/jobs/{jobA}",
        "workshopB",
    )
    verdict("B-JOBA-TENANT", "PASS" if s == 404 else "FAIL", f"status {s}")
    # technician flow
    if at:
        s, det, _ = call("GET", f"/api/v1/technician/jobs/{jobA}", token=at)
        s, r = C(
            "B-TEC-01",
            "technician",
            "A2 tech accept assignment",
            "POST",
            f"/api/v1/technician/jobs/{jobA}/accept",
            "a2tech",
            {"version": det.get("version") if isinstance(det, dict) else 0},
        )
        verdict("B-TEC-01", "PASS" if s == 200 else "FAIL", brief(r, 140))
        # evidence: 1 photo, defect save blocked; +video+photo2, defect save; then update to pass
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
                "id": "B-TEC-02",
                "surface": "evidence",
                "desc": "evidence row persisted after init/upload/complete",
                "method": "POST",
                "path": "/technician/jobs/{id}/items/{itemCode}/evidence/init",
                "role": "a2tech",
                "status": 200,
                "verdict": "PASS" if e1 else "FAIL",
                "db_after": dbv,
                "resp": {"evidenceId": e1},
            }
        )
        print("B-TEC-02 db evidence count", dbv)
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
            "B-TEC-03",
            "assessments/evidence-rule",
            "defect save with 1 photo (expect blocked)",
            "PUT",
            f"/api/v1/technician/jobs/{jobA}/items/A2-ITEM-01",
            "a2tech",
            body1,
        )
        verdict(
            "B-TEC-03",
            "PASS" if s == 422 else "FAIL",
            f"status {s} (blocked as expected)" if s == 422 else f"UNEXPECTED {s}",
        )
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
        # evidence delete: add extra then delete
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
                "SELECT deleted_at FROM platform_evidence_assets WHERE id=%s", (edel,)
            )
            CASES.append(
                {
                    "id": "B-TEC-04",
                    "surface": "evidence",
                    "desc": "evidence delete",
                    "method": "DELETE",
                    "path": "/technician/jobs/{id}/items/{itemCode}/evidence/{evidenceId}",
                    "role": "a2tech",
                    "status": s2,
                    "verdict": "PASS" if s2 in (200, 204) else "FAIL",
                    "db_after": dbv,
                }
            )
            print("B-TEC-04 delete", s2, dbv)
        body1["clientRevision"] = int(time.time() * 1000) % 100000000
        s, r = C(
            "B-TEC-05",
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
        verdict("B-TEC-05", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
        # workshop review sees defect (pre-submission counts check)
        s, rev, _ = call(
            "GET", f"/api/v1/workshop/jobs/{jobA}/review", token=T("workshopA")
        )
        CASES.append(
            {
                "id": "B-TEC-06",
                "surface": "workshop-review",
                "desc": "pre-submission review snapshot (counts may lag D-FF-07)",
                "method": "GET",
                "path": "/workshop/jobs/{id}/review",
                "role": "workshopA",
                "status": s,
                "verdict": "INFO",
                "resp": {
                    "itemsAssessed": rev.get("itemsAssessed")
                    if isinstance(rev, dict)
                    else None,
                    "findings0": (
                        {
                            k: rev["findings"][0].get(k)
                            for k in (
                                "resultCode",
                                "evidencePhotos",
                                "evidenceVideos",
                                "notesEn",
                            )
                        }
                        if isinstance(rev, dict) and rev.get("findings")
                        else None
                    ),
                },
            }
        )
        print("B-TEC-06 review", CASES[-1]["resp"])
        # update to pass meas12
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
            "B-TEC-07",
            "assessments",
            "update result to NO_ISSUE meas12",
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
        verdict("B-TEC-07", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
        # sync empty + stale sync mutation (conflict semantics re-verify)
        s, r = C(
            "B-TEC-08",
            "sync",
            "sync empty mutations",
            "POST",
            f"/api/v1/technician/jobs/{jobA}/sync",
            "a2tech",
            {"clientRevision": 555001, "mutations": []},
        )
        verdict("B-TEC-08", "PASS" if s == 200 else "FAIL", brief(r, 140))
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
            "B-TEC-09",
            "sync/conflict",
            "stale sync mutation baseVersion=0 (D-FF-11 re-verify)",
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
            "B-TEC-09",
            "FAIL-still-open-D-FF-11" if s == 200 else "PASS",
            f"sync status {s}, DB conflicts={nconf} assessment={dbv}",
        )
        # restore pass state via direct update (meas12) if sync flipped it
        body2["clientRevision"] = int(time.time() * 1000) % 100000000
        s, r = C(
            "B-TEC-10",
            "assessments",
            "restore NO_ISSUE meas12 after sync experiment",
            "PUT",
            f"/api/v1/technician/jobs/{jobA}/items/A2-ITEM-01",
            "a2tech",
            body2,
        )
        verdict("B-TEC-10", "PASS" if s == 200 else "FAIL", brief(r, 140))
        # signature + complete
        s, r = C(
            "B-TEC-11",
            "signature",
            "submit drawn signature",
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
        dbv = SQL(
            "SELECT COUNT(*) n FROM platform_job_signatures WHERE job_id=%s", (jobA,)
        )
        CASES[-1]["db_after"] = dbv
        verdict("B-TEC-11", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
        s, r = C(
            "B-TEC-12",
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
        verdict("B-TEC-12", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    # workshop approve/publish lifecycle
    s, r = C(
        "B-JOBA-APPROVE",
        "reports",
        "workshop approve submitted job",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/approve",
        "workshopA",
        {},
    )
    dbv = SQL("SELECT status,review_status FROM platform_jobs WHERE id=%s", (jobA,))
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-APPROVE", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-ACK",
        "reports",
        "acknowledge after approve",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/acknowledge",
        "workshopA",
        {},
    )
    verdict(
        "B-JOBA-ACK",
        "PASS" if s == 200 else "FAIL",
        f"status {s} (expect 200 post-approve)",
    )
    s, r = C(
        "B-JOBA-CONSENT",
        "reports",
        "consent PUT",
        "PUT",
        f"/api/v1/workshop/jobs/{jobA}/consent",
        "workshopA",
        {"consentGranted": True},
    )
    verdict("B-JOBA-CONSENT", "PASS" if s == 200 else "FAIL", brief(r, 120))
    s, r = C(
        "B-JOBA-LINK",
        "reports/public-links",
        "activate report link",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/report/link",
        "workshopA",
        {},
    )
    dbv = (
        SQL(
            "SELECT status FROM platform_public_links WHERE job_id=%s ORDER BY created_at DESC LIMIT 1",
            (jobA,),
        )
        if jobA
        else None
    )
    CASES[-1]["db_after"] = dbv
    verdict(
        "B-JOBA-LINK", "PASS" if s == 200 else "FAIL", f"DB link={dbv} (url redacted)"
    )
    # pdf-download toggle off/on
    s, r = C(
        "B-JOBA-PDFTOGGLE",
        "reports",
        "pdf-download PUT enabled=false",
        "PUT",
        f"/api/v1/workshop/jobs/{jobA}/report/pdf-download",
        "workshopA",
        {"enabled": False},
    )
    verdict("B-JOBA-PDFTOGGLE", "PASS" if s == 200 else "FAIL", brief(r, 140))
    s, r = C(
        "B-JOBA-PDFTOGGLE2",
        "reports",
        "pdf-download PUT enabled=true",
        "PUT",
        f"/api/v1/workshop/jobs/{jobA}/report/pdf-download",
        "workshopA",
        {"enabled": True},
    )
    verdict("B-JOBA-PDFTOGGLE2", "PASS" if s == 200 else "FAIL", brief(r, 140))
    s, r = C(
        "B-JOBA-PUBLISH",
        "reports/public-links",
        "publish job",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/publish",
        "workshopA",
        {},
    )
    tokA = r.get("token") if isinstance(r, dict) else None
    S["jobA_token"] = "<redacted-see-run>"
    dbv = SQL(
        "SELECT status,publication_status FROM platform_jobs WHERE id=%s", (jobA,)
    )
    CASES[-1]["db_after"] = dbv
    verdict(
        "B-JOBA-PUBLISH",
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
                "id": "B-JOBA-PUBLIC",
                "surface": "public-links",
                "desc": "public page fetch no-auth",
                "method": "GET",
                "path": "/r/<token>",
                "role": "anon",
                "status": code,
                "verdict": "PASS" if code == 200 else "FAIL",
                "resp": {"bytes": ln},
            }
        )
        print("public fetch", code, ln)
        s, r = C(
            "B-JOBA-ROTATE",
            "reports/public-links",
            "rotate token",
            "POST",
            f"/api/v1/workshop/jobs/{jobA}/rotate-token",
            "workshopA",
            {},
        )
        tokB = r.get("token") if isinstance(r, dict) else None
        verdict(
            "B-JOBA-ROTATE",
            "PASS" if s == 200 and tokB and tokB != tokA else "FAIL",
            "token rotated (values redacted)",
        )
        try:
            with urllib.request.urlopen(
                urllib.request.Request(f"http://127.0.0.1:8080/r/{tokA}"), timeout=30
            ) as resp:
                old_code = resp.status
        except urllib.error.HTTPError as e:
            old_code = e.code
        CASES.append(
            {
                "id": "B-JOBA-ROTATE-OLD",
                "surface": "public-links",
                "desc": "old token after rotate",
                "method": "GET",
                "path": "/r/<old-token>",
                "role": "anon",
                "status": old_code,
                "verdict": "PASS" if old_code == 404 else "FAIL",
            }
        )
        print("old token after rotate", old_code)
        s, r = C(
            "B-JOBA-REVOKE",
            "reports/public-links",
            "revoke link CUSTOMER_REQUEST",
            "POST",
            f"/api/v1/workshop/jobs/{jobA}/report/link/revoke",
            "workshopA",
            {"reasonCode": "CUSTOMER_REQUEST", "note": "AUDIT.2 cleanup"},
        )
        dbv = SQL(
            "SELECT status,publication_status FROM platform_jobs WHERE id=%s", (jobA,)
        )
        CASES[-1]["db_after"] = dbv
        verdict("B-JOBA-REVOKE", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    # report retry + pdf
    s, r = C(
        "B-JOBA-REPORT-RETRY",
        "reports",
        "report retry",
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/report/retry",
        "workshopA",
        {},
    )
    verdict("B-JOBA-REPORT-RETRY", "PASS" if s == 200 else "FAIL", brief(r, 160))
    s, b, ct, _ = (
        call(
            "GET",
            f"/api/v1/workshop/jobs/{jobA}/report/pdf",
            token=T("workshopA"),
            timeout=120,
        )
        if False
        else (None, None, None, None)
    )
    # pdf via raw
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
            "id": "B-JOBA-PDF",
            "surface": "reports",
            "desc": "workshop report PDF bytes",
            "method": "GET",
            "path": "/workshop/jobs/{id}/report/pdf",
            "role": "workshopA",
            "status": pcode,
            "verdict": "PASS" if pcode == 200 and len(pdf) > 10000 else "FAIL",
            "resp": {"bytes": len(pdf), "magic": pdf[:5].decode("utf-8", "replace")}
            if pdf
            else {"bytes": 0},
        }
    )

# --- Job B: cancel + reschedule-reject paths; Job C: reject-after-submit + unpublish ---
jobB, refB, verB = make_job("A2-JobB", "B-JOBB", "A2-002")
S["jobB"] = jobB
if jobB:
    s, r = C(
        "B-JOBB-REJECT-EARLY",
        "jobs",
        "reject non-submitted (expect 409)",
        "POST",
        f"/api/v1/workshop/jobs/{jobB}/reject",
        "workshopA",
        {"reason": "AUDIT.2 early reject"},
    )
    verdict("B-JOBB-REJECT-EARLY", "PASS" if s == 409 else "FAIL", f"status {s}")
    s, r = C(
        "B-JOBB-CANCEL",
        "jobs",
        "cancel job",
        "POST",
        f"/api/v1/workshop/jobs/{jobB}/cancel",
        "workshopA",
        {"reason": "AUDIT.2 cancel test"},
    )
    dbv = SQL("SELECT status FROM platform_jobs WHERE id=%s", (jobB,))
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBB-CANCEL", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    # unassign on cancelled (expect state rejection recorded)
    s, r = C(
        "B-JOBB-UNASSIGN",
        "jobs",
        "unassign cancelled job (state guard)",
        "POST",
        f"/api/v1/workshop/jobs/{jobB}/unassign",
        "workshopA",
        {},
    )
    verdict("B-JOBB-UNASSIGN", "INFO", f"status {s}")

# delivery channels / deliveries (record actual)
s, r = C(
    "B-DEL-01",
    "delivery",
    "list delivery channels (workshop)",
    "GET",
    "/api/v1/workshop/delivery-channels",
    "workshopA",
)
verdict("B-DEL-01", "PASS" if s == 200 else "FAIL", brief(r, 160))
if jobA:
    s, r = C(
        "B-DEL-02",
        "delivery",
        "list deliveries for jobA",
        "GET",
        f"/api/v1/workshop/jobs/{jobA}/deliveries",
        "workshopA",
    )
    verdict("B-DEL-02", "PASS" if s == 200 else "FAIL", brief(r, 160))

# guide-images malformed re-verify A-FF-04
s, r = C(
    "B-GUIDE-01",
    "guide-images",
    "create guide image empty body (A-FF-04 re-verify)",
    "POST",
    "/api/v1/platform/master/guide-images",
    "platform",
    {},
)
verdict(
    "B-GUIDE-01",
    "FAIL-still-open-A-FF-04" if s == 500 else "PASS",
    f"status {s} {brief(r, 160)}",
)

# cleanup: retire A2 template (platform, pending), doc type, item
if S.get("doc"):
    s, r = C(
        "B-CLEAN-DOC",
        "documents",
        "retire A2-DOC (cleanup)",
        "POST",
        f"/api/v1/platform/document-types/{S['doc']}/retire",
        "platform",
        {},
    )
    verdict("B-CLEAN-DOC", "PASS" if s == 200 else "FAIL", brief(r, 120))
if S.get("tpl"):
    s, r = C(
        "B-CLEAN-TPL",
        "templates",
        "retire A2-TPL platform (cleanup)",
        "POST",
        f"/api/v1/platform/master/templates/{S['tpl']}/retire",
        "platform",
        {},
    )
    verdict("B-CLEAN-TPL", "PASS" if s == 200 else "FAIL", brief(r, 120))
if itemid:
    s, r = C(
        "B-CLEAN-ITEM",
        "items",
        "retire A2 item (cleanup)",
        "POST",
        f"/api/v1/platform/master/items/{itemid}/retire",
        "platform",
        {},
    )
    verdict("B-CLEAN-ITEM", "PASS" if s == 200 else "FAIL", brief(r, 120))
if catid:
    s, r = C(
        "B-CLEAN-CAT",
        "categories",
        "retire A2-CAT after item retire (D-FF-10 re-verify)",
        "POST",
        f"/api/v1/platform/master/categories/{catid}/retire",
        "platform",
        {},
    )
    verdict(
        "B-CLEAN-CAT",
        "FAIL-still-open-D-FF-10" if s == 409 else ("PASS" if s == 200 else "FAIL"),
        f"status {s}",
    )
# language retire he (added in part2)
s, r = C(
    "B-CLEAN-LANG",
    "languages",
    "retire he (cleanup)",
    "DELETE",
    "/api/v1/platform/i18n/languages/he",
    "platform",
)
verdict("B-CLEAN-LANG", "PASS" if s == 200 else "FAIL", brief(r, 120))
# workshop template retire (after jobs done)
if S.get("wtpl"):
    s, r = C(
        "B-CLEAN-WTPL",
        "workshop-templates",
        "retire A2 workshop template (cleanup)",
        "POST",
        f"/api/v1/workshop/templates/{S['wtpl']}/retire",
        "workshopA",
        {},
    )
    verdict("B-CLEAN-WTPL", "PASS" if s == 200 else "FAIL", brief(r, 120))
# disable A2 tech + deactivate A2 workshop (cleanup, with reasons)
if techid:
    s, r = C(
        "B-CLEAN-STAFF",
        "staff",
        "disable A2 tech (cleanup)",
        "POST",
        f"/api/v1/workshop/technicians/{techid}/disable",
        "workshopA",
        {"reason": "AUDIT.2 cleanup"},
    )
    verdict("B-CLEAN-STAFF", "PASS" if s == 200 else "FAIL", brief(r, 120))
if S1.get("ws"):
    s, r = C(
        "B-CLEAN-WS",
        "workshops",
        "deactivate A2 workshop (cleanup)",
        "POST",
        f"/api/v1/platform/workshops/{S1['ws']}/deactivate",
        "platform",
        {"reason": "AUDIT.2 cleanup"},
    )
    verdict("B-CLEAN-WS", "PASS" if s == 200 else "FAIL", brief(r, 120))

json.dump(S, open(os.path.join(EV, "audit2/B-state-part3.json"), "w"), indent=2)
with open(os.path.join(EV, "audit2/B-cases-part3.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
from collections import Counter

print("PART3 done cases=", len(CASES), Counter(c.get("verdict") for c in CASES))
print("state jobA/B:", S.get("jobA"), S.get("jobB"))
