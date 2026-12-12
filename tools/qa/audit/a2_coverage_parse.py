import os, re, json, sys
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import ROOT, OUT, EV, evdir

evdir("audit2")
lines = [
    "# COVERAGE — AUDIT.2 Wave A baseline",
    "",
    "Measured locally 2026-12-13 on clean tree (mvn test with JaCoCo 0.8.13; flutter test --coverage per app). CI uploads added to .github/workflows/ci.yml (jacoco-report + flutter-coverage artifacts).",
    "",
]

# --- JaCoCo XML ---
xml_path = os.path.join(ROOT, "server/target/site/jacoco/jacoco.xml")
tree = ET.parse(xml_path)
root = tree.getroot()


def counters(elem):
    out = {}
    for c in elem.findall("counter"):
        out[c.get("type")] = (int(c.get("covered")), int(c.get("missed")))
    return out


def pct(cov, mis):
    t = cov + mis
    return round(100.0 * cov / t, 1) if t else 100.0


total = counters(root)
lines.append("## Server (JaCoCo, bundle TrueReport Server — 721 classes)")
lines.append("")
for ctype in ["LINE", "BRANCH", "METHOD", "CLASS"]:
    if ctype in total:
        cov, mis = total[ctype]
        lines.append(f"- {ctype}: {cov}/{cov + mis} = **{pct(cov, mis)}%**")
lines.append("")
# per package
pkgs = []
for package in root.findall("package"):
    c = counters(package)
    if "LINE" in c:
        cov, mis = c["LINE"]
        pkgs.append(
            (package.get("name"), cov, mis, pct(cov, mis), c.get("BRANCH", (0, 0)))
        )
pkgs.sort(key=lambda x: x[3])
lines.append("### Lowest-covered packages (LINE %)")
lines.append("")
lines.append("| Package | Line % | Covered | Missed | Branch cov/miss |")
lines.append("|---|---|---|---|---|")
for name, cov, mis, p, br in pkgs[:20]:
    lines.append(f"| `{name}` | {p}% | {cov} | {mis} | {br[0]}/{br[1]} |")
lines.append("")
lines.append("### Controllers (classes ending Controller, LINE %)")
lines.append("")
lines.append("| Controller class | Line % | Covered | Missed |")
lines.append("|---|---|---|---|")
ctrl_rows = []
for package in root.findall("package"):
    for cls in package.findall("class"):
        cname = cls.get("name", "")
        if cname.endswith("Controller"):
            c = counters(cls)
            if "LINE" in c:
                cov, mis = c["LINE"]
                ctrl_rows.append((cname, pct(cov, mis), cov, mis))
ctrl_rows.sort(key=lambda x: x[1])
for name, p, cov, mis in ctrl_rows:
    lines.append(f"| `{name}` | {p}% | {cov} | {mis} |")
lines.append("")
lines.append(
    f"- Controllers parsed: {len(ctrl_rows)}; lowest: {ctrl_rows[0][0]} {ctrl_rows[0][1]}% (if any). Full detail: server/target/site/jacoco (html+xml in CI artifacts)."
)
save_lines = "\n".join(lines)


# --- Flutter lcov ---
def parse_lcov(path):
    per_file = {}
    sf = None
    da_hit = da_tot = 0
    for line in open(path, encoding="utf-8", errors="replace"):
        line = line.strip()
        if line.startswith("SF:"):
            if sf:
                per_file[sf] = (da_hit, da_tot)
            sf = line[3:]
            da_hit = da_tot = 0
        elif line.startswith("DA:"):
            parts = line[3:].split(",")
            da_tot += 1
            if len(parts) > 1 and int(parts[1]) > 0:
                da_hit += 1
        elif line.startswith("end_of_record"):
            if sf:
                per_file[sf] = (da_hit, da_tot)
                sf = None
    if sf:
        per_file[sf] = (da_hit, da_tot)
    return per_file


flutter_lines = ["", "## Flutter (lcov DA lines, lib/ only)", ""]
flutter_summary = {}
for app in ["platform_admin_app", "workshop_admin_app", "technician_app"]:
    p = os.path.join(ROOT, f"client/apps/{app}/coverage/lcov.info")
    if not os.path.exists(p):
        flutter_lines.append(f"- {app}: NO lcov ({p})")
        continue
    per = parse_lcov(p)
    lib = {
        k: v
        for k, v in per.items()
        if ("/lib/" in k.replace("\\", "/") or k.replace("\\", "/").startswith("lib/"))
        and "/test/" not in k.replace("\\", "/")
    }
    hit = sum(v[0] for v in lib.values())
    tot = sum(v[1] for v in lib.values())
    pctv = round(100.0 * hit / tot, 1) if tot else 0
    flutter_summary[app] = {
        "line_pct": pctv,
        "hit": hit,
        "total": tot,
        "files": len(lib),
    }
    flutter_lines.append(
        f"- **{app}**: {hit}/{tot} = **{pctv}%** ({len(lib)} lib files)"
    )
    worst = sorted(
        lib.items(), key=lambda kv: kv[1][0] / kv[1][1] if kv[1][1] else 1.0
    )[:8]
    flutter_lines.append(
        "  Lowest files: "
        + "; ".join(
            f"{os.path.basename(k)} {round(100 * v[0] / v[1], 0) if v[1] else 0:.0f}%"
            for k, v in worst
            if v[1] > 20
        )
    )
save_lines += "\n".join(flutter_lines) + "\n"
open(os.path.join(OUT, "audit2/COVERAGE.md"), "w", encoding="utf-8").write(save_lines)
import json as _j

open(os.path.join(EV, "audit2/coverage_summary.json"), "w", encoding="utf-8").write(
    _j.dumps(
        {
            "jacoco_total": {k: list(v) for k, v in total.items()},
            "flutter": flutter_summary,
            "controllers_lowest": ctrl_rows[:10],
        },
        indent=2,
    )
)
print("\n".join(flutter_lines))
print("controllers:", len(ctrl_rows), "lowest5:", ctrl_rows[:5])
print("COVERAGE.md written")
