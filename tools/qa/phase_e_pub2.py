"""Phase E public assets: photo/video/pdf/vehicle-photo + IDOR + headers."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"


def get(path, accept="*/*"):
    r = urllib.request.Request(
        BASE + path,
        headers={"Accept": accept, "User-Agent": "Mozilla/5.0 QA"},
        method="GET",
    )
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            return resp.status, resp.read(), dict(resp.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)


def save(n, p, s, b, h, head=200):
    body = (
        b[:head].decode("utf-8", "replace") if isinstance(b, bytes) else str(b)[:head]
    )
    open(f"{REQ}/{n}.json", "w").write(
        json.dumps(
            {
                "path": p,
                "status": s,
                "headers": {
                    k: h.get(k)
                    for k in (
                        "Content-Type",
                        "Cache-Control",
                        "X-Content-Type-Options",
                        "Content-Security-Policy",
                        "X-Frame-Options",
                        "Referrer-Policy",
                        "Content-Disposition",
                    )
                    if h.get(k)
                },
                "bodyHead": body,
            },
            indent=2,
            default=str,
        )[:2500]
    )


pub = json.load(open(EV + "/public_link.json"))
token = pub["url"].rsplit("/r/", 1)[-1]
derivs = json.load(open(EV + "/public_derivatives.json"))["photoVideo"]
import re as _re

html0 = (
    urllib.request.urlopen(
        urllib.request.Request(BASE + f"/r/{token}", headers={"Accept": "text/html"}),
        timeout=60,
    )
    .read()
    .decode("utf-8", "replace")
)
vids = sorted(set(_re.findall(r"/video/([0-9a-f\-]{36})", html0)))
photo = [d[1] for d in derivs if d[0] == "photo"][0]
video = vids[0]
print("videos embedded:", len(vids), flush=True)
print("photo id:", photo, "video id:", video, flush=True)
s, b, h = get(f"/r/{token}/photo/{photo}")
save("pub_photo", "photo", s, b, h)
print(
    "photo:",
    s,
    h.get("Content-Type"),
    h.get("Cache-Control"),
    len(b) if isinstance(b, bytes) else "",
    flush=True,
)
if s == 200:
    open(EV + "/public_photo_sample.jpg", "wb").write(b)
s, b, h = get(f"/r/{token}/video/{video}")
save("pub_video", "video", s, b, h)
print(
    "video:",
    s,
    h.get("Content-Type"),
    h.get("Cache-Control"),
    len(b) if isinstance(b, bytes) else "",
    flush=True,
)
s, b, h = get(f"/r/{token}/pdf")
save("pub_pdf", "pdf", s, b, h)
print(
    "pdf:",
    s,
    h.get("Content-Type"),
    h.get("Content-Disposition"),
    len(b) if isinstance(b, bytes) else "",
    flush=True,
)
if s == 200:
    open(EV + "/pdf/jobA_public.pdf", "wb").write(b)
s, b, h = get(f"/r/{token}/vehicle-photo")
save("pub_vehiclephoto", "vehicle-photo", s, b, h)
print("vehicle-photo:", s, flush=True)
# IDOR: random derivative UUID under valid token
s, b, h = get(f"/r/{token}/photo/01a22b6b-869c-766f-9b6a-b62b271ba2d1")
save("pub_photo_idor", "photo-random-uuid", s, b, h)
print("idor random uuid:", s, flush=True)
# wrong token, valid derivative
s, b, h = get(f"/r/doesnotexist1234567890abcdef/photo/{photo}")
save("pub_photo_badtoken", "photo-bad-token", s, b, h)
print("bad token photo:", s, flush=True)
# random token page body (enumeration check)
s, b, h = get("/r/doesnotexist1234567890abcdef")
blen = len(b) if isinstance(b, bytes) else 0
print("random page:", s, blen, "neutral:", blen < 2000, flush=True)
print("PUB2 DONE", flush=True)
