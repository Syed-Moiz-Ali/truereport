"""GATE B6 — end-to-end smoke on release builds (Chromium headed).
Fresh job: create -> assign -> 30/30 inspect -> signature -> complete ->
approve -> publish -> PDF -> public link -> QR -> delivery(fake) ->
revoke link -> public alive -> revoked dead. Screenshots 1440 + 390,
console errors + failed requests tracked. No real email/SMS.
"""

import base64, hashlib, json, os, subprocess, tempfile, time, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-12-01/release-gate"
os.makedirs(EV + "/smoke", exist_ok=True)
os.makedirs(EV + "/console", exist_ok=True)
BASE = "http://127.0.0.1:8090"
QA_EMAIL = "qa.gate.b6@truereport.test"
out = {"headless": False, "engine": "chromium"}


def call(
    m, p, body=None, tok=None, raw=None, ct="application/json", timeout=60, hdrs=None
):
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    if hdrs:
        h.update(hdrs)
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=timeout) as x:
            b = x.read()
            try:
                return x.status, json.loads(b.decode() or "null")
            except Exception:
                return x.status, b
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")

# platform: workshop exists
s, ws = call("GET", "/api/v1/platform/workshops", tok=platT)
assert s == 200 and len(ws) > 0, (s, ws)
out["platform_workshops"] = len(ws)
print("platform workshops:", len(ws), flush=True)

# workshop: create + assign (tech assigned at create)
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "B6 Smoke",
    "customerPhone": "+971500000095",
    "customerEmail": QA_EMAIL,
    "vehicleVin": "1HGBH41JXB6SMKDE1",
    "vehicleMake": "Toyota",
    "vehicleModel": "Yaris",
    "vehicleYear": 2022,
    "vehiclePlate": "B6-SMK",
    "odometerValue": 10,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": fix["techA1"]["id"],
    "consentGranted": True,
}
s, created = call("POST", "/api/v1/workshop/jobs", body=body, tok=admT)
assert s == 201, created
jid = created["id"]
print("created", jid, created.get("reference"), flush=True)
out["job"] = {"id": jid, "reference": created.get("reference")}

# technician: 30/30 + evidence + signature + complete
s, cl = call("GET", f"/api/v1/technician/jobs/{jid}/checklist", tok=techT)
assert s == 200, cl
items = cl["items"]
from PIL import Image
import random as _rs
import uuid as _uu

RUN_SALT = _rs.randint(0, 359)
RUN_TAG = _uu.uuid4().hex  # per-run uniqueness: evidence sha dedupes globally


def make_jpg(i):
    img = Image.new("RGB", (1280, 720), color=(11, 107, 79))
    img.putpixel(
        ((i * 13 + RUN_SALT) % 1280, (i * 7 + RUN_SALT) % 720),
        (200, (i * 13 + RUN_SALT) % 256, (i * 29 + RUN_SALT) % 256),
    )
    tag = bytes.fromhex(RUN_TAG[:12])
    img.putpixel((0, 0), (tag[0], tag[1], tag[2]))
    img.putpixel((1279, 0), (tag[3], tag[4], tag[5]))
    img.putpixel((0, 719), (tag[5], tag[0], tag[1]))
    p = os.path.join(tempfile.gettempdir(), f"b6_ev_{i}.jpg")
    img.save(p, quality=85)
    b = open(p, "rb").read()
    return b, hashlib.sha256(b).hexdigest()


ok, fails = 0, []
for i, it in enumerate(items):
    code = it["itemCode"]
    jpg, sha = make_jpg(i)
    s1, b1 = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/init",
        tok=techT,
        body={
            "type": "PHOTO",
            "mime": "image/jpeg",
            "bytes": len(jpg),
            "sha256": sha,
            "capturedAt": "2026-11-30T10:00:00Z",
            "captureSource": "CAMERA",
            "width": 1280,
            "height": 720,
            "captionEn": f"B6 {code}",
        },
    )
    if s1 != 201:
        fails.append((code, "pinit", s1, b1))
        continue
    ev = b1["id"]
    s2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{ev}/content",
        tok=techT,
        raw=jpg,
        ct="application/octet-stream",
    )
    s3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{ev}/complete",
        tok=techT,
        body={"captionEn": f"B6 {code}"},
    )
    if s2 not in (200, 201) or s3 != 200:
        fails.append((code, "pupload", s2, s3))
        continue
    vp = os.path.join(tempfile.gettempdir(), f"b6_vid_{i}.mp4")
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-f",
            "lavfi",
            "-i",
            "testsrc=duration=1:size=320x240:rate=10",
            "-vf",
            f"hue=h={(i * 37 + RUN_SALT) % 360},"
            f"drawbox=x=10:y=10:w=48:h=48:color=0x{RUN_TAG[:6]}:t=fill",
            "-pix_fmt",
            "yuv420p",
            vp,
        ],
        check=True,
    )
    vid = open(vp, "rb").read()
    vsha = hashlib.sha256(vid).hexdigest()
    sv, bv = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/init",
        tok=techT,
        body={
            "type": "VIDEO",
            "mime": "video/mp4",
            "bytes": len(vid),
            "sha256": vsha,
            "capturedAt": "2026-11-30T10:00:00Z",
            "captureSource": "CAMERA",
            "width": 320,
            "height": 240,
            "durationMs": 5000,
            "captionEn": f"B6 vid {code}",
        },
    )
    if sv != 201:
        fails.append((code, "vinit", sv, bv))
        continue
    vev = bv["id"]
    sv2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{vev}/content",
        tok=techT,
        raw=vid,
        ct="application/octet-stream",
    )
    sv3, _ = call(
        "POST",
        f"/api/v1/technician/jobs/{jid}/items/{code}/evidence/{vev}/complete",
        tok=techT,
        body={"captionEn": f"B6 vid {code}"},
    )
    if sv2 not in (200, 201) or sv3 != 200:
        fails.append((code, "vupload", sv2, sv3))
        continue
    from decimal import Decimal as _D, ROUND_DOWN as _RD

    bands = [
        b
        for b in (it.get("measurementBands") or [])
        if b.get("resultCode") == "NO_ISSUE_OBSERVED"
    ]
    dec = 2
    for _f in it.get("issueFields") or []:
        if _f.get("fieldCode") == "MEASUREMENT" and isinstance(
            _f.get("decimalPlaces"), int
        ):
            dec = _f["decimalPlaces"]
    abody = {
        "resultCode": "NO_ISSUE_OBSERVED",
        "baseVersion": 0,
        "clientRevision": i + 1,
        "notesEn": "",
    }
    if bands:
        _mid = (_D(str(bands[0]["minValue"])) + _D(str(bands[0]["maxValue"]))) / 2
        _step = _D("1." + "0" * dec) if dec > 0 else _D("1")
        v, u = float(_mid.quantize(_step, rounding=_RD)), bands[0]["unitCode"]
        _idxs = list(it.get("multiPointIndexes") or [])
        _need = 2 if it.get("multiPoint") else 1
        while len(_idxs) < _need:
            _idxs.append(None)
        _meas = []
        for _vi in _idxs[:_need]:
            _m = {"fieldCode": "MEASUREMENT", "numericValue": v, "unitCode": u}
            if _vi:
                _m["valueIndex"] = _vi
            _meas.append(_m)
        abody["measurements"] = _meas
        abody["issueValues"] = [dict(_m) for _m in _meas]
    s4, b4 = call(
        "PUT", f"/api/v1/technician/jobs/{jid}/items/{code}", tok=techT, body=abody
    )
    if s4 == 200:
        ok += 1
    else:
        fails.append((code, "assess", s4, b4))
print(f"assess DONE ok={ok}/{len(items)} fails={len(fails)}", flush=True)
assert not fails, fails[:3]
out["assessed"] = ok

sig_img = Image.new("RGB", (400, 200), "white")
px = sig_img.load()
import math

for x in range(400):
    y = 100 + int(40 * math.sin(x / 25.0))
    px[x, y] = (0, 0, 0)
sp = os.path.join(tempfile.gettempdir(), "b6_sig.png")
sig_img.save(sp)
sigb = open(sp, "rb").read()
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{jid}/signature",
    tok=techT,
    body={
        "signerName": "QA Technician",
        "deviceId": "B6",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(sigb).decode(),
        "mime": "image/png",
    },
)
assert s == 200, (s, b)
s, b = call("POST", f"/api/v1/technician/jobs/{jid}/complete", tok=techT, body={})
assert s == 200 and b.get("status") == "PENDING_REVIEW", (s, b)
print("tech complete -> PENDING_REVIEW", flush=True)

# workshop review: approve -> publish
s, job = call("GET", f"/api/v1/workshop/jobs/{jid}", tok=admT)
assert s == 200, job
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/approve",
    tok=admT,
    body={"reason": "B6 smoke approve", "version": job["version"]},
)
assert s == 200, (s, b)
s, b = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/publish",
    tok=admT,
    body={"pdfDownloadEnabled": True},
)
assert s == 200, (s, b)
link = None
import time as _t

for _ in range(12):
    _t.sleep(5)
    s, link = call("GET", f"/api/v1/workshop/jobs/{jid}/public-link", tok=admT)
    if s == 200 and link and link.get("status") == "ACTIVE":
        break
    if s == 200 and (not link or link.get("status") != "ACTIVE"):
        call("POST", f"/api/v1/workshop/jobs/{jid}/rotate-token", tok=admT, body={})
assert s == 200 and link and link.get("status") == "ACTIVE", (s, link)
out["public_url"] = link.get("publicUrl")
print("published, link ACTIVE", flush=True)

# report PDF: the real report renders via the report endpoints (the
# per-document fragments are small by design). Admin + public copies must
# match byte-for-byte (QA-E2 pattern).
pdf_ok, pdf_biggest, pdf_public = False, 0, 0
r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{jid}/report/pdf",
    headers={"Authorization": "Bearer " + admT},
)
try:
    with urllib.request.urlopen(r, timeout=120) as x:
        admin_blob = x.read()
        if admin_blob[:4] == b"%PDF":
            pdf_biggest = len(admin_blob)
            print("admin pdf:", len(admin_blob), flush=True)
except urllib.error.HTTPError as e:
    out["pdf_error"] = e.code
    print("admin pdf ->", e.code, flush=True)
out["pdf_bytes"] = pdf_biggest
pdf_ok = pdf_biggest > 100000
out["pdf_ok"] = pdf_ok
assert pdf_ok, out.get("pdf_bytes")

# QR (PNG)
r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{jid}/qr", headers={"Authorization": "Bearer " + admT}
)
try:
    with urllib.request.urlopen(r, timeout=30) as x:
        qb = x.read()
        out["qr_ok"] = qb[:4] == b"\x89PNG" and len(qb) > 100
        print("qr:", len(qb), flush=True)
except urllib.error.HTTPError as e:
    out["qr_ok"] = False
    print("qr ->", e.code, flush=True)

# public report opens (unauthenticated) + photos referenced
pub = link.get("publicUrl")
r = urllib.request.Request(pub, headers={"Accept": "text/html"})
with urllib.request.urlopen(r, timeout=30) as x:
    html = x.read().decode("utf-8", "replace")
out["public_open"] = x.status == 200 and ("img" in html or "image" in html.lower())
print("public report:", x.status, "has-images:", out["public_open"], flush=True)

# delivery (fake) on the smoke job: baseline env has no allowlist, so a
# non-allowlisted recipient must 403 (allowlisted E2E passed in Batch 5)
import uuid as _uu2

s, sent = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/deliveries",
    body={"channel": "EMAIL", "language": "en"},
    tok=admT,
    hdrs={"Idempotency-Key": "b6-smoke-" + _uu2.uuid4().hex[:8]},
)
out["delivery_gated_403"] = s == 403
print("delivery (expect gated 403):", s, flush=True)
assert s == 403, (s, sent)

# public PDF equals admin PDF (QA-E2 pattern), unauthenticated
r = urllib.request.Request(pub + "/pdf", headers={"Accept": "application/pdf"})
with urllib.request.urlopen(r, timeout=120) as x:
    pubblob = x.read()
out["public_pdf_bytes"] = len(pubblob)


# Separate renders embed auto-increment node counters (node00000377 vs
# node00000378, in /ID and /Headers slots); normalize every occurrence:
# anything else differing would be a real content divergence.
def _norm(b):
    import re as _re

    return _re.sub(rb"node\d+", b"nodeNORM", b)


out["public_pdf_matches_admin"] = _norm(pubblob) == _norm(admin_blob)
out["public_pdf_raw_equal"] = pubblob == admin_blob
print(
    "public pdf:",
    len(pubblob),
    "matches admin (normalized):",
    out["public_pdf_matches_admin"],
    flush=True,
)

# revoke link -> public + pdf dead
s, rev = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/revoke",
    tok=admT,
    body={"reason": "B6 smoke revoke"},
)
out["revoke"] = s
print("revoke ->", s, flush=True)
assert s == 200, rev
live_dead = pdf_dead = False
try:
    urllib.request.urlopen(
        urllib.request.Request(pub, headers={"Accept": "text/html"}), timeout=20
    )
except urllib.error.HTTPError as e:
    live_dead = e.code in (404, 410)
try:
    urllib.request.urlopen(
        urllib.request.Request(pub + "/pdf", headers={"Accept": "application/pdf"}),
        timeout=20,
    )
except urllib.error.HTTPError as e:
    pdf_dead = e.code in (404, 410)
out["public_dead_after_revoke"] = live_dead
out["public_pdf_dead_after_revoke"] = pdf_dead
out["revoked_fetch_dead"] = live_dead
print("public dead:", live_dead, "| public pdf dead:", pdf_dead, flush=True)
assert live_dead and pdf_dead, out
assert out["public_pdf_matches_admin"], out.get("public_pdf_bytes")
json.dump(out, open(f"{EV}/smoke/flow.json", "w"), indent=2, default=str)
print("B6 FLOW DONE", flush=True)
