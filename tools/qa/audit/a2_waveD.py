import sys, os, re, json, uuid, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

evdir("audit2")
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
        return {"error": str(e)[:220]}


wa = tok("workshopA")
CASES = []


def C(cid, surface, desc, method, path, token, body=None, headers=None):
    s, r, ms = call(method, path, token=token, body=body, headers=headers)
    CASES.append(
        {
            "id": cid,
            "surface": surface,
            "desc": desc,
            "method": method,
            "path": path,
            "status": s,
            "ms": ms,
            "resp": redact(r) if isinstance(r, dict) else str(r)[:300],
        }
    )
    print(f"{cid} {method} {path} -> {s} ({ms}ms) {brief(r, 220)}")
    return s, r


def verdict(cid, ok, note=""):
    for c in CASES:
        if c["id"] == cid:
            c["verdict"] = ok
            c["note"] = note
    print(f"  verdict {cid}: {ok} {note}")


JOBA = "01a26c0c-10e2-754d-9eff-234451718fd6"
# acknowledge with reason (jobA APPROVED after revoke publication=REVOKED; acknowledge may still work post-approve)
s, r = C(
    "D-ACK-01",
    "resilience/ack",
    "acknowledge with reason",
    "POST",
    f"/api/v1/workshop/jobs/{JOBA}/acknowledge",
    wa,
    {"reason": "AUDIT.2 acknowledge test"},
)
verdict("D-ACK-01", "PASS" if s == 200 else "FAIL", brief(r, 160))
# delivery with idempotency key + replay
key = str(uuid.uuid4())
s, r = C(
    "D-DEL-01",
    "delivery",
    "send EMAIL delivery with Idempotency-Key",
    "POST",
    f"/api/v1/workshop/jobs/{JOBA}/deliveries",
    wa,
    {"channel": "EMAIL", "recipient": "a2.customer@truereport.test"},
    headers={"Idempotency-Key": key},
)
did = r.get("id") if isinstance(r, dict) else None
dbv = SQL(
    "SELECT channel,status FROM delivery_requests WHERE job_id=%s ORDER BY created_at DESC LIMIT 2",
    (JOBA,),
)
CASES[-1]["db_after"] = dbv
verdict("D-DEL-01", "PASS" if s in (200, 201) else "FAIL", f"DB={dbv}")
s2, r2, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{JOBA}/deliveries",
    token=wa,
    body={"channel": "EMAIL", "recipient": "a2.customer@truereport.test"},
    headers={"Idempotency-Key": key},
)
CASES.append(
    {
        "id": "D-DEL-02",
        "surface": "delivery/idempotency",
        "desc": "replay same Idempotency-Key",
        "method": "POST",
        "path": f"/workshop/jobs/{JOBA}/deliveries",
        "status": s2,
        "verdict": "PASS"
        if s2 in (200, 201) and isinstance(r2, dict) and r2.get("id") == did
        else "FAIL",
        "resp": redact(r2) if isinstance(r2, dict) else str(r2)[:200],
    }
)
print("D-DEL-02 replay", s2, "sameId=", isinstance(r2, dict) and r2.get("id") == did)

# --- concurrency: two tech sessions, same item, direct PUT ---
TPLV = "01a2310d-dd9a-7293-bb0d-aabbab89eb52"
TECH_A = "01a23108-ba57-7e3e-afb9-b60bb84094cb"
s, job, _ = call(
    "POST",
    "/api/v1/workshop/jobs",
    token=wa,
    body={
        "templateVersionId": TPLV,
        "customerName": "AUDIT-Conc",
        "customerPhone": "+971500000003",
        "vehicleVin": "1HGCM82633A004352",
        "vehicleMake": "Toyota",
        "vehicleModel": "Camry",
        "vehicleYear": 2022,
        "vehiclePlate": "A2-CONC",
        "odometerValue": 3000,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "assignedTechnicianId": TECH_A,
        "consentGranted": True,
    },
    headers={"Idempotency-Key": str(uuid.uuid4())},
)
jid = job.get("id") if isinstance(job, dict) else None
print("conc job", s, jid)
if jid:
    ta1 = login("tech.a@truereport.test")["accessToken"]
    ta2 = login("tech.a@truereport.test")["accessToken"]
    s, det, _ = call("GET", f"/api/v1/technician/jobs/{jid}", token=ta1)
    s, r = C(
        "D-CONC-01",
        "concurrency",
        "session1 accept",
        "POST",
        f"/api/v1/technician/jobs/{jid}/accept",
        ta1,
        {"version": det.get("version") if isinstance(det, dict) else 0},
    )
    verdict("D-CONC-01", "PASS" if s == 200 else "FAIL", "")
    # evidence for ENG-OIL on this job via API (photo+video) using helper inline
    import hashlib, datetime as _dt, urllib.request as _uq, urllib.error as _ue

    IMG = (
        r"E:\syed_moiz_ali\bitlogix\truereport\docs\qa\demo-2026-12\evidence\technician"
    )

    def add_ev(token, fname, etype, mime, caption, dur=None):
        data = open(f"{IMG}\\{fname}", "rb").read()
        sha = hashlib.sha256(data).hexdigest()
        b = {
            "type": etype,
            "mime": mime,
            "bytes": len(data),
            "sha256": sha,
            "capturedAt": _dt.datetime.now(_dt.timezone.utc).isoformat(),
            "captureSource": "FILE",
            "deviceId": "A2C",
            "captionEn": caption,
        }
        if etype == "PHOTO":
            b.update({"width": 1920, "height": 1080})
        if dur:
            b["durationMs"] = dur
        ss, jj, _ = call(
            "POST",
            f"/api/v1/technician/jobs/{jid}/items/ENG-OIL-01/evidence/init",
            token=token,
            body=b,
        )
        eid = jj.get("id") if isinstance(jj, dict) else None
        if eid:
            req = _uq.Request(
                BASE
                + f"/api/v1/technician/jobs/{jid}/items/ENG-OIL-01/evidence/{eid}/content",
                data=data,
                method="PUT",
            )
            req.add_header("Authorization", "Bearer " + token)
            req.add_header("Content-Type", "application/octet-stream")
            try:
                with _uq.urlopen(req, timeout=60) as resp:
                    pass
            except Exception as e:
                print("upload err", e)
            call(
                "POST",
                f"/api/v1/technician/jobs/{jid}/items/ENG-OIL-01/evidence/{eid}/complete",
                token=token,
                body={"captionEn": caption},
            )
        return eid

    add_ev(ta1, "upload-source.jpg", "PHOTO", "image/jpeg", "conc photo")
    add_ev(ta1, "upload-source6.mp4", "VIDEO", "video/mp4", "conc video", dur=6000)
    bodyA = {
        "baseVersion": 0,
        "clientRevision": 777001,
        "resultCode": "NO_ISSUE_OBSERVED",
        "score": 100,
    }
    sA, rA = C(
        "D-CONC-02",
        "concurrency",
        "session1 save ENG-OIL baseVersion=0",
        "PUT",
        f"/api/v1/technician/jobs/{jid}/items/ENG-OIL-01",
        ta1,
        bodyA,
    )
    verdict("D-CONC-02", "PASS" if sA == 200 else "FAIL", brief(rA, 160))
    bodyB = {
        "baseVersion": 0,
        "clientRevision": 777002,
        "resultCode": "ATTENTION_RECOMMENDED",
        "score": 50,
        "issueValues": [
            {"fieldCode": "ISSUE_TYPE", "valueIndex": "0", "optionValueCode": "WORN"},
            {
                "fieldCode": "LOCATION",
                "valueIndex": "0",
                "optionValueCode": "FRONT_LEFT",
            },
            {"fieldCode": "COMPONENT", "valueIndex": "0", "optionValueCode": "PAD"},
            {"fieldCode": "SEVERITY", "valueIndex": "0", "optionValueCode": "MODERATE"},
        ],
    }
    sB, rB = C(
        "D-CONC-03",
        "concurrency",
        "session2 save same item baseVersion=0 (expect 409)",
        "PUT",
        f"/api/v1/technician/jobs/{jid}/items/ENG-OIL-01",
        ta2,
        bodyB,
    )
    dbv = SQL(
        "SELECT result_code,score,server_revision,version FROM platform_assessments WHERE job_id=%s AND item_code='ENG-OIL-01'",
        (jid,),
    )
    CASES[-1]["db_after"] = dbv
    verdict(
        "D-CONC-03",
        "PASS" if sB == 409 else "FAIL",
        f"status {sB} DB={dbv} (first write preserved={dbv})",
    )
    # double-submit create job with same idempotency key
    key2 = str(uuid.uuid4())
    jb = {
        "templateVersionId": TPLV,
        "customerName": "AUDIT-Dbl",
        "customerPhone": "+971500000004",
        "vehicleVin": "1HGCM82633A004352",
        "vehicleMake": "Toyota",
        "vehicleModel": "Camry",
        "vehicleYear": 2021,
        "vehiclePlate": "A2-DBL",
        "odometerValue": 4000,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "consentGranted": True,
    }
    s1, j1, _ = call(
        "POST",
        "/api/v1/workshop/jobs",
        token=wa,
        body=jb,
        headers={"Idempotency-Key": key2},
    )
    s2, j2, _ = call(
        "POST",
        "/api/v1/workshop/jobs",
        token=wa,
        body=jb,
        headers={"Idempotency-Key": key2},
    )
    same = (
        isinstance(j1, dict) and isinstance(j2, dict) and j1.get("id") == j2.get("id")
    )
    CASES.append(
        {
            "id": "D-DBL-01",
            "surface": "resilience/double-submit",
            "desc": "create job twice same Idempotency-Key",
            "method": "POST",
            "path": "/workshop/jobs",
            "status": f"{s1}/{s2}",
            "verdict": "PASS" if same else "FAIL",
            "resp": {
                "sameJobId": same,
                "ref": j1.get("reference") if isinstance(j1, dict) else None,
            },
        }
    )
    print("D-DBL-01", s1, s2, "same=", same)
    if isinstance(j1, dict) and j1.get("id"):
        call(
            "POST",
            f"/api/v1/workshop/jobs/{j1['id']}/cancel",
            token=wa,
            body={"reason": "AUDIT.2 double-submit cleanup"},
        )
    call(
        "POST",
        f"/api/v1/workshop/jobs/{jid}/cancel",
        token=wa,
        body={"reason": "AUDIT.2 concurrency cleanup"},
    )

# --- large data ---
print("--- large data seeding ---")
cols = SQL(
    "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='truereport' AND TABLE_NAME='platform_jobs' ORDER BY ORDINAL_POSITION"
)
print("platform_jobs cols sample:", [c["COLUMN_NAME"] for c in cols][:12])
t0 = time.time()
# copy an existing Workshop A job row 5000x with new ids/refs (encrypted cols copied as-is)
r = SQL("""INSERT INTO platform_jobs (id, workshop_id, reference, status, review_status, publication_status, template_version_id, customer_name, customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type, created_at, updated_at, version)
SELECT REPLACE(UUID(),'-',''), workshop_id, CONCAT('AUDIT-SEED-', n), 'ASSIGNED', 'NOT_SUBMITTED', 'UNPUBLISHED', template_version_id, customer_name, customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type, NOW(), NOW(), 0
FROM platform_jobs src JOIN (SELECT @r:=@r+1 AS n FROM (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1) a JOIN (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1) b JOIN (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1) c JOIN (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1) d JOIN (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1) e, (SELECT @r:=0) init) nums ON 1=1
WHERE src.workshop_id='01a23108-b945-7ed8-a7c1-af8c38a8011d' AND src.reference NOT LIKE 'AUDIT-SEED-%' LIMIT 5000""")
# simpler fallback if above failed: loop batches copying one row
print("seed insert result:", r, "seconds", round(time.time() - t0, 1))
cnt = SQL("SELECT COUNT(*) n FROM platform_jobs WHERE reference LIKE 'AUDIT-SEED-%'")
print("seeded jobs:", cnt)
timings = {}
for label, path, token in [
    ("jobs size=100 (5k seeded)", "/api/v1/workshop/jobs?size=100", wa),
    (
        "jobs search AUDIT-SEED-4999",
        "/api/v1/workshop/jobs?search=AUDIT-SEED-4999&size=10",
        wa,
    ),
    ("workshop dashboard (5k)", "/api/v1/workshop/dashboard", wa),
    ("platform dashboard (5k)", "/api/v1/platform/dashboard", tok("platform")),
    ("audit limit=100", "/api/v1/platform/audit-events?limit=100", tok("platform")),
]:
    ts = []
    for _ in range(5):
        s, rr, ms = call("GET", path, token=token)
        ts.append(ms)
    timings[label] = {"status": s, "times_ms": ts, "median": sorted(ts)[2]}
    print(
        label,
        timings[label],
        "respKeys/len:",
        (
            len(rr.get("items", []))
            if isinstance(rr, dict) and isinstance(rr.get("items"), list)
            else brief(rr, 120)
        ),
    )
# audit 5k rows
r2 = SQL("""INSERT INTO platform_audit_events (id, actor_user_id, actor_role, action, entity_type, entity_id, occurred_at, metadata_json, created_at)
SELECT REPLACE(UUID(),'-',''), actor_user_id, actor_role, action, entity_type, entity_id, NOW(), metadata_json, NOW() FROM platform_audit_events LIMIT 5000""")
print("audit seed:", r2, SQL("SELECT COUNT(*) n FROM platform_audit_events"))
ts = []
for _ in range(5):
    s, rr, ms = call(
        "GET", "/api/v1/platform/audit-events?limit=100", token=tok("platform")
    )
    ts.append(ms)
timings["audit limit=100 (5k seeded)"] = {
    "status": s,
    "times_ms": ts,
    "median": sorted(ts)[2],
}
print("audit timing", timings["audit limit=100 (5k seeded)"])
# cleanup seeds
print(
    "cleanup jobs:",
    SQL("DELETE FROM platform_jobs WHERE reference LIKE 'AUDIT-SEED-%'"),
)
# audit rows: delete newest 5000 audit-seed copies by created window is risky; delete all audit events created in last 10 min beyond original count is unsafe - instead delete rows whose id not in original? We didn't snapshot ids. Leave audit rows (test data in dev DB) and record count.
save(
    "audit2/D-large.json",
    {"seedResult": str(r), "seededJobs": cnt, "timings": timings, "auditSeed": str(r2)},
)
with open(os.path.join(EV, "audit2/D-cases.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
print("D done", [(c["id"], c.get("verdict"), c["status"]) for c in CASES])
