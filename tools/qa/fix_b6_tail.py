"""One-off: replace the broken tail of rem_gate_b6.py."""

import ast

path = r"E:\syed_moiz_ali\bitlogix\truereport\tools\qa\rem_gate_b6.py"
src = open(path, encoding="utf-8").read()
idx = src.index("# delivery (fake) on the smoke job")
head = src[:idx]
tail = """# delivery (fake) on the smoke job: baseline env has no allowlist, so a
# non-allowlisted recipient must 403 (allowlisted E2E passed in Batch 5)
import uuid as _uu2
s, sent = call(
    "POST",
    f"/api/v1/workshop/jobs/{jid}/deliveries",
    body={"channel": "EMAIL", "language": "en"},
    ,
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
out["public_pdf_matches_admin"] = pubblob == admin_blob
print("public pdf:", len(pubblob), "matches admin:", out["public_pdf_matches_admin"], flush=True)
assert out["public_pdf_matches_admin"], (len(pubblob), len(admin_blob))

# revoke link -> public + pdf dead
s, rev = call("POST", f"/api/v1/workshop/jobs/{jid}/revoke", tok=admT,
              body={"reason": "B6 smoke revoke"})
out["revoke"] = s
print("revoke ->", s, flush=True)
assert s == 200, rev
live_dead = pdf_dead = False
try:
    urllib.request.urlopen(urllib.request.Request(pub, headers={"Accept": "text/html"}), timeout=20)
except urllib.error.HTTPError as e:
    live_dead = e.code in (404, 410)
try:
    urllib.request.urlopen(urllib.request.Request(pub + "/pdf", headers={"Accept": "application/pdf"}), timeout=20)
except urllib.error.HTTPError as e:
    pdf_dead = e.code in (404, 410)
out["public_dead_after_revoke"] = live_dead
out["public_pdf_dead_after_revoke"] = pdf_dead
out["revoked_fetch_dead"] = live_dead
print("public dead:", live_dead, "| public pdf dead:", pdf_dead, flush=True)
assert live_dead and pdf_dead, out
json.dump(out, open(f"{EV}/smoke/flow.json", "w"), indent=2, default=str)
print("B6 FLOW DONE", flush=True)
"""
open(path, "w", encoding="utf-8", newline="").write(head + tail)
ast.parse(open(path, encoding="utf-8").read())
print("tail replaced, syntax ok")
