"""Phase B signed-in leg: UI login once, then all routes with 60s settle budget."""

from playwright.sync_api import sync_playwright
import json, csv, os, time

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
CON = EV + "/console"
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
    "/workshops/does-not-exist": "/workshops/does-not-exist",
    "/workshops/123/details": "/workshops/123/details",
    "/checklist": "/checklist/items",
    "/checklist/items": "/checklist/items",
    "/checklist/items/new": "/checklist/items/new",
    f"/checklist/items/{ITEM}/edit": f"/checklist/items/{ITEM}/edit",
    "/checklist/categories": "/checklist/categories",
    "/checklist/option-sets": "/checklist/option-sets",
    "/checklist/health": "/checklist/health",
    "/configuration": "/checklist/option-sets?tab=statuses",
    "/configuration/statuses": "/checklist/option-sets?tab=statuses",
    "/configuration/enums": "/checklist/option-sets?tab=enums",
    "/configuration/dropdowns": "/checklist/option-sets?tab=enums",
    "/configuration/transitions": "/profile",
    "/configuration/translations": "/configuration/translations",
    "/reports": "/reports/document-types",
    "/reports/document-types": "/reports/document-types",
    "/profile": "/profile",
    "/profile/languages": "/profile/languages",
    "/settings": "/profile",
    "/settings/languages": "/profile/languages",
    "/audit-log": "/audit-log",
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
    "/no-such-route-xyz": "/no-such-route-xyz",
}
WIDTH = 1440
TAG = "in"
STATE = "signed-in-1440"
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
    "notes",
]


def slug(route):
    return (
        route.replace("/", "_").replace(":", "").replace("?", "_").replace("=", "-")
        or "root"
    ).strip("_") or "root"


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx0 = b.new_context(viewport={"width": WIDTH, "height": 900})
    pg0 = ctx0.new_page()
    pg0.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=90000)
    try:
        pg0.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    pg0.wait_for_timeout(3000)
    try:
        pg0.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        pg0.wait_for_timeout(1500)
    except Exception:
        pass
    pg0.locator('[aria-label="name@truereport.local"]').click(force=True)
    pg0.keyboard.type("platform@truereport.test", delay=5)
    pg0.locator('[aria-label="Enter your password"]').click(force=True)
    pg0.keyboard.type("Truereport#Local123", delay=5)
    pg0.keyboard.press("Enter")
    t0 = time.time()
    while time.time() - t0 < 60:
        time.sleep(2)
        try:
            u = pg0.url.replace(BASE, "")
        except Exception:
            break
        if u in ("/dashboard", "/workshops"):
            break
    print("login lands:", pg0.url.replace(BASE, ""), flush=True)
    ctx0.storage_state(path=EV + "/storage_state.json")
    ctx0.close()
    ctx = b.new_context(
        viewport={"width": WIDTH, "height": 900},
        storage_state=EV + "/storage_state.json",
    )
    for route in ROUTES:
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:220]}")
                if m.type in ("error",)
                else None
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
        exp = IN_EXPECT.get(route, route)
        t0 = time.time()
        fin = ""
        try:
            pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
            try:
                pg.wait_for_selector(
                    "flt-semantics-placeholder, flt-glass-pane", timeout=120000
                )
            except Exception:
                pass
            t1 = time.time()
            while time.time() - t1 < 45:
                try:
                    fin = pg.url.replace(BASE, "")
                except Exception:
                    break
                if fin == exp:
                    break
                time.sleep(1)
            time.sleep(3)
            try:
                fin = pg.url.replace(BASE, "")
            except Exception:
                pass
            tag = f"{slug(route)}_{TAG}"
            shot = f"{SS}/{tag}__{WIDTH}.png"
            try:
                pg.screenshot(path=shot)
            except Exception:
                shot = ""
            open(f"{CON}/{tag}__{WIDTH}.log", "w", encoding="utf-8").write(
                f"final={fin} expected={exp}\n" + "\n".join(errs[:30])
            )
            ok = fin == exp
            v = (
                "PASS"
                if (ok and not errs and not fails)
                else ("REVIEW" if ok else "MISMATCH")
            )
            print(
                f"IN {route} -> {fin} exp:{exp} | errs:{len(errs)} fails:{len(fails)} [{v}]",
                flush=True,
            )
        except Exception as e:
            exp = IN_EXPECT.get(route, route)
            shot = ""
            v = "BLOCKED"
            print(f"IN {route} BLOCKED {str(e)[:150]}", flush=True)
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
                    "notes": "",
                }
            )
        pg.close()
    ctx.close()
    b.close()
print("done in 1440")
