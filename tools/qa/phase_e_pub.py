"""Phase E public report probes (signed-out)."""

import json, urllib.request, urllib.error, re

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"


def get(path, accept="text/html"):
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


def save(n, p, s, b, h):
    body = b[:300].decode("utf-8", "replace") if isinstance(b, bytes) else str(b)[:300]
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
        )[:3000]
    )


pub = json.load(open(EV + "/public_link.json"))
url = pub["url"]
token = url.rsplit("/r/", 1)[-1]
print("token:", token[:8] + "...", flush=True)
open(EV + "/public_token.txt", "w").write("REDACTED-token-len-%d" % len(token))
s, b, h = get(f"/r/{token}")
save("pub_page", "/r/token", s, b, h)
print("page:", s, h.get("Content-Type"), len(b), flush=True)
html = b.decode("utf-8", "replace")
print(
    "title:",
    (
        re.search(r"<title>(.*?)</title>", html).group(1)
        if re.search(r"<title>(.*?)</title>", html)
        else "?"
    )[:80],
    flush=True,
)
print(
    "has score100:",
    ("100" in html),
    "has gradeA:",
    (">A<" in html or "Grade A" in html),
    "has signame:",
    ("QA Technician" in html),
    flush=True,
)
ids = re.findall(r"/r/[A-Za-z0-9_\-]+/(photo|video)/([0-9a-f\-]{36})", html)
print("embedded derivatives:", len(ids), ids[:4], flush=True)
vpid = re.findall(r"vehicle-photo", html)
print("vehicle-photo refs:", len(vpid), flush=True)
s, b, h = get("/r/unavailable")
save("pub_unavailable", "/r/unavailable", s, b, h)
print("unavailable:", s, flush=True)
s, b, h = get("/r/doesnotexist1234567890abcdef")
save("pub_random", "/r/random", s, b, h)
print("random:", s, len(b), flush=True)
s, b, h = get("/report/" + token)
save("pub_report_alias", "/report/token", s, b, h)
print("alias:", s, flush=True)
open(EV + "/public_derivatives.json", "w").write(
    json.dumps({"photoVideo": ids[:10]}, indent=2)
)
print("PUB DONE", flush=True)
