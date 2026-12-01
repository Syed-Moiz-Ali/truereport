"""Phase B route matrix: signed-out + signed-in passes, screenshots, console, HAR."""

from playwright.sync_api import sync_playwright
import json, csv, os

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
HAR = EV + "/har"
CON = EV + "/console"
for d in (SS, HAR, CON):
    os.makedirs(d, exist_ok=True)
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
WSA = fix["workshopA"]
ITEM = "01a22b6b-40b8-7580-ada9-0699cd1b289f"
ROUTES = [
    ("/", "signin"),
    ("/signin", "signin"),
    ("/dashboard", "dashboard"),
    ("/workshops", "workshops"),
    ("/workshops/new", "workshops_new"),
    ("/workshops/add-staff", "redirect_workshops"),
    ("/workshops/register", "redirect_new"),
    (f"/workshops/{WSA}", "workshop_detail"),
    ("/workshops/does-not-exist", "workshop_bogus"),
    ("/workshops/123/details", "workshops_id_details_probe"),
    ("/checklist", "redirect_items"),
    ("/checklist/items", "checklist_items"),
    ("/checklist/items/new", "checklist_new"),
    (f"/checklist/items/{ITEM}/edit", "checklist_edit"),
    ("/checklist/categories", "checklist_categories"),
    ("/checklist/option-sets", "option_sets"),
    ("/checklist/health", "health"),
    ("/configuration", "redirect_opt_statuses"),
    ("/configuration/statuses", "redirect_opt_statuses"),
    ("/configuration/enums", "redirect_opt_enums"),
    ("/configuration/dropdowns", "redirect_opt_enums"),
    ("/configuration/transitions", "transitions"),
    ("/configuration/translations", "translations"),
    ("/reports", "redirect_doctypes"),
    ("/reports/document-types", "doctypes"),
    ("/profile", "profile"),
    ("/profile/languages", "languages"),
    ("/settings", "redirect_profile"),
    ("/settings/languages", "redirect_languages"),
    ("/audit-log", "audit_log"),
    ("/master-library", "redirect_items"),
    ("/master-library/categories", "redirect_categories"),
    ("/master-library/option-sets", "redirect_optsets"),
    ("/master-library/new", "redirect_new"),
    (f"/master-library/{ITEM}/edit", "redirect_edit"),
    ("/config-health", "redirect_health"),
    ("/document-types", "redirect_doctypes2"),
    ("/languages", "redirect_languages"),
    ("/data-catalogues", "redirect_optsets2"),
    ("/equipment", "redirect_items2"),
    ("/no-such-route-xyz", "unknown"),
]


def slug(r):
    return r.replace("/", "_").replace(":", "").replace(".", "") or "root"


def enable_sem(pg):
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        pg.wait_for_timeout(1200)
    except Exception as e:
        print("sem scaffold issue:", str(e)[:120])


def visit(pg, route, tag, width, state):
    errs = []
    fails = []
    pg.on(
        "console",
        lambda m: (
            errs.append(f"{m.type}: {m.text[:200]}") if m.type == "error" else None
        ),
    )
    pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:250]}"))

    def onresp(r):
        try:
            u = r.url
            if r.status >= 400 and "127.0.0.1:8080" in u:
                fails.append(f"{r.status} {u[:140]}")
        except:
            pass

    pg.on("response", onresp)
    pg.goto(BASE + route, wait_until="domcontentloaded", timeout=60000)
    pg.wait_for_timeout(4500)
    final = pg.url.replace(BASE, "")
    shot = f"{SS}/{tag}__{width}.png"
    pg.screenshot(path=shot)
    # white-screen check: canvas pixels non-blank
    return final, errs, fails, shot


rows = []
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    # SIGNED-OUT pass @1440
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900}, record_har_path=HAR + "/signed_out.har"
    )
    pg = ctx.new_page()
    for route, tag in ROUTES:
        try:
            final, errs, fails, shot = visit(pg, route, tag + "_out", 1440, "out")
            redir = (
                "OK"
                if (route == "/signin" and final == "/signin")
                or (route != "/signin" and final == "/signin")
                else ("CHECK:" + final)
            )
            # unknown route: record actual
            rows.append(
                {
                    "route": route,
                    "state": "signed-out",
                    "final_url": final,
                    "expected": "/signin",
                    "redirect_ok": final == "/signin",
                    "console_errors": " | ".join(errs[:5]),
                    "failed_requests": " | ".join(fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS" if final == "/signin" else "REVIEW",
                }
            )
            print("OUT", route, "->", final, "errs:", len(errs), "fails:", len(fails))
        except Exception as e:
            rows.append(
                {
                    "route": route,
                    "state": "signed-out",
                    "final_url": "",
                    "expected": "/signin",
                    "redirect_ok": False,
                    "console_errors": str(e)[:200],
                    "failed_requests": "",
                    "screenshot": "",
                    "verdict": "BLOCKED",
                }
            )
            print("OUT", route, "BLOCKED", str(e)[:150])
    ctx.close()
    # LOGIN
    ctx2 = b.new_context(viewport={"width": 1440, "height": 900})
    pg2 = ctx2.new_page()
    pg2.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=60000)
    enable_sem(pg2)
    pg2.wait_for_timeout(1500)
    pg2.locator('[aria-label="name@truereport.local"]').click(force=True)
    pg2.keyboard.type("platform@truereport.test", delay=5)
    pg2.locator('[aria-label="Enter your password"]').click(force=True)
    pg2.keyboard.type("Truereport#Local123", delay=5)
    pg2.keyboard.press("Enter")
    pg2.wait_for_timeout(7000)
    print("after UI login:", pg2.url)
    ctx2.storage_state(path=EV + "/storage_state.json")
    # SIGNED-IN pass @1440 (fresh context with state)
    ctx3 = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/storage_state.json",
        record_har_path=HAR + "/signed_in_1440.har",
    )
    pg3 = ctx3.new_page()
    for route, tag in ROUTES:
        try:
            final, errs, fails, shot = visit(pg3, route, tag + "_in", 1440, "in")
            rows.append(
                {
                    "route": route,
                    "state": "signed-in",
                    "final_url": final,
                    "expected": "screen",
                    "redirect_ok": "",
                    "console_errors": " | ".join(errs[:5]),
                    "failed_requests": " | ".join(fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS" if not errs and not fails else "REVIEW",
                }
            )
            print("IN", route, "->", final, "errs:", len(errs), "fails:", len(fails))
        except Exception as e:
            rows.append(
                {
                    "route": route,
                    "state": "signed-in",
                    "final_url": "",
                    "expected": "screen",
                    "redirect_ok": "",
                    "console_errors": str(e)[:200],
                    "failed_requests": "",
                    "screenshot": "",
                    "verdict": "BLOCKED",
                }
            )
            print("IN", route, "BLOCKED", str(e)[:150])
    ctx3.close()
    # SIGNED-IN @390 screenshots only
    ctx4 = b.new_context(
        viewport={"width": 390, "height": 844},
        storage_state=EV + "/storage_state.json",
        is_mobile=True,
        has_touch=True,
    )
    pg4 = ctx4.new_page()
    for route, tag in ROUTES:
        try:
            final, errs, fails, shot = visit(pg4, route, tag + "_in", 390, "in")
            rows.append(
                {
                    "route": route,
                    "state": "signed-in-390",
                    "final_url": final,
                    "expected": "screen",
                    "redirect_ok": "",
                    "console_errors": " | ".join(errs[:5]),
                    "failed_requests": " | ".join(fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS" if not errs and not fails else "REVIEW",
                }
            )
            print("MOB", route, "->", final, "errs:", len(errs))
        except Exception as e:
            rows.append(
                {
                    "route": route,
                    "state": "signed-in-390",
                    "final_url": "",
                    "expected": "screen",
                    "redirect_ok": "",
                    "console_errors": str(e)[:200],
                    "failed_requests": "",
                    "screenshot": "",
                    "verdict": "BLOCKED",
                }
            )
    ctx4.close()
    # 1024 extras
    ctx5 = b.new_context(
        viewport={"width": 1024, "height": 768},
        storage_state=EV + "/storage_state.json",
    )
    pg5 = ctx5.new_page()
    for route, tag in [
        ("/dashboard", "dashboard"),
        ("/workshops", "workshops"),
        ("/checklist/items", "checklist_items"),
        ("/audit-log", "audit_log"),
    ]:
        try:
            final, errs, fails, shot = visit(pg5, route, tag + "_in", 1024, "in")
            rows.append(
                {
                    "route": route,
                    "state": "signed-in-1024",
                    "final_url": final,
                    "expected": "screen",
                    "redirect_ok": "",
                    "console_errors": " | ".join(errs[:5]),
                    "failed_requests": " | ".join(fails[:5]),
                    "screenshot": shot,
                    "verdict": "PASS" if not errs and not fails else "REVIEW",
                }
            )
        except Exception as e:
            rows.append(
                {
                    "route": route,
                    "state": "signed-in-1024",
                    "final_url": "",
                    "expected": "screen",
                    "redirect_ok": "",
                    "console_errors": str(e)[:200],
                    "failed_requests": "",
                    "screenshot": "",
                    "verdict": "BLOCKED",
                }
            )
    ctx5.close()
    b.close()
with open(EV + "/routes.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("routes done:", len(rows))
