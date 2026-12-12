"""Phase B route matrix v3: warm context, poll-until-stable, redirect expectations."""

from playwright.sync_api import sync_playwright
import json, csv, os, sys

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
# signed-in expectations (brief §2)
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


def poll_stable(pg, timeout_s=20):
    last = None
    stable = 0
    for _ in range(timeout_s * 2):
        pg.wait_for_timeout(500)
        try:
            cur = pg.url.replace(BASE, "")
        except Exception:
            return last or ""
        if cur == last:
            stable += 1
        else:
            stable = 0
        last = cur
        if stable >= 3 and cur:
            return cur
    return last or ""


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    if MODE == "out":
        ctx = b.new_context(viewport={"width": WIDTH, "height": 900})
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:200]}") if m.type == "error" else None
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
        pg.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=60000)
        fin = poll_stable(pg, 60)
        print("warmup final:", fin, flush=True)
        n0 = len(errs)
        m0 = len(fails)
        for route in ROUTES:
            try:
                pg.goto(BASE + route, wait_until="domcontentloaded", timeout=60000)
                fin = poll_stable(pg, 20)
                shot = f"{SS}/{route.replace('/', '_').replace(':', '') or 'root'}_{TAG}__{WIDTH}.png"
                pg.screenshot(path=shot)
                new_errs = errs[n0:]
                new_fails = fails[m0:]
                n0 = len(errs)
                m0 = len(fails)
                ok = fin == "/signin"
                row = {
                    "route": route,
                    "state": f"signed-out-{WIDTH}",
                    "final_url": fin,
                    "expected": "/signin",
                    "redirect_ok": ok,
                    "console_errors": " | ".join(new_errs[:5]),
                    "failed_requests": " | ".join(new_fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS" if ok else "REVIEW",
                }
                with open(CSV, "a", newline="", encoding="utf-8") as f:
                    csv.DictWriter(f, fieldnames=HDR).writerow(row)
                print(
                    "OUT",
                    route,
                    "->",
                    fin,
                    "| errs:",
                    len(new_errs),
                    "fails:",
                    len(new_fails),
                    flush=True,
                )
            except Exception as e:
                with open(CSV, "a", newline="", encoding="utf-8") as f:
                    csv.DictWriter(f, fieldnames=HDR).writerow(
                        {
                            "route": route,
                            "state": f"signed-out-{WIDTH}",
                            "final_url": "",
                            "expected": "/signin",
                            "redirect_ok": False,
                            "console_errors": str(e)[:200],
                            "failed_requests": "",
                            "screenshot": "",
                            "verdict": "BLOCKED",
                        }
                    )
                print("OUT", route, "BLOCKED", str(e)[:150], flush=True)
        ctx.close()
    else:
        # login via UI then warm signed-in context
        ctx0 = b.new_context(viewport={"width": WIDTH, "height": 900})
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
        pg0.wait_for_timeout(8000)
        print("login lands:", pg0.url.replace(BASE, ""), flush=True)
        ctx0.storage_state(path=EV + "/storage_state.json")
        ctx0.close()
        ctx = b.new_context(
            viewport={"width": WIDTH, "height": 900},
            storage_state=EV + "/storage_state.json",
        )
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:200]}") if m.type == "error" else None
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
        pg.goto(BASE + "/dashboard", wait_until="domcontentloaded", timeout=60000)
        print("warmup:", poll_stable(pg, 60), flush=True)
        n0 = len(errs)
        m0 = len(fails)
        for route in ROUTES:
            try:
                pg.goto(BASE + route, wait_until="domcontentloaded", timeout=60000)
                fin = poll_stable(pg, 20)
                exp = IN_EXPECT.get(route, route)
                shot = f"{SS}/{route.replace('/', '_').replace(':', '') or 'root'}_{TAG}__{WIDTH}.png"
                pg.screenshot(path=shot)
                new_errs = errs[n0:]
                new_fails = fails[m0:]
                n0 = len(errs)
                m0 = len(fails)
                ok = fin == exp
                row = {
                    "route": route,
                    "state": f"signed-in-{WIDTH}",
                    "final_url": fin,
                    "expected": exp,
                    "redirect_ok": ok,
                    "console_errors": " | ".join(new_errs[:5]),
                    "failed_requests": " | ".join(new_fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS"
                    if (ok and not new_errs and not new_fails)
                    else "REVIEW",
                }
                with open(CSV, "a", newline="", encoding="utf-8") as f:
                    csv.DictWriter(f, fieldnames=HDR).writerow(row)
                print(
                    "IN",
                    route,
                    "->",
                    fin,
                    "exp:",
                    exp,
                    "| errs:",
                    len(new_errs),
                    "fails:",
                    len(new_fails),
                    flush=True,
                )
            except Exception as e:
                with open(CSV, "a", newline="", encoding="utf-8") as f:
                    csv.DictWriter(f, fieldnames=HDR).writerow(
                        {
                            "route": route,
                            "state": f"signed-in-{WIDTH}",
                            "final_url": "",
                            "expected": IN_EXPECT.get(route, route),
                            "redirect_ok": False,
                            "console_errors": str(e)[:200],
                            "failed_requests": "",
                            "screenshot": "",
                            "verdict": "BLOCKED",
                        }
                    )
                print("IN", route, "BLOCKED", str(e)[:150], flush=True)
        ctx.close()
    b.close()
print("done", MODE, WIDTH)
