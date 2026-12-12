import sys, os, re, json, uuid, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

evdir("Q2")
spec = json.load(open(os.path.join(EV, "Q0/openapi.json"), encoding="utf-8"))
schemas = spec.get("components", {}).get("schemas", {})
ops = []
for path, methods in sorted(spec.get("paths", {}).items()):
    for m, op in methods.items():
        if m == "parameters":
            continue
        ops.append(
            {
                "method": m.upper(),
                "path": path,
                "op": op.get("operationId"),
                "params": op.get("parameters", []),
                "responses": op.get("responses", {}),
            }
        )

KNOWN = {
    "01a23108-b945-7ed8-a7c1-af8c38a8011d": "WorkshopA",
    "01a23108-b961-7286-afcf-12ee63aad69e": "WorkshopB",
    "01a26b99-dc00-7845-85c8-0cbd35eea231": "E2EWorkshop",
    "01a26ba0-1273-731f-8e43-3de22b6109d4": "Job1",
    "01a26ba4-ba4d-7d1b-821b-c2e5399646a6": "Job2",
    "01a2310d-dd9a-7b7f-93f9-c9017919b0b8": "TPL30",
    "01a2310d-dd9a-7293-bb0d-aabbab89eb52": "TPL30v1",
    "01a2310d-dc4f-70c2-b585-9aa875712253": "CATEng",
    "01a2310d-dc55-7c71-9786-d6d9116ea6af": "EngOilV",
    "01a23108-ba57-7e3e-afb9-b60bb84094cb": "TechA",
}
UUIDS = list(KNOWN.keys())


def fill_path(path, mode):
    # mode: happy | unknown
    def repl(m):
        name = m.group(1)
        if mode == "unknown":
            return str(uuid.UUID(int=uuid.uuid4().int & ((1 << 127) - 1)))
        lname = name.lower()
        if "itemcode" in lname or name == "code" and False:
            return "ENG-OIL-01"
        if name in ("code", "lang", "locale"):
            return "en"
        if name == "client":
            return "platform_admin"
        if name == "entityType":
            return "ITEM"
        if name == "setCode":
            return "ISSUE_TYPE"
        if name == "enumCode":
            return "result"
        if name == "statusType":
            return "JOB_STATUS"
        if name == "entity":
            return "ITEM"
        if name == "field":
            return "label"
        if name == "type":
            return "PHOTO"
        if "token" in lname:
            return "bogus-token-audit"
        if "workshop" in lname:
            return KNOWN and "01a23108-b945-7ed8-a7c1-af8c38a8011d"
        if "version" in lname:
            return "01a2310d-dd9a-7293-bb0d-aabbab89eb52"
        if "job" in lname:
            return "01a26ba0-1273-731f-8e43-3de22b6109d4"
        if "categor" in lname:
            return "01a2310d-dc4f-70c2-b585-9aa875712253"
        if "template" in lname:
            return "01a2310d-dd9a-7b7f-93f9-c9017919b0b8"
        if "item" in lname:
            return "01a2310d-dc55-7c71-9786-d6d9116ea6af"
        if "user" in lname or "technician" in lname:
            return "01a23108-ba57-7e3e-afb9-b60bb84094cb"
        return UUIDS[0]

    return re.sub(r"\{([^}]+)\}", repl, path)


def expected_role(path):
    if path.startswith("/api/v1/platform"):
        return "platform"
    if path.startswith("/api/v1/workshop"):
        return "workshopA"
    if path.startswith("/api/v1/technician"):
        return "techA"
    if path.startswith("/api/v1/auth"):
        return "platform"  # any authenticated
    return ["platform", "workshopA", "techA"]


def wrong_role_for(path):
    r = expected_role(path)
    if isinstance(r, list):
        return "techA"
    return {"platform": "techA", "workshopA": "platform", "techA": "workshopA"}[r]


def query_for(op, mode):
    qs = []
    for p in op.get("params", []):
        if p.get("in") != "query":
            continue
        name = p["name"]
        if mode == "badpage" and name in ("page", "size"):
            qs.append(f"{name}={'-1' if name == 'page' else '101'}")
            continue
        if p.get("required"):
            sch = p.get("schema", {})
            if sch.get("type") == "integer":
                qs.append(f"{name}=0")
            elif sch.get("format") == "date":
                qs.append(f"{name}=2026-12-01")
            else:
                # guess by name
                if name == "lang":
                    qs.append("lang=en")
                elif name == "format":
                    qs.append("format=json")
                elif name == "state":
                    qs.append("state=PENDING_REVIEW")
                else:
                    qs.append(f"{name}=x")
    return ("?" + "&".join(qs)) if qs else ""


def schema_check(op, body):
    r200 = op.get("responses", {}).get("200", {})
    sch = None
    for ct, v in r200.get("content", {}).items():
        sch = v.get("schema")
        break
    if not sch:
        return "no-schema"
    ref = sch.get("$ref", "")
    if ref:
        name = ref.split("/")[-1]
        props = schemas.get(name, {}).get("properties", {})
        if isinstance(body, dict):
            missing = [k for k in props if k not in body]
            return f"object keys={len(body)} schemaProps={len(props)} missingInResp={len(missing)}"
        if isinstance(body, list):
            return f"array len={len(body)} schemaProps={len(props)}"
        return f"type={type(body).__name__}"
    if sch.get("type") == "array":
        return f"array len={len(body) if isinstance(body, list) else '?'}"
    if sch.get("type") == "object":
        return "object"
    return str(sch.get("type"))


roles = {}
for r in ["platform", "workshopA", "workshopB", "techA"]:
    try:
        roles[r] = tok(r)
        print("token", r, "ok")
    except Exception as e:
        print("token", r, "FAIL", e)

rows = []
case_file = open(os.path.join(EV, "Q2/cases.jsonl"), "w", encoding="utf-8")


def run_case(op, case, role, path, body=None, headers=None):
    token = roles.get(role) if role else None
    status, resp, ms = call(op["method"], path, token=token, body=body, headers=headers)
    if status == 401 and role:
        # session may have been invalidated by a logout case; refresh and retry once
        try:
            roles[role] = (
                tok(role)
                if TOKENS.get(role) is None
                else login(
                    {
                        "platform": "platform@truereport.test",
                        "workshopA": "admin.a@truereport.test",
                        "workshopB": "admin.b@truereport.test",
                        "techA": "tech.a@truereport.test",
                    }[role]
                )["accessToken"]
            )
            TOKENS[role] = roles[role]
            status, resp, ms = call(
                op["method"], path, token=roles[role], body=body, headers=headers
            )
        except Exception:
            pass
    rec = {
        "method": op["method"],
        "path": op["path"],
        "case": case,
        "role": role or "anon",
        "url": path,
        "status": status,
        "ms": ms,
        "resp": redact(resp)
        if not isinstance(resp, str) or len(resp) < 2000
        else resp[:2000],
    }
    case_file.write(json.dumps(rec, ensure_ascii=False, default=str) + "\n")
    return status, resp, ms


for idx, op in enumerate(ops, 1):
    exp = expected_role(op["path"])
    exp_role = exp[0] if isinstance(exp, list) else exp
    is_get = op["method"] == "GET"
    has_params = any(p.get("in") == "query" for p in op.get("params", []))
    # case: anonymous
    p_anon = fill_path(op["path"], "happy") + query_for(op, "normal")
    s, r, ms = run_case(op, "anon", None, p_anon)
    verdict_anon = (
        "PASS" if s in (401, 403) else ("INFO-public" if s == 200 else f"CHECK({s})")
    )
    rows.append((idx, op, "anon", "-", s, verdict_anon, ms, ""))
    # case: wrong role (skip logout endpoints: any authenticated role may log out, and executing them kills sessions)
    wr = wrong_role_for(op["path"])
    p_wr = fill_path(op["path"], "happy") + query_for(op, "normal")
    is_logout = op["path"].rstrip("/").endswith(("logout", "logout-all"))
    if is_logout:
        rows.append(
            (
                idx,
                op,
                "wrong-role:SKIPPED-logout",
                "-",
                "-",
                "SKIPPED",
                0,
                "any authenticated role may log out; covered in FULLFLOW P1.11",
            )
        )
    elif is_get:
        s2, r2, ms2 = run_case(op, "wrong-role", wr, p_wr)
        verdict_wr = (
            "FAIL-200-wrong-role"
            if s2 == 200
            else ("PASS" if s2 in (401, 403, 404) else f"CHECK({s2})")
        )
        rows.append((idx, op, "wrong-role:" + wr, "-", s2, verdict_wr, ms2, ""))
    else:
        # mutating: wrong role with empty body (must not succeed)
        s2, r2, ms2 = run_case(op, "wrong-role", wr, p_wr, body={})
        verdict_wr = (
            "FAIL-2xx-wrong-role"
            if 200 <= s2 < 300
            else ("PASS" if s2 in (400, 401, 403, 404, 409, 422) else f"CHECK({s2})")
        )
        rows.append((idx, op, "wrong-role:" + wr, "-", s2, verdict_wr, ms2, ""))
    # case: unknown id (only paths with params)
    if "{" in op["path"]:
        p_unk = fill_path(op["path"], "unknown") + query_for(op, "normal")
        if is_get:
            s3, r3, ms3 = run_case(op, "unknown-id", exp_role, p_unk)
            verdict_unk = "PASS" if s3 == 404 else ("CHECK-" + str(s3))
            rows.append((idx, op, "unknown-id", "-", s3, verdict_unk, ms3, ""))
    # case: happy GET with expected role (GET only; mutating happy covered by FULLFLOW + curated creates)
    if is_get:
        p_h = fill_path(op["path"], "happy") + query_for(op, "normal")
        s4, r4, ms4 = run_case(op, "happy", exp_role, p_h)
        sc = schema_check(op, r4) if s4 == 200 else "-"
        verdict_h = "PASS" if s4 == 200 else f"CHECK({s4})"
        rows.append((idx, op, "happy:" + exp_role, "-", s4, verdict_h, ms4, sc))
    # case: malformed body for mutating (expected role, empty {})
    if is_logout or op["path"].endswith("/content/backfill"):
        rows.append(
            (
                idx,
                op,
                "malformed-empty:SKIPPED-logout",
                "-",
                "-",
                "SKIPPED",
                0,
                "would invalidate driver session; logout semantics covered in FULLFLOW P1.11",
            )
        )
    elif not is_get:
        p_m = fill_path(op["path"], "happy") + query_for(op, "normal")
        s5, r5, ms5 = run_case(op, "malformed-empty", exp_role, p_m, body={})
        verdict_m = (
            "PASS"
            if s5 in (400, 403, 404, 409, 415, 422)
            else ("CHECK-" + str(s5) + "-accepted-empty-body")
        )
        rows.append(
            (idx, op, "malformed-empty:" + exp_role, "-", s5, verdict_m, ms5, "")
        )
    # case: bad pagination
    if (
        has_params
        and is_get
        and any(p.get("name") in ("page", "size") for p in op.get("params", []))
    ):
        p_b = fill_path(op["path"], "happy") + query_for(op, "badpage")
        s6, r6, ms6 = run_case(op, "bad-pagination", exp_role, p_b)
        verdict_b = "PASS" if s6 == 400 else ("CHECK-" + str(s6))
        rows.append(
            (idx, op, "bad-pagination", p_b.split("?")[-1], s6, verdict_b, ms6, "")
        )
    if idx % 50 == 0:
        print(f"...{idx}/{len(ops)} cases so far {len(rows)}")
case_file.close()

from collections import Counter

verdicts = Counter(r[5].split("(")[0] for r in rows)
print("verdict counts:", dict(verdicts))
lines = [
    "# API-RESULTS — executed cases per endpoint (Q2 driver)",
    "",
    "Driver: tools/qa/audit/q2_driver.py · Raw pairs: evidence/Q2/cases.jsonl (redacted). Happy-path executed for GETs; mutating happy paths covered by FULLFLOW.1 evidence + malformed/wrong-role here (no mass-create pollution).",
    "",
    f"Total cases: {len(rows)} · Verdicts: {dict(verdicts)}",
    "",
    "| # | Method | Path | Case | Status | Verdict | ms | Schema/Note |",
    "|---|---|---|---|---|---|---|---|",
]
for idx, op, case, extra, status, verdict, ms, note in rows:
    lines.append(
        f"| {idx} | {op['method']} | `{op['path']}` | {case} | {status} | {verdict} | {ms} | {str(note)[:120]} |"
    )
open(os.path.join(OUT, "API-RESULTS.md"), "w", encoding="utf-8").write(
    "\n".join(lines) + "\n"
)
save("Q2/summary.json", {"cases": len(rows), "verdicts": dict(verdicts)})
print("API-RESULTS.md written")
