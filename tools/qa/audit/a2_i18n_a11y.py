import sys, os, re, json, glob

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

evdir("audit2")
ta = tok("techA")
s, notifs, _ = call(
    "GET",
    "/api/v1/technician/notifications/paged?page=0&size=5&unreadOnly=true",
    token=ta,
)
print("tech unread after UI mark-all:", s, brief(notifs, 200))
save("audit2/i18n-markall-verify.json", {"status": s, "body": redact(notifs)})


# --- Bundle comparison per client x lang ---
def flatten(d, prefix=""):
    out = {}
    if isinstance(d, dict):
        for k, v in d.items():
            out.update(flatten(v, prefix + k + "."))
    else:
        out[prefix[:-1]] = d
    return out


summary = {}
for client in ["platform_admin", "workshop_admin", "technician"]:
    s_en, en, _ = call(
        "GET", f"/api/v1/i18n/ui-messages/{client}/bundle?lang=en", token=ta
    )
    en_flat = flatten(en.get("catalogs", en) if isinstance(en, dict) else {})
    summary[client] = {}
    for lang in ["es", "fr", "ar", "de"]:
        s, b, _ = call(
            "GET", f"/api/v1/i18n/ui-messages/{client}/bundle?lang={lang}", token=ta
        )
        bf = (
            flatten(b.get("catalogs", b) if isinstance(b, dict) else {})
            if isinstance(b, dict)
            else {}
        )
        common = [k for k in bf if k in en_flat]
        identical = [
            k
            for k in common
            if bf.get(k) == en_flat.get(k)
            and isinstance(bf.get(k), str)
            and re.search(r"[A-Za-z]", str(bf.get(k)))
        ]
        missing = [k for k in en_flat if k not in bf]
        summary[client][lang] = {
            "status": s,
            "keys": len(bf),
            "enKeys": len(en_flat),
            "identicalToEn": len(identical),
            "missingVsEn": len(missing),
            "identicalSample": identical[:15],
            "missingSample": missing[:10],
        }
        print(
            client,
            lang,
            summary[client][lang]["status"],
            "keys",
            len(bf),
            "identical",
            len(identical),
            "missing",
            len(missing),
            "sampleIdentical=",
            identical[:5],
        )
save("audit2/i18n-bundles.json", summary)

# --- A11Y static scan ---
dart_files = []
for base in [
    "client/apps/platform_admin_app/lib",
    "client/apps/workshop_admin_app/lib",
    "client/apps/technician_app/lib",
    "client/packages",
]:
    dart_files += glob.glob(os.path.join(ROOT, base, "**/*.dart"), recursive=True)
icon_buttons = 0
with_tooltip = 0
semantics_labels = 0
merge_semantics = 0
for f in dart_files:
    t = open(f, encoding="utf-8", errors="replace").read()
    semantics_labels += len(re.findall(r"Semantics\s*\(", t))
    merge_semantics += len(re.findall(r"MergeSemantics\s*\(", t))
    for m in re.finditer(r"IconButton\s*\(", t):
        icon_buttons += 1
        window = t[m.start() : m.start() + 400]
        if "tooltip" in window:
            with_tooltip += 1
print(
    f"IconButton occurrences: {icon_buttons}, with tooltip nearby: {with_tooltip}, Semantics(: {semantics_labels}, MergeSemantics: {merge_semantics}"
)

# contrast: extract 0xFFRRGGBB constants from theme/palette files and compute worst pairs among frequent colors
colors = {}
for f in dart_files:
    if (
        "theme" in f.lower()
        or "palette" in f.lower()
        or "color" in f.lower()
        or "token" in f.lower()
    ):
        t = open(f, encoding="utf-8", errors="replace").read()
        for hx in re.findall(r"Color\(0x([0-9A-Fa-f]{8})\)", t):
            colors[hx.upper()] = colors.get(hx.upper(), 0) + 1
print(
    "palette colors found:",
    len(colors),
    sorted(colors.items(), key=lambda kv: -kv[1])[:12],
)


def lum(hex8):
    r, g, b = (
        int(hex8[2:4], 16) / 255,
        int(hex8[4:6], 16) / 255,
        int(hex8[6:8], 16) / 255,
    )

    def f(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)


def contrast(a, b):
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return round((hi + 0.05) / (lo + 0.05), 2)


pairs = []
top = [c for c, _ in sorted(colors.items(), key=lambda kv: -kv[1])[:10]]
for a in top:
    for b in top:
        if a < b:
            pairs.append((contrast(a, b), a, b))
pairs.sort()
saved = {
    "iconButtons": icon_buttons,
    "iconButtonsWithTooltipNearby": with_tooltip,
    "semantics": semantics_labels,
    "mergeSemantics": merge_semantics,
    "paletteTop": top,
    "lowestContrastPairs": pairs[:10],
    "i18n": summary,
}
save("audit2/a11y-static.json", saved)
print("lowest contrast pairs:", pairs[:6])
print("done")
