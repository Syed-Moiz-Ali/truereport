"""Phase E QD-2: signature validation variants on scratch job (editable)."""

import json, urllib.request, urllib.error, base64

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"


def call(method, path, token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json", "Content-Type": "application/json"}
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:400]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT = login(fix["techA1"]["email"], "QaTest#2026!")
job = json.load(open(EV + "/spoof_job.json"))["id"]
cases = {
    "empty_base64": {
        "signerName": "QA",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": "",
        "mime": "image/png",
    },
    "invalid_base64": {
        "signerName": "QA",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": "!!!notbase64!!!",
        "mime": "image/png",
    },
    "wrong_mime": {
        "signerName": "QA",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(b"abc").decode(),
        "mime": "text/plain",
    },
    "one_char_name": {
        "signerName": "X",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(b"fakestroke-bytes-12345").decode(),
        "mime": "image/png",
    },
    "bad_method": {
        "signerName": "QA",
        "deviceId": "D1",
        "method": "FINGERPRINT",
        "signatureBase64": base64.b64encode(b"zzz").decode(),
        "mime": "image/png",
    },
    "oversize": {
        "signerName": "QA Oversize",
        "deviceId": "D1",
        "method": "DRAWN",
        "signatureBase64": base64.b64encode(b"Z" * 3000000).decode(),
        "mime": "image/png",
    },
}
out = {}
for name, bd in cases.items():
    s, b = call(
        "POST", f"/api/v1/technician/jobs/{job}/signature", token=techT, body=bd
    )
    req = {
        k: (v if k != "signatureBase64" else f"<{len(v)}chars>") for k, v in bd.items()
    }
    out[name] = {"status": s, "request": req, "response": b}
    print(name, s, json.dumps(b, default=str)[:150], flush=True)
open(EV + "/security/qd2_signature_matrix.json", "w").write(
    json.dumps(out, indent=2, default=str)
)
print("saved qd2", flush=True)
