"""Phase B route matrix v2: batched contexts, incremental CSV, double-settle, pixel class."""

from playwright.sync_api import sync_playwright
import json, csv, os

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
HAR = EV + "/har"
for d in (SS, HAR):
    os.makedirs(d, exist_ok=True)
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
WSA = fix["workshopA"]
ITEM = "01a22b6b-40b8-7580-ada9-0699cd1b289f"
ROUTES = [
    ("/", "root"),
    ("/signin", "signin"),
    ("/dashboard", "dashboard"),
    ("/workshops", "workshops"),
    ("/workshops/new", "workshops_new"),
    ("/workshops/add-staff", "add_staff"),
    ("/workshops/register", "register"),
    (f"/workshops/{WSA}", "workshop_detail"),
    ("/workshops/does-not-exist", "workshop_bogus"),
    ("/workshops/123/details", "id_details_probe"),
    ("/checklist", "checklist_root"),
    ("/checklist/items", "checklist_items"),
    ("/checklist/items/new", "checklist_new"),
    (f"/checklist/items/{ITEM}/edit", "checklist_edit"),
    ("/checklist/categories", "checklist_categories"),
    ("/checklist/option-sets", "option_sets"),
    ("/checklist/health", "health"),
    ("/configuration", "config_root"),
    ("/configuration/statuses", "config_statuses"),
    ("/configuration/enums", "config_enums"),
    ("/configuration/dropdowns", "config_dropdowns"),
    ("/configuration/transitions", "transitions"),
    ("/configuration/translations", "translations"),
    ("/reports", "reports_root"),
    ("/reports/document-types", "doctypes"),
    ("/profile", "profile"),
    ("/profile/languages", "languages"),
    ("/settings", "settings_root"),
    ("/settings/languages", "settings_languages"),
    ("/audit-log", "audit_log"),
    ("/master-library", "ml_root"),
    ("/master-library/categories", "ml_categories"),
    ("/master-library/option-sets", "ml_optsets"),
    ("/master-library/new", "ml_new"),
    (f"/master-library/{ITEM}/edit", "ml_edit"),
    ("/config-health", "config_health"),
    ("/document-types", "doctypes_alias"),
    ("/languages", "languages_alias"),
    ("/data-catalogues", "catalogues"),
    ("/equipment", "equipment"),
    ("/no-such-route-xyz", "unknown"),
]
CSV = EV + "/routes.csv"
HDR = [
    "route",
    "state",
    "final_url",
    "final_url_settled",
    "expected",
    "redirect_ok",
    "pixels",
    "console_errors",
    "failed_requests",
    "screenshot",
    "verdict",
]
if not os.path.exists(CSV):
    open(CSV, "w", newline="", encoding="utf-8").write(",".join(HDR) + "\n")


def enable_sem(pg):
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=30000)
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        pg.wait_for_timeout(800)
    except Exception:
        pass


def classify(pg):
    try:
        txt = pg.evaluate("document.body.innerText.slice(0,2000)")
    except Exception:
        txt = ""
    t = txt or ""
    if "Sign in to Portal" in t or "Corporate Email Address" in t:
        return "signin"
    if "Page not found" in t or "404" in t[:200] or "not found" in t.lower()[:300]:
        return "notfound?"
    if len(t.strip()) < 30:
        return "blank/loading"
    return "app:" + t[:80].replace("\n", " ")


def visit(pg, route, tag, width, state, har_tag):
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
            if r.status >= 400 and "127.0.0.1:8080" in r.url:
                fails.append(f"{r.status} {r.url[:140]}")
        except:
            pass

    pg.on("response", onresp)
    pg.goto(BASE + route, wait_until="domcontentloaded", timeout=60000)
    pg.wait_for_timeout(6000)
    url1 = pg.url.replace(BASE, "")
    pg.wait_for_timeout(4000)
    url2 = pg.url.replace(BASE, "")
    pix = classify(pg)
    shot = f"{SS}/{tag}__{width}.png"
    pg.screenshot(path=shot)
    return url1, url2, pix, errs, fails, shot


def append(row):
    import csv as c

    with open(CSV, "a", newline="", encoding="utf-8") as f:
        c.DictWriter(f, fieldnames=HDR).writerow(row)


import sys

MODE = sys.argv[1] if len(sys.argv) > 1 else "out"
WIDTH = int(sys.argv[2]) if len(sys.argv) > 2 else 1440
STATE = (
    sys.argv[3]
    if len(sys.argv) > 3
    else ("signed-out" if MODE == "out" else "signed-in")
)
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    if MODE == "out":
        for i in range(0, len(ROUTES), 6):
            batch = ROUTES[i : i + 6]
            ctx = b.new_context(viewport={"width": WIDTH, "height": 900})
            pg = ctx.new_page()
            for route, tag in batch:
                try:
                    u1, u2, pix, errs, fails, shot = visit(
                        pg, route, tag + "_out", WIDTH, STATE, f"out{i}"
                    )
                    ok = u2 == "/signin"
                    append(
                        {
                            "route": route,
                            "state": STATE,
                            "final_url": u1,
                            "final_url_settled": u2,
                            "expected": "/signin",
                            "redirect_ok": ok,
                            "pixels": pix[:100],
                            "console_errors": " | ".join(errs[:5]),
                            "failed_requests": " | ".join(fails[:5]),
                            "screenshot": shot,
                            "verdict": "PASS" if ok else "REVIEW",
                        }
                    )
                    print(
                        "OUT",
                        route,
                        u1,
                        "->",
                        u2,
                        "|",
                        pix[:60],
                        "| errs:",
                        len(errs),
                        "fails:",
                        len(fails),
                        flush=True,
                    )
                except Exception as e:
                    append(
                        {
                            "route": route,
                            "state": STATE,
                            "final_url": "",
                            "final_url_settled": "",
                            "expected": "/signin",
                            "redirect_ok": False,
                            "pixels": "",
                            "console_errors": str(e)[:200],
                            "failed_requests": "",
                            "screenshot": "",
                            "verdict": "BLOCKED",
                        }
                    )
                    print("OUT", route, "BLOCKED", str(e)[:150], flush=True)
            ctx.close()
    b.close()
print("done", MODE)
