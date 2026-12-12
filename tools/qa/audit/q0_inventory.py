import sys, os, re, json, urllib.request, glob, collections

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

evdir("Q0")
# 1. OpenAPI
raw = urllib.request.urlopen(BASE + "/v3/api-docs", timeout=60).read()
open(os.path.join(EV, "Q0/openapi.json"), "wb").write(raw)
spec = json.loads(raw)
paths = spec.get("paths", {})
ops = []
for path, methods in sorted(paths.items()):
    for m, op in methods.items():
        if m == "parameters":
            continue
        rb = op.get("requestBody", {}).get("content", {})
        req_schema = ""
        for ct, v in rb.items():
            req_schema = f"{ct}:{v.get('schema', {})}"
        codes = sorted(op.get("responses", {}).keys())
        sec = op.get("security")
        params = [
            (p.get("name"), p.get("in"), p.get("required"))
            for p in op.get("parameters", [])
        ]
        ops.append(
            {
                "method": m.upper(),
                "path": path,
                "op": op.get("operationId"),
                "tags": op.get("tags"),
                "security": sec,
                "params": params,
                "req": req_schema,
                "codes": codes,
            }
        )
print(
    f"openapi paths={len(paths)} operations={len(ops)} schemas={len(spec.get('components', {}).get('schemas', {}))}"
)
by_tag = collections.Counter()
for o in ops:
    for t in o["tags"] or ["(none)"]:
        by_tag[t] += 1
print("by tag:", dict(by_tag.most_common()))

# API-MATRIX.md
lines = [
    "# API-MATRIX — generated from /v3/api-docs (evidence/Q0/openapi.json)",
    "",
    f"Paths: {len(paths)} · Operations: {len(ops)} · Schemas: {len(spec.get('components', {}).get('schemas', {}))}",
    "",
    "## Operations by tag",
    "",
]
for t, c in by_tag.most_common():
    lines.append(f"- {t}: {c}")
lines += [
    "",
    "## All operations",
    "",
    "| # | Method | Path | OperationId | Tags | Security | Params | RequestBody | Response codes |",
    "|---|---|---|---|---|---|---|---|---|",
]
for i, o in enumerate(ops, 1):
    params = (
        "; ".join(f"{n}({i_}{'*' if r else ''})" for n, i_, r in o["params"]) or "-"
    )
    sec = "none(permitAll-ish)" if o["security"] is None else str(o["security"])
    lines.append(
        f"| {i} | {o['method']} | `{o['path']}` | {o['op']} | {','.join(o['tags'] or [])} | {sec} | {params} | {o['req']} | {','.join(o['codes'])} |"
    )
open(os.path.join(OUT, "API-MATRIX.md"), "w", encoding="utf-8").write(
    "\n".join(lines) + "\n"
)
save("Q0/operations.json", ops)

# 2. grep mappings in server java
anno_re = re.compile(r"@(Get|Post|Put|Patch|Delete)Mapping\s*\(([^)]*)\)", re.S)
class_re = re.compile(r'@RequestMapping\s*\(\s*"([^"]+)"')
found = []
for f in glob.glob(
    os.path.join(ROOT, "server/src/main/java/**/*.java"), recursive=True
):
    text = open(f, encoding="utf-8", errors="replace").read()
    base = ""
    m = class_re.search(text)
    if m:
        base = m.group(1)
    for mm in anno_re.finditer(text):
        arg = mm.group(2)
        strs = re.findall(r'"([^"]+)"', arg)
        sub = strs[0] if strs else ""
        found.append(
            {
                "file": os.path.relpath(f, ROOT),
                "method": mm.group(1).upper(),
                "base": base,
                "path": base + (sub if sub.startswith("/") or not sub else "/" + sub),
            }
        )
print(f"java mapping annotations: {len(found)}")
save("Q0/java_mappings.json", found)
spec_set = {(o["method"], o["path"]) for o in ops}


def norm(p):
    p = re.sub(r"\{[^}]+\}", "{}", p)
    return p.rstrip("/") or "/"


spec_norm = {(m, norm(p)) for m, p in spec_set}
java_norm = {(x["method"], norm(x["path"])) for x in found}
in_java_not_spec = sorted(java_norm - spec_norm)
in_spec_not_java = sorted(spec_norm - java_norm)
print("in java not spec:", len(in_java_not_spec), in_java_not_spec[:30])
print("in spec not java:", len(in_spec_not_java), in_spec_not_java[:30])
save(
    "Q0/reconcile.json",
    {
        "java_count": len(found),
        "spec_ops": len(ops),
        "in_java_not_spec": in_java_not_spec,
        "in_spec_not_java": in_spec_not_java,
    },
)

# 3. client routes
routers = {
    "platform": "client/apps/platform_admin_app/lib/src/platform_router.dart",
    "workshop": "client/apps/workshop_admin_app/lib/src/workshop_router.dart",
    "technician": "client/apps/technician_app/lib/src/technician_router.dart",
}
route_rows = []
for app, rel in routers.items():
    f = os.path.join(ROOT, rel)
    if not os.path.exists(f):
        # find router file by glob
        cands = glob.glob(
            os.path.join(ROOT, "client/apps/**/lib/src/*router*.dart"), recursive=True
        )
        route_rows.append(
            (app, "ROUTER NOT FOUND " + rel + " candidates=" + ",".join(cands))
        )
        continue
    text = open(f, encoding="utf-8", errors="replace").read()
    for m in re.finditer(r"path:\s*'([^']+)'", text):
        route_rows.append((app, m.group(1), rel))
print("routes found:", len(route_rows))
for r in route_rows[:10]:
    print(r)

# 4. migrations
mig_files = sorted(
    glob.glob(os.path.join(ROOT, "server/src/main/resources/db/migration/*.sql"))
)
tables = {}
fk_count = uniq_count = idx_count = 0
for f in mig_files:
    text = open(f, encoding="utf-8", errors="replace").read()
    fk_count += len(re.findall(r"FOREIGN KEY", text, re.I))
    uniq_count += len(re.findall(r"UNIQUE", text, re.I))
    idx_count += len(re.findall(r"CREATE\s+(UNIQUE\s+)?INDEX", text, re.I))
    for m in re.finditer(
        r"CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?`?([a-zA-Z0-9_]+)`?", text, re.I
    ):
        tables.setdefault(m.group(1), os.path.basename(f))
print(
    f"migration files={len(mig_files)} tables={len(tables)} fk={fk_count} unique={uniq_count} indexes={idx_count}"
)
save(
    "Q0/migrations.json",
    {
        "files": [os.path.basename(x) for x in mig_files],
        "tables": tables,
        "fk": fk_count,
        "unique": uniq_count,
        "indexes": idx_count,
    },
)

# INVENTORY.md
inv = [
    "# INVENTORY — AUDIT.1 Q0",
    "",
    "## API surface (from /v3/api-docs)",
    "",
    f"- Paths: {len(paths)} · Operations: {len(ops)} · Schemas: {len(spec.get('components', {}).get('schemas', {}))}",
    f"- Java mapping annotations found: {len(found)}",
]
inv += ["", "### Operations by tag", ""]
for t, c in by_tag.most_common():
    inv.append(f"- {t}: {c}")
inv += [
    "",
    "### Reconciliation (java annotations vs api-docs)",
    "",
    f"- In source annotations but NOT in api-docs (normalized): {len(in_java_not_spec)}",
    "",
]
for m, p in in_java_not_spec[:100]:
    inv.append(f"- `{m} {p}`")
inv += [
    "",
    f"- In api-docs but NOT found as annotations (normalized): {len(in_spec_not_java)}",
    "",
]
for m, p in in_spec_not_java[:100]:
    inv.append(f"- `{m} {p}`")
inv += [
    "",
    "## Client routes (from app routers)",
    "",
    "| App | Route path | Router file |",
    "|---|---|---|",
]
for r in route_rows:
    inv.append(f"| {r[0]} | `{r[1]}` | {r[2] if len(r) > 2 else ''} |")
inv += [
    "",
    "## Database migrations",
    "",
    f"- Files: {len(mig_files)} · CREATE TABLE names parsed: {len(tables)} · FOREIGN KEY mentions: {fk_count} · UNIQUE mentions: {uniq_count} · CREATE INDEX: {idx_count}",
    "",
    "| Table | First migration |",
    "|---|---|",
]
for tname in sorted(tables):
    inv.append(f"| `{tname}` | {tables[tname]} |")
open(os.path.join(OUT, "INVENTORY.md"), "w", encoding="utf-8").write(
    "\n".join(inv) + "\n"
)
print("INVENTORY.md + API-MATRIX.md written")
