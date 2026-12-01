"""Batch 5: F-delivery + F-webhook E2E.

Requires API env: DELIVERY_ALLOWED_EMAIL_RECIPIENTS includes QA_EMAIL,
I18N provider libre optional (delivery only needs fake provider).
Run: python tools/qa/rem_b5_delivery.py
"""

import hashlib, hmac, json, os, urllib.request, urllib.error, uuid

EV = "docs/evidence/qa-2026-11-30/remediation/batch5"
os.makedirs(EV, exist_ok=True)
BASE = "http://127.0.0.1:8090"
QA_EMAIL = "qa.delivery@truereport.test"
WEBHOOK_SECRET = "change-me-local-only"
out = {}


def call(m, p, body=None, tok=None, hdrs=None, raw=None):
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    if hdrs:
        h.update(hdrs)
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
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
            return e.code, b


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


def sig(payload: str) -> str:
    return (
        "sha256="
        + hmac.new(
            WEBHOOK_SECRET.encode(), payload.encode(), hashlib.sha256
        ).hexdigest()
    )


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")

# sendable job comes from the full-flow driver (PUBLISHED + active link)
flow = json.load(open(f"{EV}/flow_job.json"))
jid = flow["jobId"]
out["job"] = flow
print("flow job:", flow, flush=True)
key = "b5-" + uuid.uuid4().hex[:8]

# F-delivery: send EMAIL to allowlisted recipient via fake provider
s, sent = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/deliveries",
    body={"channel": "EMAIL", "language": "es"},
    tok=admT,
    hdrs={"Idempotency-Key": key},
)
out["send"] = s
print("send ->", s, json.dumps(sent, default=str)[:300], flush=True)
assert s == 201, sent
did = sent["id"]
s, listed = call("GET", f"/api/v1/workshop/jobs/{jid}/deliveries", tok=admT)
out["list"] = (s, len(listed) if isinstance(listed, list) else listed)
print("list ->", s, flush=True)
assert s == 200 and any(d.get("id") == did for d in listed), listed


# F-webhook: FAILED first (makes the request retryable), then retry 200.
# The worker may deliver the first attempt on its own; markFailed is
# unconditional, so FAILED wins deterministically either way.
def attempts_of(did):
    s, rows = call("GET", f"/api/v1/workshop/jobs/{jid}/deliveries", tok=admT)
    assert s == 200, rows
    mine = [d for d in rows if d.get("id") == did][0]
    return mine.get("attemptHistory") or []


import time as _time

pmid1 = None
_deadline = _time.time() + 90
while _time.time() < _deadline and not pmid1:
    _atts = attempts_of(did)
    if _atts and _atts[0].get("providerMessageId"):
        pmid1 = _atts[0]["providerMessageId"]
        break
    _time.sleep(2)
assert pmid1, did
print("providerMessageId:", pmid1, flush=True)


# Let the worker pass finish first: the worker and this probe both write the
# request row, so fire the FAILED webhook only once the worker is done with
# attempt 1 (status settled out of QUEUED/RETRY_PENDING).
def _status():
    s, rows = call("GET", f"/api/v1/workshop/jobs/{jid}/deliveries", tok=admT)
    return [d for d in rows if d.get("id") == did][0].get("status")


_deadline = _time.time() + 90
while _time.time() < _deadline:
    _st = _status()
    if _st not in ("QUEUED", "RETRY_PENDING"):
        break
    _time.sleep(2)
print("settled status:", _status(), flush=True)
payload_f = json.dumps(
    {
        "eventId": "evt-b5-0-" + key,
        "providerMessageId": pmid1,
        "status": "FAILED",
        "errorCode": "E2E_PROBE",
        "errorMessage": "probe-induced failure for retry E2E",
    }
)
s, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload_f.encode(),
    hdrs={"X-Delivery-Signature": sig(payload_f), "Content-Type": "application/json"},
)
out["webhook_failed_first"] = s
print("webhook FAILED (induce retryable) ->", s, flush=True)
assert s == 200, out["webhook_failed_first"]

s, retried = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/deliveries/{did}/retry",
    body={},
    tok=admT,
    hdrs={"Idempotency-Key": key + "-r"},
)
out["retry"] = s
print("retry ->", s, json.dumps(retried, default=str)[:300], flush=True)
assert s == 200, retried

# provider message id for the NEW attempt (retry creates attempt 2)
pmid = None
_deadline = _time.time() + 60
while _time.time() < _deadline and not pmid:
    _atts = attempts_of(did)
    if len(_atts) > 1 and _atts[1].get("providerMessageId"):
        pmid = _atts[1]["providerMessageId"]
        break
    _time.sleep(2)
assert pmid, attempts_of(did)
print("retry providerMessageId:", pmid, flush=True)
out["delivery_row"] = {"id": did, "retry_providerMessageId": pmid}

# F-webhook: valid DELIVERED
payload = json.dumps(
    {"eventId": "evt-b5-1-" + key, "providerMessageId": pmid, "status": "DELIVERED"}
)
s, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload.encode(),
    hdrs={"X-Delivery-Signature": sig(payload), "Content-Type": "application/json"},
)
out["webhook_valid"] = s
print("webhook valid ->", s, flush=True)
assert s == 200, out["webhook_valid"]
# replay dedupe: same eventId again
s, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload.encode(),
    hdrs={"X-Delivery-Signature": sig(payload), "Content-Type": "application/json"},
)
out["webhook_replay"] = s
print("webhook replay ->", s, flush=True)
assert s == 200, out["webhook_replay"]
# invalid signature
s, bad = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload.encode(),
    hdrs={"X-Delivery-Signature": "sha256=00", "Content-Type": "application/json"},
)
out["webhook_bad_sig"] = (s, bad.get("code") if isinstance(bad, dict) else bad)
print("webhook bad sig ->", s, flush=True)
assert s == 401, bad
# missing signature header -> 400
r = urllib.request.Request(
    BASE + "/api/v1/delivery/webhooks/fake",
    data=payload.encode(),
    headers={"Content-Type": "application/json"},
    method="POST",
)
try:
    urllib.request.urlopen(r, timeout=15)
    out["webhook_missing"] = "unexpected-200"
    print("webhook missing -> UNEXPECTED 200", flush=True)
except urllib.error.HTTPError as e:
    out["webhook_missing"] = e.code
    print("webhook missing ->", e.code, flush=True)
assert out["webhook_missing"] == 400, out["webhook_missing"]
# FAILED marks the request failed (second delivery to keep DELIVERED one clean)
s, sent2 = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/deliveries",
    body={"channel": "EMAIL", "language": "es"},
    tok=admT,
    hdrs={"Idempotency-Key": key + "-2"},
)
assert s == 201, sent2
pmid2 = None
_deadline = _time.time() + 90
while _time.time() < _deadline and not pmid2:
    s, listed3 = call("GET", f"/api/v1/workshop/jobs/{jid}/deliveries", tok=admT)
    mine2 = [d for d in listed3 if d.get("id") == sent2["id"]][0]
    atts2 = mine2.get("attemptHistory") or []
    if atts2 and atts2[0].get("providerMessageId"):
        pmid2 = atts2[0]["providerMessageId"]
        break
    _time.sleep(2)
assert pmid2, mine2
payload2 = json.dumps(
    {
        "eventId": "evt-b5-2-" + key,
        "providerMessageId": pmid2,
        "status": "FAILED",
        "errorCode": "E2E_PROBE",
        "errorMessage": "probe failure",
    }
)
s, _ = call(
    "POST",
    "/api/v1/delivery/webhooks/fake",
    raw=payload2.encode(),
    hdrs={"X-Delivery-Signature": sig(payload2), "Content-Type": "application/json"},
)
out["webhook_failed"] = s
print("webhook FAILED ->", s, flush=True)
assert s == 200, out["webhook_failed"]

# cleanup
s, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/cancel",
    body={"reason": "B5 delivery probe cleanup"},
    tok=admT,
)
out["cleanup"] = s
print("cleanup ->", s, flush=True)
json.dump(out, open(f"{EV}/delivery.json", "w"), indent=2, default=str)
print("B5 DELIVERY+WEBHOOK OK", flush=True)
