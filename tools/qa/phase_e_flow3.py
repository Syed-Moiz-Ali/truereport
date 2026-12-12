"""Phase E flow3: delivery send/list/retry + webhook matrix (needs published jobA)."""

import json, urllib.request, urllib.error, hmac, hashlib

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"


def call(
    method,
    path,
    token=None,
    body=None,
    headers=None,
    raw=None,
    ct="application/json",
    qs="",
):
    url = BASE + path + qs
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
        with urllib.request.urlopen(r, timeout=60) as resp:
            b = resp.read()
            ctype = resp.headers.get("Content-Type", "")
            if "json" in ctype or (b[:1] in (b"{", b"[")):
                try:
                    return (
                        resp.status,
                        json.loads(b.decode() or "null"),
                        dict(resp.headers),
                    )
                except Exception:
                    return resp.status, f"<{len(b)}b>", dict(resp.headers)
            return resp.status, (f"<{len(b)}b:{ctype}>", b), dict(resp.headers)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b), dict(e.headers)
        except Exception:
            return e.code, b[:600], dict(e.headers)


def login(e, pw):
    s, b, _ = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


def save(n, m, p, s, rb, rs):
    if isinstance(rs, tuple):
        rs = {"meta": rs[0]}
    open(f"{REQ}/{n}.json", "w").write(
        json.dumps(
            {"method": m, "path": p, "status": s, "request": rb, "response": rs},
            indent=2,
            default=str,
        )[:4000]
    )


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")
jobA = fix["jobId"]
s, b, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/deliveries",
    token=admT,
    body={"channel": "EMAIL", "language": "en"},
    headers={"Idempotency-Key": "qa-e-deliv-1"},
)
save("delivery_send", "POST", "deliveries", s, {"channel": "EMAIL"}, b)
print("send:", s, json.dumps(b, default=str)[:400], flush=True)
s2, b2, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/deliveries",
    token=admT,
    body={"channel": "EMAIL", "language": "en"},
    headers={"Idempotency-Key": "qa-e-deliv-1"},
)
save(
    "delivery_send_replay",
    "POST",
    "deliveries-replay",
    s2,
    {"idem": "qa-e-deliv-1"},
    b2,
)
print("send replay:", s2, flush=True)
s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}/deliveries", token=admT)
save("delivery_list", "GET", "deliveries", s, None, b)
print("list:", s, json.dumps(b, default=str)[:500], flush=True)
dels = b if isinstance(b, list) else (b.get("items") if isinstance(b, dict) else [])
first = dels[0] if dels else {}
did = first.get("id")
pmid = first.get("providerMessageId") or first.get("providerRef")
print(
    "delivery id:",
    did,
    "providerMsg:",
    pmid,
    "status:",
    first.get("status"),
    flush=True,
)
if did:
    s, b, _ = call(
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/deliveries/{did}/retry",
        token=admT,
        headers={"Idempotency-Key": "qa-e-deliv-retry1"},
    )
    save("delivery_retry", "POST", "retry", s, None, b)
    print("retry:", s, json.dumps(b, default=str)[:300], flush=True)
s, b, _ = call("GET", "/api/v1/platform/deliveries", token=platT)
save("platform_deliveries", "GET", "platform/deliveries", s, None, b)
print("platform:", s, json.dumps(b, default=str)[:300], flush=True)
# webhook matrix
SECRET = "change-me-local-only"


def sign(payload):
    return (
        "sha256="
        + hmac.new(SECRET.encode(), payload.encode(), hashlib.sha256).hexdigest()
    )


payload = json.dumps(
    {
        "eventId": "qa-e-evt-1",
        "providerMessageId": pmid or "unknown",
        "status": "DELIVERED",
    }
)
s, b, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload.encode(),
    ct="application/json",
    headers={"X-Delivery-Signature": sign(payload)},
)
save("webhook_valid", "POST", "webhook", s, {"eventId": "qa-e-evt-1"}, b)
print("webhook valid:", s, flush=True)
s, b, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload.encode(),
    ct="application/json",
    headers={"X-Delivery-Signature": sign(payload)},
)
save("webhook_replay", "POST", "webhook-replay", s, {"eventId": "qa-e-evt-1"}, b)
print("webhook replay:", s, flush=True)
s, b, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload.encode(),
    ct="application/json",
    headers={"X-Delivery-Signature": "sha256=deadbeef"},
)
save("webhook_badsig", "POST", "webhook-badsig", s, None, b)
print("webhook badsig:", s, flush=True)
s, b, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=b"not json",
    ct="application/json",
    headers={"X-Delivery-Signature": sign("not json")},
)
save("webhook_badjson", "POST", "webhook-badjson", s, None, b)
print("webhook badjson:", s, flush=True)
open(EV + "/delivery/webhook_matrix.json", "w").write(
    json.dumps({"note": "see api/requests/webhook_*.json"}, indent=2)
)
print("FLOW3 DONE", flush=True)
