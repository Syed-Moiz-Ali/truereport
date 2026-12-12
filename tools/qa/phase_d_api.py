"""Phase D technician API matrix: evidence reads, review/summary, authz, validation/security."""

import json, base64, hashlib, urllib.request, urllib.error, csv

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"
REQ = EV + "/api/requests"
import os

os.makedirs(REQ, exist_ok=True)


def call(
    method,
    path,
    token=None,
    body=None,
    headers=None,
    query="",
    raw=None,
    ct="application/json",
):
    url = BASE + path + query
    import json as j

    data = (
        raw
        if raw is not None
        else (j.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if data is not None:
        h["Content-Type"] = ct
    if token:
        h["Authorization"] = "Bearer " + token
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read()
            try:
                return resp.status, j.loads(b.decode() or "null")
            except:
                return resp.status, f"<{resp.headers.get_content_type()} {len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:500]
    except Exception as e:
        return -1, str(e)[:200]


def save(name, method, path, status, reqb, resb):
    open(f"{REQ}/{name}.json", "w").write(
        json.dumps(
            {
                "method": method,
                "path": path,
                "status": status,
                "request": reqb,
                "response": resb,
            },
            indent=2,
            default=str,
        )[:2500]
    )


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken") if isinstance(b, dict) else None


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techA = login(fix["techA1"]["email"], "QaTest#2026!")
techB = login(fix["techB"]["email"], "QaTest#2026!")
admA = login(fix["adminA"]["email"], "QaTest#2026!")
plat = login("platform@truereport.test", "Truereport#Local123")
job = fix["jobId"]
rows = []


def t(group, scenario, method, path, **kw):
    s, b = call(method, path, **kw)
    save(f"{group}_{scenario}", method, path, s, kw.get("body"), b)
    rows.append(
        {
            "group": group,
            "method": method,
            "path": path,
            "scenario": scenario,
            "status": str(s),
            "result": "",
            "notes": json.dumps(b, default=str)[:150],
        }
    )
    print(f"{group}/{scenario} -> {s} {json.dumps(b, default=str)[:140]}")
    return s, b


# evidence reads on job A (has completed photo+video on ENG-OIL-01)
s, b = t(
    "ev",
    "list",
    "GET",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence",
    token=techA,
)
evs = b if isinstance(b, list) else []
eid = evs[0].get("id") if evs else None
if eid:
    s, b = t(
        "ev",
        "content",
        "GET",
        f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/{eid}/content",
        token=techA,
    )
    s, b = t(
        "ev",
        "content_badid",
        "GET",
        f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/00000000-0000-0000-0000-000000000000/content",
        token=techA,
    )
s, b = t("ev", "review", "GET", f"/api/v1/technician/jobs/{job}/review", token=techA)
s, b = t("ev", "summary", "GET", f"/api/v1/technician/jobs/{job}/summary", token=techA)
s, b = t("ev", "job_detail", "GET", f"/api/v1/technician/jobs/{job}", token=techA)
s, b = t(
    "ev",
    "jobs_list",
    "GET",
    "/api/v1/technician/jobs",
    token=techA,
    query="?page=0&size=5",
)
# validation
s, b = t(
    "val",
    "bad_item",
    "PUT",
    f"/api/v1/technician/jobs/{job}/items/NOPE-01",
    token=techA,
    body={"resultCode": "NO_ISSUE_OBSERVED"},
)
s, b = t(
    "val",
    "bad_result",
    "PUT",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01",
    token=techA,
    body={"resultCode": "BOGUS"},
)
s, b = t("val", "bad_uuid", "GET", "/api/v1/technician/jobs/not-a-uuid", token=techA)
s, b = t(
    "val",
    "spoof_mime",
    "POST",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/init",
    token=techA,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": 12,
        "sha256": "a" * 64,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "x",
    },
)
# spoofed content bytes (html as jpeg)
html = b"<html>not an image</html>"
s, b = t(
    "val",
    "spoof_bytes",
    "POST",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/init",
    token=techA,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": len(html),
        "sha256": hashlib.sha256(html).hexdigest(),
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "spoof",
    },
)
# oversized (11MB fake declared)
s, b = t(
    "val",
    "oversize_declared",
    "POST",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/init",
    token=techA,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": 11 * 1024 * 1024,
        "sha256": "b" * 64,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "big",
    },
)
# path traversal filename? init has no filename; try caption with ../
s, b = t(
    "val",
    "traversal_caption",
    "POST",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence/init",
    token=techA,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": 100,
        "sha256": "c" * 64,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "../../etc/passwd",
    },
)
# signature invalid variants
for sc, bb in [
    ("sig_empty", {}),
    (
        "sig_badbase64",
        {
            "signerName": "T",
            "deviceId": "D",
            "method": "DRAWN",
            "signatureBase64": "!!!",
            "mime": "image/png",
        },
    ),
    (
        "sig_wrongmime",
        {
            "signerName": "T",
            "deviceId": "D",
            "method": "DRAWN",
            "signatureBase64": base64.b64encode(b"abc").decode(),
            "mime": "text/plain",
        },
    ),
]:
    s, b = t(
        "val",
        sc,
        "POST",
        f"/api/v1/technician/jobs/{job}/signature",
        token=techA,
        body=bb,
    )
# authz
for sc, tok in [("techB_jobs", techB), ("admin_jobs", admA), ("plat_jobs", plat)]:
    s, b = t("neg", sc, "GET", "/api/v1/technician/jobs", token=tok)
s, b = t("neg", "notech_token", "GET", "/api/v1/technician/jobs")
s, b = t(
    "neg",
    "techB_evidence_A",
    "GET",
    f"/api/v1/technician/jobs/{job}/items/ENG-OIL-01/evidence",
    token=techB,
)
off = json.load(open(EV + "/offline_job.json"))["id"]
s, b = t("neg", "A_reads_B_job", "GET", f"/api/v1/technician/jobs/{off}", token=techB)
with open(EV + "/api_tech_checks.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("done:", len(rows))
