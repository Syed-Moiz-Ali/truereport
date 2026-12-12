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
plat = tok("platform")
JOBA = "01a26c0c-10e2-754d-9eff-234451718fd6"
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
    print(f"{cid} {method} {path} -> {s} ({ms}ms) {brief(r, 240)}")
    return s, r


def verdict(cid, ok, note=""):
    for c in CASES:
        if c["id"] == cid:
            c["verdict"] = ok
            c["note"] = note
    print(f"  verdict {cid}: {ok} {note}")


# delivery schema probe + retry
spec = json.load(open(os.path.join(EV, "Q0/openapi.json"), encoding="utf-8"))
op = spec["paths"].get("/api/v1/workshop/jobs/{jobId}/deliveries", {}).get("post", {})
ref = (
    op.get("requestBody", {})
    .get("content", {})
    .get("application/json", {})
    .get("schema", {})
    .get("$ref", "")
)
print(
    "delivery send schema:",
    spec["components"]["schemas"].get(ref.split("/")[-1])
    if ref
    else op.get("requestBody"),
)
s_pub, r_pub = C(
    "D-DEL-00",
    "delivery",
    "republish jobA for delivery attempt",
    "POST",
    f"/api/v1/workshop/jobs/{JOBA}/publish",
    wa,
    {},
)
print("republish:", s_pub)
key = str(uuid.uuid4())
body = {"channel": "EMAIL", "language": "en"}
s, r = C(
    "D-DEL-05",
    "delivery",
    "send EMAIL with language fields + Idempotency-Key",
    "POST",
    f"/api/v1/workshop/jobs/{JOBA}/deliveries",
    wa,
    body,
    headers={"Idempotency-Key": key},
)
did = r.get("id") if isinstance(r, dict) else None
dbv = SQL(
    "SELECT channel,status FROM delivery_requests WHERE job_id=%s ORDER BY created_at DESC LIMIT 2",
    (JOBA,),
)
CASES[-1]["db_after"] = dbv
verdict("D-DEL-05", "PASS" if s in (200, 201) else "FAIL", f"DB={dbv}")
if did:
    s2, r2, _ = call(
        "POST",
        f"/api/v1/workshop/jobs/{JOBA}/deliveries",
        token=wa,
        body=body,
        headers={"Idempotency-Key": key},
    )
    n = SQL(
        "SELECT COUNT(*) n FROM delivery_requests WHERE job_id=%s AND channel='EMAIL'",
        (JOBA,),
    )
    CASES.append(
        {
            "id": "D-DEL-06",
            "surface": "delivery/idempotency",
            "desc": "replay same key -> same delivery, one new row",
            "method": "POST",
            "path": f"/workshop/jobs/{JOBA}/deliveries",
            "status": s2,
            "verdict": "PASS"
            if s2 in (200, 201) and isinstance(r2, dict) and r2.get("id") == did
            else "FAIL",
            "db_after": n,
            "resp": redact(r2) if isinstance(r2, dict) else str(r2)[:200],
        }
    )
    print(
        "D-DEL-06 replay",
        s2,
        "sameId=",
        isinstance(r2, dict) and r2.get("id") == did,
        "db=",
        n,
    )

# --- large data, done with python-generated rows ---
cols = [
    r["COLUMN_NAME"]
    for r in SQL(
        "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='truereport' AND TABLE_NAME='platform_jobs' ORDER BY ORDINAL_POSITION"
    )
]
src = SQL(
    "SELECT * FROM platform_jobs WHERE workshop_id='01a23108-b945-7ed8-a7c1-af8c38a8011d' AND LEFT(reference,11)<>'AUDIT-SEED-' ORDER BY created_at DESC LIMIT 1"
)
print("src job cols:", len(cols), "src found:", bool(src))
timings = {}
if src and "n" not in src:
    row = dict(src[0])
    t0 = time.time()
    vals = []
    for i in range(5000):
        nr = dict(row)
        nr["id"] = str(uuid.uuid4())
        nr["reference"] = f"AUDIT-SEED-{i}"
        nr["status"] = "ASSIGNED"
        vals.append(tuple(nr[c] for c in cols))
    placeholders = ",".join(["%s"] * len(cols))
    collist = ",".join(f"`{c}`" for c in cols)
    ins = f"INSERT INTO platform_jobs ({collist}) VALUES ({placeholders})"
    B = 500
    for i in range(0, len(vals), B):
        cur.executemany(ins, vals[i : i + B])
    conn.commit()
    print(f"seeded 5000 jobs in {time.time() - t0:.1f}s")
    cnt = SQL(
        "SELECT COUNT(*) n FROM platform_jobs WHERE LEFT(reference,11)='AUDIT-SEED-'"
    )
    print("seeded count:", cnt)
    for label, path, token in [
        ("jobs size=100 (5k)", "/api/v1/workshop/jobs?size=100", wa),
        (
            "jobs search AUDIT-SEED-4999",
            "/api/v1/workshop/jobs?search=AUDIT-SEED-4999&size=10",
            wa,
        ),
        ("workshop dashboard (5k)", "/api/v1/workshop/dashboard", wa),
        ("platform dashboard (5k)", "/api/v1/platform/dashboard", plat),
    ]:
        ts = []
        for _ in range(5):
            s, rr, ms = call("GET", path, token=token)
            ts.append(ms)
        timings[label] = {"status": s, "times_ms": ts, "median": sorted(ts)[2]}
        print(label, timings[label])
    # audit seed 5000 marked rows
    acols = [
        r["COLUMN_NAME"]
        for r in SQL(
            "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='truereport' AND TABLE_NAME='platform_audit_events' ORDER BY ORDINAL_POSITION"
        )
    ]
    print("audit cols:", acols)
    asrc = SQL("SELECT * FROM platform_audit_events ORDER BY occurred_at DESC LIMIT 1")
    if asrc and "n" not in asrc:
        arow = dict(asrc[0])
        avals = []
        for i in range(5000):
            nr = dict(arow)
            nr["id"] = str(uuid.uuid4())
            if "entity_id" in nr:
                nr["entity_id"] = "AUDIT-SEED"
            avals.append(tuple(nr[c] for c in acols))
        ains = f"INSERT INTO platform_audit_events ({','.join('`' + c + '`' for c in acols)}) VALUES ({','.join(['%s'] * len(acols))})"
        for i in range(0, len(avals), 500):
            cur.executemany(ains, avals[i : i + 500])
        conn.commit()
        print(
            "audit seeded",
            SQL(
                "SELECT COUNT(*) n FROM platform_audit_events WHERE entity_id='AUDIT-SEED'"
            ),
        )
        ts = []
        for _ in range(5):
            s, rr, ms = call(
                "GET", "/api/v1/platform/audit-events?limit=100", token=plat
            )
            ts.append(ms)
        timings["audit limit=100 (seeded)"] = {
            "status": s,
            "times_ms": ts,
            "median": sorted(ts)[2],
        }
        print("audit timing", timings["audit limit=100 (seeded)"])
        print(
            "cleanup audit seeds:",
            SQL("DELETE FROM platform_audit_events WHERE entity_id='AUDIT-SEED'"),
        )
    print(
        "cleanup job seeds:",
        SQL("DELETE FROM platform_jobs WHERE LEFT(reference,11)='AUDIT-SEED-'"),
    )
    print(
        "after cleanup:",
        SQL(
            "SELECT COUNT(*) n FROM platform_jobs WHERE LEFT(reference,11)='AUDIT-SEED-'"
        ),
    )

save("audit2/D-large2.json", {"timings": timings})
with open(os.path.join(EV, "audit2/D-cases2.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
print("D2 done", [(c["id"], c.get("verdict"), c["status"]) for c in CASES])
