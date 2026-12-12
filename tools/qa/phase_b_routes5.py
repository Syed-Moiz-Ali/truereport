"""Phase B route matrix v5: one context, page per route, full console dump, restore-gated."""

from playwright.sync_api import sync_playwright
import json, csv, os, sys, time

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
CON = EV + "/console"
for d in (SS, CON):
    os.makedirs(d, exist_ok=True)
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
WSA = fix["workshopA"]
ITEM = "01a22b6b-40b8-7580-ada9-0699cd1b289f"
ROUTES = [
    "/",
    "/signin",
    "/dashboard",
    "/workshops",
    "/workshops/new",
    "/workshops/add-staff",
    "/workshops/register",
    f"/workshops/{WSA}",
    "/workshops/does-not-exist",
    "/workshops/123/details",
    "/checklist",
    "/checklist/items",
    "/checklist/items/new",
    f"/checklist/items/{ITEM}/edit",
    "/checklist/categories",
    "/checklist/option-sets",
    "/checklist/health",
    "/configuration",
    "/configuration/statuses",
    "/configuration/enums",
    "/configuration/dropdowns",
    "/configuration/transitions",
    "/configuration/translations",
    "/reports",
    "/reports/document-types",
    "/profile",
    "/profile/languages",
    "/settings",
    "/settings/languages",
    "/audit-log",
    "/master-library",
    "/master-library/categories",
    "/master-library/option-sets",
    "/master-library/new",
    f"/master-library/{ITEM}/edit",
    "/config-health",
    "/document-types",
    "/languages",
    "/data-catalogues",
    "/equipment",
    "/no-such-route-xyz",
]
IN_EXPECT = {
    "/": "/dashboard",
    "/signin": "/dashboard",
    "/dashboard": "/dashboard",
    "/workshops": "/workshops",
    "/workshops/new": "/workshops/new",
    "/workshops/add-staff": "/workshops",
    "/workshops/register": "/workshops/new",
    f"/workshops/{WSA}": f"/workshops/{WSA}",
    "/checklist": "/checklist/items",
    "/master-library": "/checklist/items",
    "/master-library/categories": "/checklist/categories",
    "/master-library/option-sets": "/checklist/option-sets",
    "/master-library/new": "/checklist/items/new",
    f"/master-library/{ITEM}/edit": f"/checklist/items/{ITEM}/edit",
    "/config-health": "/checklist/health",
    "/document-types": "/reports/document-types",
    "/languages": "/profile/languages",
    "/data-catalogues": "/checklist/option-sets",
    "/equipment": "/checklist/items",
    "/settings": "/profile",
    "/settings/languages": "/profile/languages",
    "/configuration": "/checklist/option-sets?tab=statuses",
    "/configuration/statuses": "/checklist/option-sets?tab=statuses",
    "/configuration/enums": "/checklist/option-sets?tab=enums",
    "/configuration/dropdowns": "/checklist/option-sets?tab=enums",
    "/reports": "/reports/document-types",
}
MODE = sys.argv[1]
WIDTH = int(sys.argv[2]) if len(sys.argv) > 2 else 1440
TAG = "out" if MODE == "out" else "in"
STATE = f"signed-out-{WIDTH}" if MODE == "out" else f"signed-in-{WIDTH}"
CSV = EV + "/routes.csv"
HDR = [
    "route",
    "state",
    "final_url",
    "expected",
    "redirect_ok",
    "console_errors",
    "failed_requests",
    "screenshot",
    "verdict",
]


def slug(route):
    return (route.replace("/", "_").replace(":", "") or "root").strip("_") or "root"


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    if MODE == "out":
        ctx = b.new_context(viewport={"width": WIDTH, "height": 900})
        for route in ROUTES:
            pg = ctx.new_page()
            logs = []
            errs = []
            fails = []
            pg.on(
                "console",
                lambda m: (
                    logs.append(f"{m.type}: {m.text[:220]}"),
                    errs.append(f"{m.type}: {m.text[:220]}")
                    if m.type in ("error",)
                    else None,
                ),
            )
            pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:250]}"))
            pg.on(
                "response",
                lambda r: (
                    fails.append(f"{r.status} {r.url[:140]}")
                    if (r.status >= 400 and "127.0.0.1:8080" in r.url)
                    else None
                ),
            )
            try:
                pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
                t0 = time.time()
                booted = False
                while time.time() - t0 < 150:
                    if any("[Auth] restore" in l for l in logs):
                        booted = True
                        break
                    time.sleep(1)
                elapsed = round(time.time() - t0, 1)
                time.sleep(8)
                try:
                    fin = pg.url.replace(BASE, "")
                except Exception:
                    fin = ""
                tag = f"{slug(route)}_{TAG}"
                shot = f"{SS}/{tag}__{WIDTH}.png"
                try:
                    pg.screenshot(path=shot)
                except Exception:
                    shot = ""
                open(f"{CON}/{tag}__{WIDTH}.log", "w", encoding="utf-8").write(
                    "\n".join(logs[:120])
                )
                exp = "/signin"
                ok = fin == exp
                v = (
                    "PASS"
                    if (ok and booted)
                    else (
                        "NO-REDIRECT"
                        if booted and not ok
                        else ("SLOWBOOT" if not booted else "REVIEW")
                    )
                )
                print(
                    f"OUT {route} -> {fin} boot={elapsed}s restored={booted} | errs:{len(errs)} fails:{len(fails)}",
                    flush=True,
                )
            except Exception as e:
                exp = "/signin"
                fin = ""
                shot = ""
                v = "BLOCKED"
                print(f"OUT {route} BLOCKED {str(e)[:150]}", flush=True)
            with open(CSV, "a", newline="", encoding="utf-8") as f:
                csv.DictWriter(f, fieldnames=HDR).writerow(
                    {
                        "route": route,
                        "state": STATE,
                        "final_url": fin,
                        "expected": exp,
                        "redirect_ok": (fin == exp),
                        "console_errors": " | ".join(errs[:5]),
                        "failed_requests": " | ".join(fails[:5]),
                        "screenshot": shot,
                        "verdict": v,
                    }
                )
            pg.close()
        ctx.close()
    b.close()
print("done", MODE, WIDTH)
