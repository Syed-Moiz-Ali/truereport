import sys, os, re, json, glob

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

evdir("Q8")
results = {}

# TODO/FIXME/XXX/HACK in server + client lib (excluding build/.dart_tool)
todos = []
for base in [
    "server/src/main/java",
    "client/apps/platform_admin_app/lib",
    "client/apps/workshop_admin_app/lib",
    "client/apps/technician_app/lib",
    "client/packages",
]:
    for f in glob.glob(os.path.join(ROOT, base, "**/*.*"), recursive=True):
        if "/build/" in f.replace("\\", "/"):
            continue
        try:
            lines = open(f, encoding="utf-8", errors="replace").read().splitlines()
        except Exception:
            continue
        for i, line in enumerate(lines, 1):
            m = re.search(r"\b(TODO|FIXME|XXX|HACK)\b", line)
            if m:
                todos.append(
                    {
                        "file": os.path.relpath(f, ROOT),
                        "line": i,
                        "kind": m.group(1),
                        "text": line.strip()[:160],
                    }
                )
print(f"TODO/FIXME count: {len(todos)}")
for t in todos[:20]:
    print(t)
results["todos"] = todos

# Hardcoded secrets / URLs / emails in source (pattern names only, values redacted in output file)
secret_hits = []
patterns = {
    "password_literal": re.compile(
        r'(?i)(password|passwd|secret|api[_-]?key)\s*[:=]\s*[\'"][^\'"]{6,}[\'"]'
    ),
    "localhost_url": re.compile(r"https?://(localhost|127\.0\.0\.1)(:\d+)?"),
    "email_literal": re.compile(r"[\w.+-]+@(truereport\.test|gmail\.com|example\.com)"),
    "jwt_secret_like": re.compile(r"JWT_SECRET\s*=\s*'[^']+'"),
}
for base in [
    "server/src/main/java",
    "server/src/main/resources",
    "client/apps/platform_admin_app/lib",
    "client/apps/workshop_admin_app/lib",
    "client/apps/technician_app/lib",
]:
    for f in glob.glob(os.path.join(ROOT, base, "**/*.*"), recursive=True):
        if "/build/" in f.replace("\\", "/") or "i18n" in f.replace("\\", "/"):
            continue
        try:
            lines = open(f, encoding="utf-8", errors="replace").read().splitlines()
        except Exception:
            continue
        for i, line in enumerate(lines, 1):
            for kind, pat in patterns.items():
                if pat.search(line):
                    secret_hits.append(
                        {"file": os.path.relpath(f, ROOT), "line": i, "kind": kind}
                    )
                    break
from collections import Counter

print("secret/url pattern hits by kind:", Counter(h["kind"] for h in secret_hits))
for h in secret_hits[:30]:
    print(h)
results["secret_hits"] = secret_hits

# run-backend.ps1 committed secrets (file:line only)
rb_lines = (
    open(os.path.join(ROOT, "run-backend.ps1"), encoding="utf-8").read().splitlines()
)
rb_hits = [
    i for i, l in enumerate(rb_lines, 1) if re.search(r"(PASSWORD|SECRET|_KEY)=", l)
]
print("run-backend.ps1 secret assignment lines:", rb_hits)
results["run_backend_secret_lines"] = rb_hits

# String-built SQL: JdbcTemplate/JdbcClient/native query with concatenation or String.format/sql text blocks with SELECT
sql_hits = []
for f in glob.glob(
    os.path.join(ROOT, "server/src/main/java/**/*.java"), recursive=True
):
    text = open(f, encoding="utf-8", errors="replace").read()
    for i, line in enumerate(text.splitlines(), 1):
        if re.search(r"\b(SELECT|INSERT INTO|UPDATE|DELETE FROM)\b", line) and (
            "+" in line
            or "String.format" in line
            or '"""' in line
            or "jdbc" in line.lower()
        ):
            sql_hits.append(
                {
                    "file": os.path.relpath(f, ROOT),
                    "line": i,
                    "text": line.strip()[:160],
                }
            )
        if re.search(r"createQuery\s*\(|createNativeQuery\s*\(", line) and "+" in line:
            sql_hits.append(
                {
                    "file": os.path.relpath(f, ROOT),
                    "line": i,
                    "text": line.strip()[:160],
                }
            )
print(f"string-built SQL candidate lines: {len(sql_hits)}")
for h in sql_hits[:15]:
    print(h)
results["sql_candidates"] = sql_hits

# DateTime.now / LocalDateTime.now in tests (flakiness risk)
now_hits = []
for f in glob.glob(
    os.path.join(ROOT, "server/src/test/**/*.java"), recursive=True
) + glob.glob(os.path.join(ROOT, "client/**/test/**/*.dart"), recursive=True):
    text = open(f, encoding="utf-8", errors="replace").read()
    c = len(re.findall(r"(LocalDateTime|Instant|DateTime)\.now", text))
    if c:
        now_hits.append({"file": os.path.relpath(f, ROOT), "count": c})
print(
    f"test files using now(): {len(now_hits)} total {sum(x['count'] for x in now_hits)}"
)
results["test_now"] = now_hits

# Zero-importer Dart files (lib only, excluding main.dart)
import_counts = {}
dart_files = []
for base in [
    "client/apps/platform_admin_app/lib",
    "client/apps/workshop_admin_app/lib",
    "client/apps/technician_app/lib",
]:
    dart_files += glob.glob(os.path.join(ROOT, base, "**/*.dart"), recursive=True)
texts = {}
for f in dart_files:
    texts[f] = open(f, encoding="utf-8", errors="replace").read()
for f in dart_files:
    base = os.path.basename(f)
    cnt = sum(1 for g, t in texts.items() if g != f and base in t and ("import" in t))
    # crude: count files containing the basename in an import line
    cnt = sum(
        1
        for g, t in texts.items()
        if g != f
        and re.search(r"import[^'\"]*['\"][^'\"]*" + re.escape(base) + r"['\"]", t)
    )
    import_counts[os.path.relpath(f, ROOT)] = cnt
zero = [f for f, c in import_counts.items() if c == 0 and not f.endswith("main.dart")]
print(f"dart lib files: {len(dart_files)} zero-importer (excl main): {len(zero)}")
for z in zero[:30]:
    print(" zero:", z)
results["zero_importer_dart"] = zero
results["dart_import_counts_top"] = dict(
    sorted(import_counts.items(), key=lambda kv: -kv[1])[:10]
)

# Duplicated format helpers: files defining formatDate/formatNumber/toDaily etc.
helpers = {}
for f in dart_files:
    t = texts[f]
    for fn in re.findall(
        r"(?:String|DateTime|int)\s+(format\w+|to\w+Label\w*|plural\w*)\s*\(", t
    ):
        helpers.setdefault(fn, []).append(os.path.relpath(f, ROOT))
dups = {k: v for k, v in helpers.items() if len(v) > 1}
print("duplicate-ish helper names:", dups)
results["duplicate_helpers"] = dups

save("Q8/static.json", results)
print("Q8 done -> evidence/Q8/static.json")
