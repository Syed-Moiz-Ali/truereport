"""Vehicle photo lifecycle on OFF1 + evidence DELETE test."""

import json, hashlib, urllib.request, urllib.error
from PIL import Image

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None, raw=None, ct="application/json"):
    import json as j

    url = BASE + path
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
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
off = json.load(open(EV + "/offline_job.json"))["id"]
print("offjob:", off)
img = Image.new("RGB", (1280, 720), color=(20, 60, 120))
img.save("/tmp/qa_car.jpg", quality=85)
jpg = open("/tmp/qa_car.jpg", "rb").read()
sha = hashlib.sha256(jpg).hexdigest()


def save(n, m, p, s, rb, rs):
    open(f"{EV}/api/requests/{n}.json", "w").write(
        json.dumps(
            {"method": m, "path": p, "status": s, "request": rb, "response": rs},
            indent=2,
            default=str,
        )[:2000]
    )


# vehicle photo
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/vehicle-photo",
    token=tok,
    body={
        "mime": "image/jpeg",
        "bytes": len(jpg),
        "sha256": sha,
        "width": 1280,
        "height": 720,
    },
)
save("vp_init", "POST", "vehicle-photo", s, {"mime": "image/jpeg"}, b)
print("vp init:", s, json.dumps(b, default=str)[:250])
pid = b.get("id") or b.get("photoId") if isinstance(b, dict) else None
if pid:
    s, b = call(
        "PUT",
        f"/api/v1/technician/jobs/{off}/vehicle-photo/{pid}/content",
        token=tok,
        raw=jpg,
        ct="application/octet-stream",
    )
    print("vp upload:", s, json.dumps(b, default=str)[:250])
    s, b = call(
        "POST",
        f"/api/v1/technician/jobs/{off}/vehicle-photo/{pid}/complete",
        token=tok,
        body={},
    )
    save("vp_complete", "POST", "complete", s, None, b)
    print("vp complete:", s, json.dumps(b, default=str)[:250])
    s, b = call("GET", f"/api/v1/technician/jobs/{off}/vehicle-photo", token=tok)
    print("vp get:", s, json.dumps(b, default=str)[:250])
    s, b = call(
        "GET", f"/api/v1/technician/jobs/{off}/vehicle-photo/content", token=tok
    )
    print("vp content:", s, str(b)[:120])
    s, b = call("DELETE", f"/api/v1/technician/jobs/{off}/vehicle-photo", token=tok)
    save("vp_delete", "DELETE", "vehicle-photo", s, None, b)
    print("vp delete:", s, json.dumps(b, default=str)[:250])
# evidence DELETE on disposable (use OFF1 ENG-OIL-01: init+upload, then delete, verify gone)
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/init",
    token=tok,
    body={
        "type": "PHOTO",
        "mime": "image/jpeg",
        "bytes": len(jpg),
        "sha256": sha,
        "capturedAt": "2026-11-30T10:00:00Z",
        "captureSource": "CAMERA",
        "width": 1280,
        "height": 720,
        "captionEn": "QA del",
    },
)
ev = b.get("id") if isinstance(b, dict) else None
print("ev init:", s, ev)
if ev:
    s2, _ = call(
        "PUT",
        f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/{ev}/content",
        token=tok,
        raw=jpg,
        ct="application/octet-stream",
    )
    print("ev upload:", s2)
    s, b = call(
        "DELETE",
        f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/{ev}",
        token=tok,
    )
    save("ev_delete", "DELETE", "evidence", s, None, b)
    print("ev delete:", s, json.dumps(b, default=str)[:250])
    s, b = call(
        "GET",
        f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence/{ev}/content",
        token=tok,
    )
    print("ev content after delete:", s, str(b)[:150])
print("done vp+evdel")
