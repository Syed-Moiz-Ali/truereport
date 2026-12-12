"""Phase E QD-1 exploit: SVG/JS bytes declared as image/jpeg on scratch job; check serving headers."""

import json, urllib.request, urllib.error, hashlib

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"


def call(
    method, path, token=None, body=None, headers=None, raw=None, ct="application/json"
):
    url = BASE + path
    data = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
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
            return resp.status, b, dict(resp.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)


def jcall(method, path, token=None, body=None, headers=None):
    s, b, h = call(
        method,
        path,
        token,
        raw=json.dumps(body).encode() if body is not None else None,
        headers=headers,
    )
    try:
        return s, json.loads(b.decode()), h
    except Exception:
        return s, b[:400], h


def login(e, pw):
    s, b, h = jcall("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "QA Spoof",
    "customerPhone": "+971500000032",
    "vehicleVin": "1HGBH41JXMN109188",
    "vehicleMake": "Toyota",
    "vehicleModel": "Yaris",
    "vehicleYear": 2022,
    "vehiclePlate": "QA-SP1",
    "odometerValue": 5000,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": fix["techA1"]["id"],
    "consentGranted": True,
}
s, b, h = jcall(
    "POST",
    "/api/v1/workshop/jobs",
    token=admT,
    body=body,
    headers={"Idempotency-Key": "qa-e-spoof1"},
)
job = b["id"]
print("scratch job:", job, s, flush=True)
s, cl, h = jcall("GET", f"/api/v1/technician/jobs/{job}/checklist", token=techT)
code = cl["items"][0]["itemCode"]
svg = b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1337)"><rect width="100" height="100" fill="red"/></svg>'
sha = hashlib.sha256(svg).hexdigest()
init = {
    "type": "PHOTO",
    "mime": "image/jpeg",
    "bytes": len(svg),
    "sha256": sha,
    "capturedAt": "2026-11-30T10:00:00Z",
    "captureSource": "CAMERA",
    "width": 100,
    "height": 100,
    "captionEn": "spoof",
}
s, b, h = jcall(
    "POST",
    f"/api/v1/technician/jobs/{job}/items/{code}/evidence/init",
    token=techT,
    body=init,
)
print("svg-as-jpeg init:", s, json.dumps(b, default=str)[:300], flush=True)
out = {"svgAsJpegInit": {"status": s, "response": b}}
if s == 201:
    ev = b["id"]
    s2, rb, h2 = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/content",
        token=techT,
        raw=svg,
        ct="application/octet-stream",
    )
    s3, b3, h3 = jcall(
        "POST",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/complete",
        token=techT,
        body={"captionEn": "spoof"},
    )
    print("upload:", s2, "complete:", s3, flush=True)
    out["upload"] = {"status": s2}
    out["complete"] = {"status": s3, "response": b3}
    s4, cb, h4 = call(
        "GET", f"/api/v1/technician/jobs/{job}/items/{code}/evidence", token=techT
    )
    print("evidence list:", s4, cb[:200], flush=True)
    evid = json.loads(cb.decode())
    evrow = [e for e in evid if e.get("id") == ev]
    out["storedRow"] = {
        k: (v if k != "id" else v)
        for k, v in (evrow[0] if evrow else {}).items()
        if k in ("id", "type", "mime", "status", "bytes", "sha256")
    }
    # content endpoint headers (need exact path: try /content on evidence)
    s5, cb5, h5 = call(
        "GET",
        f"/api/v1/technician/jobs/{job}/items/{code}/evidence/{ev}/content",
        token=techT,
    )
    out["techContentGET"] = {
        "status": s5,
        "contentType": h5.get("Content-Type"),
        "contentDisposition": h5.get("Content-Disposition"),
        "xNosniff": h5.get("X-Content-Type-Options"),
        "bodyHead": cb5[:80].decode("utf-8", "replace")
        if isinstance(cb5, bytes)
        else str(cb5)[:80],
    }
    print(
        "tech content:",
        s5,
        h5.get("Content-Type"),
        h5.get("Content-Disposition"),
        h5.get("X-Content-Type-Options"),
        flush=True,
    )
    open(EV + "/security/qd1_spoof_headers.json", "w").write(
        json.dumps(out, indent=2, default=str)
    )
    open(EV + "/security/qd1_svg_payload.svg", "wb").write(svg)
    print("saved qd1 evidence", flush=True)
open(EV + "/spoof_job.json", "w").write(json.dumps({"id": job}, indent=2))
