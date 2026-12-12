"""PUBLIC REPORT RETEST fixtures (test-only, disposable, Workshop B).
New platform admin -> workshop admin -> technician -> job with
DEFECT + ATTENTION + 2-photo item + videos -> approve -> publish
(PDF enabled) -> ACTIVE link. Plus a no-evidence job for empty states.
Output: public-report-retest/fixtures.json + api/requests log.
"""

import base64, hashlib, json, os, subprocess, tempfile, urllib.request, urllib.error
import uuid as _uu

EV = "docs/evidence/qa-2026-12-01/public-report-retest"
os.makedirs(EV + "/api/requests", exist_ok=True)
os.makedirs(EV + "/sql", exist_ok=True)
BASE = "http://127.0.0.1:8090"
RUN = _uu.uuid4().hex[:8]
req_log = []


def call(
    m,
    p,
    body=None,
    tok=None,
    raw=None,
    ct="application/json",
    timeout=60,
    tag="",
    idem=False,
):
    import random as _r

    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {
        "Accept": "application/json",
        "X-Request-Id": "retest-" + "%08x" % _r.getrandbits(32),
    }
    if idem:
        h["Idempotency-Key"] = "retest-" + _uu.uuid4().hex
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=timeout) as x:
            b = x.read()
            try:
                out = (x.status, json.loads(b.decode() or "null"))
            except Exception:
                out = (x.status, b[:200])
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            out = (e.code, json.loads(b))
        except Exception:
            out = (e.code, b[:500])
    req_log.append(
        {
            "tag": tag,
            "method": m,
            "path": p,
            "status": out[0],
            "body": (body if isinstance(body, dict) else str(body)[:120]),
        }
    )
    return out


def login(e, pw):
    s, b = call(
        "POST",
        "/api/v1/auth/login",
        body={"email": e, "password": pw},
        tag="login:" + e,
    )
    assert s == 200, (s, b)
    return b["accessToken"]


def sql(q):
    import subprocess as _sp

    exe = r"C:\Program Files\MySQL\MySQL Workbench 8.0 CE\mysql.exe"
    r = _sp.run(
        [
            exe,
            "--protocol=TCP",
            "-h",
            "127.0.0.1",
            "-uroot",
            "-padmin",
            "-N",
            "--binary-mode",
            "-e",
            q,
        ],
        capture_output=True,
    )
    if r.returncode != 0:
        raise SystemExit(r.stderr.decode("utf-8", "replace")[-300:])
    return r.stdout.decode("utf-8", "replace").strip()


# ---- 0. new platform admin (SQL clone of the kept platform hash) ----
new_plat = "platform.retest@truereport.test"
PLAT_PW = "Truereport#Local123"
row = sql(
    "SELECT password_hash FROM truereport.users "
    "WHERE email_normalized='platform@truereport.test'"
)
assert row, "kept platform admin missing"
_ph = row.split("\t")[0]
existing = sql(
    f"SELECT LOWER(HEX(id)) FROM truereport.users WHERE email_normalized='{new_plat}'"
)
if existing:
    new_pid = existing.split()[0]
    print("retest platform admin exists, reusing", new_pid, flush=True)
else:
    new_pid = str(_uu.uuid4())
    sql(
        "INSERT INTO truereport.users (id, email, email_normalized, password_hash, "
        "display_name, status, platform_admin, totp_enabled, created_at, updated_at, version) "
        f"VALUES (UNHEX(REPLACE('{new_pid}','-','')), '{new_plat}', '{new_plat}', "
        f"'{_ph}', 'Retest Platform Admin', 'ACTIVE', 1, 0, NOW(), NOW(), 0)"
    )
open(EV + "/sql/new_platform_admin.sql", "w").write(
    f"-- disposable retest platform admin {new_plat} id={new_pid}\n"
)
platT = login(new_plat, PLAT_PW)
print("new platform admin ok", new_pid, flush=True)

# ---- 1. Workshop B ----
s, shops = call("GET", "/api/v1/platform/workshops", tok=platT, tag="list-workshops")
assert s == 200, shops
wsB = next(w for w in shops if w.get("name") == "Workshop B")
print("Workshop B:", wsB["id"], flush=True)

# ---- 2. workshop admin + technician ----
import random as _rr

ADMIN_E, ADMIN_PW = f"qa.retest.admin.{RUN}@truereport.test", "Retest#Admin1234"
TECH_E, TECH_PW = f"qa.retest.tech.{RUN}@truereport.test", "Retest#Tech12345"
s, adm = call(
    "POST",
    "/api/v1/platform/users",
    tok=platT,
    tag="create-admin",
    idem=True,
    body={
        "email": ADMIN_E,
        "displayName": "Retest Workshop Admin",
        "temporaryPassword": ADMIN_PW,
        "role": "WORKSHOP_ADMIN",
        "workshopId": wsB["id"],
    },
)
assert s in (200, 201), (s, adm)
admT = login(ADMIN_E, ADMIN_PW)
s, tech = call(
    "POST",
    "/api/v1/workshop/technicians",
    tok=admT,
    tag="create-tech",
    idem=True,
    body={
        "email": TECH_E,
        "displayName": "Retest Technician",
        "initialPassword": TECH_PW,
    },
)
assert s in (200, 201), (s, tech)
techT = login(TECH_E, TECH_PW)
print("admin+tech ok", flush=True)

# ---- 3. template ----
s, tpl = call(
    "GET", "/api/v1/workshop/template-versions/available", tok=admT, tag="templates"
)
assert s == 200 and tpl, tpl
TVER = tpl[0]["versionId"]
print("template:", TVER, flush=True)

from PIL import Image
import random as _rs

SALT = _rs.randint(0, 359)


def make_jpg(i, seed="RT"):
    img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
    img.putpixel(
        ((i * 13 + SALT) % 1280, (i * 7 + SALT) % 720),
        (200, (i * 13 + SALT) % 256, (i * 29 + SALT) % 256),
    )
    tag = bytes.fromhex(hashlib.sha256((seed + str(i)).encode()).hexdigest()[:12])
    img.putpixel((0, 0), (tag[0], tag[1], tag[2]))
    img.putpixel((1279, 0), (tag[3], tag[4], tag[5]))
    p = os.path.join(tempfile.gettempdir(), f"rt_ev_{RUN}_{i}.jpg")
    img.save(p, quality=85)
    b = open(p, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


def add_media(jid, code, kind, blob, sha, mime, w, h, extra=None):
    body = {
        "type": kind,
        "mime": mime,
        "bytes": len(blob),
        "sha256": sha,
        "capturedAt": "2026-12-01T10:00:00Z",
        "captureSource": "CAMERA",
        "width": w,
        "height": h,
        "captionEn": f"Retest {code}",
    }
    if extra:
        body.update(extra)
    s1, b1 = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/init",
        tok=techT,
        body=body,
        tag=f"ev-init:{kind}",
    )
    assert s1 == 201, (code, s1, b1)
    ev = b1["id"]
    s2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{ev}/content",
        tok=techT,
        raw=blob,
        ct="application/octet-stream",
        tag=f"ev-put:{kind}",
    )
    s3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{ev}/complete",
        tok=techT,
        body={"captionEn": f"Retest {code}"},
        tag=f"ev-done:{kind}",
    )
    assert s2 in (200, 201) and s3 == 200, (code, s2, s3)
    return ev


def make_vid(i):
    vp = os.path.join(tempfile.gettempdir(), f"rt_vid_{RUN}_{i}.mp4")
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
            f"hue=h={(i * 37 + SALT) % 360},drawbox=x=10:y=10:w=48:h=48:color=0x{hashlib.sha256(f'RT{i}'.encode()).hexdigest()[:6]}:t=fill",
            "-pix_fmt",
            "yuv420p",
            vp,
        ],
        check=True,
    )
    b = open(vp, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


def build_job(customer, vin, plate, assess_fn):
    body = {
        "templateVersionId": TVER,
        "customerName": customer,
        "customerPhone": "+971500000095",
        "customerEmail": "retest@truereport.test",
        "vehicleVin": vin,
        "vehicleMake": "Toyota",
        "vehicleModel": "Yaris",
        "vehicleYear": 2022,
        "vehiclePlate": plate,
        "odometerValue": 10,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "preferredLanguage": "en",
        "scheduledAt": None,
        "assignedTechnicianId": tech["userId"],
        "consentGranted": True,
    }
    s, created = call(
        "POST", "/api/v1/workshop/jobs", body=body, tok=admT, tag="create-job"
    )
    assert s == 201, created
    jid = created["id"]
    s, cl = call(
        "GET", f"/api/v1/technician/jobs/{jid}/checklist", tok=techT, tag="checklist"
    )
    items = cl["items"]
    assess_fn(jid, items)
    return jid, created.get("reference"), items


from decimal import Decimal as _D, ROUND_DOWN as _RD


def assess_main(jid, items):
    # defect on first BRK item (2 photos), attention on FL tyre, rest clean.
    # Generic structured payloads only: optionValueCode per issue field
    # (SEVERITY pinned MODERATE for ACTION/URGENCY deps), MEASUREMENT rows
    # per multi-point index, NO free-text notes (mirrors the FIX S2 test).
    codes = [it["itemCode"] for it in items]
    defect_code = next((c for c in codes if c.startswith("BRK-")), codes[5])
    tyre_cands = [
        it
        for it in items
        if "TYRE" in it["itemCode"]
        and any(
            (vi or "").upper() == "FL" for vi in (it.get("multiPointIndexes") or [])
        )
    ]
    attn_item = tyre_cands[0] if tyre_cands else None
    attn_code = attn_item["itemCode"] if attn_item else codes[8]
    two_photo_code = defect_code

    def allowed_of(f):
        out = list(f.get("allowedOptionCodes") or [])
        if not out:
            for o in f.get("options") or []:
                out.append(o.get("code"))
        return [c for c in out if c]

    def build_assess(it, result, measure):
        fields = {f.get("fieldCode"): f for f in (it.get("issueFields") or [])}
        mf = fields.get("MEASUREMENT")
        dec = (
            mf.get("decimalPlaces")
            if isinstance((mf or {}).get("decimalPlaces"), int)
            else 2
        )
        q = float(
            _D(str(measure)).quantize(
                _D("1." + "0" * dec) if dec > 0 else _D("1"), rounding=_RD
            )
        )
        has_measure_field = mf is not None
        idxs = list(it.get("multiPointIndexes") or []) or [None]
        unit = it.get("measurementUnit") or "MM"
        ivs = []
        for f in it.get("issueFields") or []:
            fcode = f.get("fieldCode")
            if fcode == "MEASUREMENT":
                continue
            req = result in (f.get("requiredForStatuses") or []) or bool(
                f.get("required")
            )
            if not req:
                continue
            allowed = allowed_of(f)
            if not allowed:
                continue
            pick = allowed[0]
            if fcode == "SEVERITY" and "MODERATE" in allowed:
                pick = "MODERATE"
            ivs.append({"fieldCode": fcode, "optionValueCode": pick})
        has_bands = bool(it.get("measurementBands"))
        meas, mivs = [], []
        if has_bands or has_measure_field:
            for vi in idxs:
                m = {"fieldCode": "MEASUREMENT", "numericValue": q, "unitCode": unit}
                if vi:
                    m["valueIndex"] = vi
                if has_bands:
                    meas.append(m)
                if has_measure_field:
                    mivs.append(dict(m))
        return {
            "resultCode": result,
            "baseVersion": 0,
            "clientRevision": 1,
            "measurements": meas,
            "issueValues": ivs + mivs,
        }

    def band_mid(it, result):
        for b in it.get("measurementBands") or []:
            if b.get("resultCode") == result:
                return (float(b["minValue"]) + float(b["maxValue"])) / 2, b.get(
                    "unitCode", "MM"
                )
        return None

    fails = []
    for i, it in enumerate(items):
        code = it["itemCode"]
        n_photos = 2 if code == two_photo_code else 1
        for k in range(n_photos):
            jpg, sha = make_jpg(i * 10 + k, seed="RT" + ("B" if k else "A"))
            add_media(jid, code, "PHOTO", jpg, sha, "image/jpeg", 1280, 720)
        vid, vsha = make_vid(i)
        add_media(
            jid,
            code,
            "VIDEO",
            vid,
            vsha,
            "video/mp4",
            320,
            240,
            extra={"durationMs": 6000},
        )
        if code == defect_code:
            abody = build_assess(it, "DEFECT_FOUND", 2.0)
        elif code == attn_code:
            abody = build_assess(it, "ATTENTION_RECOMMENDED", 4.0)
        else:
            mid = band_mid(it, "NO_ISSUE_OBSERVED")
            abody = build_assess(it, "NO_ISSUE_OBSERVED", mid[0] if mid else 50.0)
        s4, b4 = call(
            "PUT",
            f"/api/v1/technician/jobs/{jid}/items/{code}",
            tok=techT,
            body=abody,
            tag="assess",
        )
        if s4 != 200:
            fails.append((code, s4, b4))
    assert not fails, fails[:3]
    return {"defect": defect_code, "attention": attn_code, "twoPhoto": two_photo_code}


VIN1 = ("2T1BURHE7" + RUN[:4] + "12341234")[:17].upper()
jid, ref, items = build_job(
    "Retest Owner",
    VIN1,
    "RT-" + RUN[:4].upper(),
    assess_main,
)
print("main job:", jid, ref, f"{len(items)} items", flush=True)

# signature + complete + approve + publish(PDF on)
sig_img = Image.new("RGB", (400, 200), "white")
import math

px = sig_img.load()
for x in range(400):
    px[x, 100 + int(40 * math.sin(x / 25.0))] = (0, 0, 0)
sp = os.path.join(tempfile.gettempdir(), "rt_sig.png")
sig_img.save(sp)
import base64 as _b64

s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{jid}/signature",
    tok=techT,
    body={
        "signerName": "Retest Technician",
        "deviceId": "RETEST",
        "method": "DRAWN",
        "signatureBase64": _b64.b64encode(open(sp, "rb").read()).decode(),
        "mime": "image/png",
    },
    tag="sign",
)
assert s == 200, b
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{jid}/complete",
    tok=techT,
    body={},
    tag="complete",
)
assert s == 200 and b.get("status") == "PENDING_REVIEW", (s, b)
s, summ = call(
    "GET", f"/api/v1/technician/jobs/{jid}/summary", tok=techT, tag="summary"
)
s, ap = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/approve",
    tok=admT,
    body={
        "reason": "Retest approve",
        "version": summ.get("version"),
        "safetyCapReason": "Safety-critical brake defect explained; replacement required before handover",
    },
    tag="approve",
)
assert s == 200, ap
s, pb = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/publish",
    tok=admT,
    body={"pdfDownloadEnabled": True},
    tag="publish",
)
assert s == 200, pb
s, link = call("GET", f"/api/v1/workshop/jobs/{jid}/public-link", tok=admT, tag="link")
assert s == 200 and link.get("status") == "ACTIVE", link
print("published, ACTIVE link", link.get("publicUrl"), flush=True)


# ---- job 2: no evidence at all (empty-state probe) ----
def assess_empty(jid, items):
    fails = []
    for i, it in enumerate(items):
        s4, b4 = call(
            "PUT",
            f"/api/v1/technician/jobs/{jid}/items/{it['itemCode']}",
            tok=techT,
            body={
                "resultCode": "NO_ISSUE_OBSERVED",
                "baseVersion": 0,
                "clientRevision": i + 1,
                "notesEn": "",
            },
            tag="assess-empty",
        )
        if s4 != 200:
            fails.append((it["itemCode"], s4, b4))
    return fails


VIN2 = ("3FAHPH36X" + RUN[4:] + "12341234")[:17].upper()
jid2, ref2, items2 = build_job(
    "Retest Empty", VIN2, "RE-" + RUN[4:].upper(), lambda j, it: assess_empty(j, it)
)
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{jid2}/complete",
    tok=techT,
    body={},
    tag="complete-empty",
)
empty_complete = {"status": s, "body": b}
print("empty complete:", s, str(b)[:200], flush=True)


# ---- counts ----
def cnt(q):
    import subprocess as _sp

    exe = r"C:\Program Files\MySQL\MySQL Workbench 8.0 CE\mysql.exe"
    r = _sp.run(
        [exe, "--protocol=TCP", "-h", "127.0.0.1", "-uroot", "-padmin", "-N", "-e", q],
        capture_output=True,
        text=True,
    )
    return r.stdout.strip()


fixtures = {
    "platformAdmin": {"email": new_plat, "id": new_pid},
    "workshopB": wsB["id"],
    "admin": {"email": ADMIN_E},
    "tech": {"email": TECH_E},
    "job": {
        "id": jid,
        "reference": ref,
        "items": len(items),
        "link": link,
        "token": link.get("publicUrl", "").rsplit("/r/", 1)[-1],
    },
    "emptyJob": {
        "id": jid2,
        "reference": ref2,
        "items": len(items2),
        "completeAttempt": empty_complete,
    },
    "templateVersion": TVER,
    "dbCounts": {
        "platformJobsB": cnt(
            f"SELECT COUNT(*) FROM truereport.platform_jobs WHERE workshop_id=UNHEX(REPLACE('{wsB['id']}','-',''))"
        ),
        "photoAssets": cnt(
            f"SELECT COUNT(*) FROM truereport.platform_evidence_assets WHERE job_id='{jid}' AND type='PHOTO'"
        ),
        "videoAssets": cnt(
            f"SELECT COUNT(*) FROM truereport.platform_evidence_assets WHERE job_id='{jid}' AND type='VIDEO'"
        ),
    },
}
json.dump(fixtures, open(EV + "/fixtures.json", "w"), indent=2)
json.dump(req_log, open(EV + "/api/requests/flow.json", "w"), indent=2)
print("RETTEST FIXTURES DONE", flush=True)
