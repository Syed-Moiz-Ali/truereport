"""Phase B route matrix v4: console-gated settle ([Auth] restore + 8s)."""

from playwright.sync_api import sync_playwright
import json, csv, os, sys, time

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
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
MODE = sys.argv[1]  # out | in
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


def wait_restore(logs, timeout_s=100):
    t0 = time.time()
    while time.time() - t0 < timeout_s:
        if any("[Auth] restore" in l for l in logs):
            return True
        time.sleep(0.5)
    return False


def visit(pg, route, logs, errs, fails):
    pg.goto(BASE + route, wait_until="domcontentloaded", timeout=60000)
    booted = wait_restore(logs)
    time.sleep(8)
    try:
        fin = pg.url.replace(BASE, "")
    except Exception:
        fin = ""
    tag = route.replace("/", "_").replace(":", "") or "root"
    shot = f"{SS}/{tag}_{TAG}__{WIDTH}.png"
    try:
        pg.screenshot(path=shot)
    except Exception:
        shot = ""
    return booted, fin, shot


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    if MODE == "out":
        for i, route in enumerate(ROUTES):
            ctx = b.new_context(viewport={"width": WIDTH, "height": 900})
            pg = ctx.new_page()
            logs = []
            errs = []
            fails = []
            pg.on(
                "console",
                lambda m: (
                    logs.append(m.text[:200]),
                    errs.append(f"{m.type}: {m.text[:200]}")
                    if m.type == "error"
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
                booted, fin, shot = visit(pg, route, logs, errs, fails)
                exp = "/signin"
                ok = fin == exp
                row = {
                    "route": route,
                    "state": STATE,
                    "final_url": fin,
                    "expected": exp,
                    "redirect_ok": ok,
                    "console_errors": " | ".join(errs[:5]),
                    "failed_requests": " | ".join(fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS"
                    if (ok and booted)
                    else (
                        "NO-REDIRECT"
                        if booted and not ok
                        else ("NOBOOT" if not booted else "REVIEW")
                    ),
                }
                print(
                    "OUT",
                    route,
                    "->",
                    fin,
                    "booted:",
                    booted,
                    "| errs:",
                    len(errs),
                    "fails:",
                    len(fails),
                    flush=True,
                )
            except Exception as e:
                row = {
                    "route": route,
                    "state": STATE,
                    "final_url": "",
                    "expected": "/signin",
                    "redirect_ok": False,
                    "console_errors": str(e)[:200],
                    "failed_requests": "",
                    "screenshot": "",
                    "verdict": "BLOCKED",
                }
                print("OUT", route, "BLOCKED", str(e)[:150], flush=True)
            with open(CSV, "a", newline="", encoding="utf-8") as f:
                csv.DictWriter(f, fieldnames=HDR).writerow(row)
            ctx.close()
    else:
        ctx0 = b.new_context(
            viewport={"width": WIDTH, "height": 900},
            **({"is_mobile": True, "has_touch": True} if WIDTH < 700 else {}),
        )
        pg0 = ctx0.new_page()
        pg0.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=60000)
        try:
            pg0.wait_for_selector("flt-semantics-placeholder", timeout=90000)
        except Exception:
            pass
        pg0.wait_for_timeout(2000)
        try:
            pg0.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            pg0.wait_for_timeout(1200)
        except Exception:
            pass
        pg0.locator('[aria-label="name@truereport.local"]').click(force=True)
        pg0.keyboard.type("platform@truereport.test", delay=5)
        pg0.locator('[aria-label="Enter your password"]').click(force=True)
        pg0.keyboard.type("Truereport#Local123", delay=5)
        pg0.keyboard.press("Enter")
        pg0.wait_for_timeout(9000)
        print("login lands:", pg0.url.replace(BASE, ""), flush=True)
        ctx0.storage_state(path=EV + "/storage_state.json")
        ctx0.close()
        kw = {
            "viewport": {"width": WIDTH, "height": 900},
            "storage_state": EV + "/storage_state.json",
        }
        if WIDTH < 700:
            kw.update(is_mobile=True, has_touch=True)
        for route in ROUTES:
            ctx = b.new_context(**kw)
            pg = ctx.new_page()
            logs = []
            errs = []
            fails = []
            pg.on(
                "console",
                lambda m: (
                    logs.append(m.text[:200]),
                    errs.append(f"{m.type}: {m.text[:200]}")
                    if m.type == "error"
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
                booted, fin, shot = visit(pg, route, logs, errs, fails)
                exp = IN_EXPECT.get(route, route)
                ok = fin == exp
                row = {
                    "route": route,
                    "state": STATE,
                    "final_url": fin,
                    "expected": exp,
                    "redirect_ok": ok,
                    "console_errors": " | ".join(errs[:5]),
                    "failed_requests": " | ".join(fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS"
                    if (ok and booted and not errs and not fails)
                    else ("REVIEW" if booted else "NOBOOT"),
                }
                print(
                    "IN",
                    route,
                    "->",
                    fin,
                    "exp:",
                    exp,
                    "booted:",
                    booted,
                    "| errs:",
                    len(errs),
                    "fails:",
                    len(fails),
                    flush=True,
                )
            except Exception as e:
                row = {
                    "route": route,
                    "state": STATE,
                    "final_url": "",
                    "expected": IN_EXPECT.get(route, route),
                    "redirect_ok": False,
                    "console_errors": str(e)[:200],
                    "failed_requests": "",
                    "screenshot": "",
                    "verdict": "BLOCKED",
                }
                print("IN", route, "BLOCKED", str(e)[:150], flush=True)
            with open(CSV, "a", newline="", encoding="utf-8") as f:
                csv.DictWriter(f, fieldnames=HDR).writerow(row)
            ctx.close()
    b.close()
print("done", MODE, WIDTH)
