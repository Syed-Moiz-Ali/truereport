"""Phase B route matrix v7 (final): poke-early, screenshot-then-read, 60s budget."""

from playwright.sync_api import sync_playwright
import json, csv, os, sys, time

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
MODE = sys.argv[1]
WIDTH = int(sys.argv[2]) if len(sys.argv) > 2 else 1440
TAG = "out" if MODE == "out" else "in"
STATE = f"signed-out-{WIDTH}" if MODE == "out" else f"signed-in-{WIDTH}"
EXP_OUT = "/signin"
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
    return (route.replace("/", "_").replace(":", "") or "root").strip("_") or "root"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": WIDTH, "height": 900})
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
        t0 = time.time()
        fin = ""
        try:
            pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
            time.sleep(3)
            poke(pg)
            t1 = time.time()
            while time.time() - t1 < 60:
                poke(pg)
                try:
                    fin = pg.url.replace(BASE, "")
                except Exception:
                    break
                if fin == EXP_OUT:
                    break
                time.sleep(2)
            tag = f"{slug(route)}_{TAG}"
            try:
                pg.screenshot(path=f"{SS}/{tag}__{WIDTH}.png")
            except Exception:
                pass
            try:
                fin = pg.url.replace(BASE, "")
            except Exception:
                pass
            shot = f"{SS}/{tag}__{WIDTH}.png"
            open(f"{CON}/{tag}__{WIDTH}.log", "w", encoding="utf-8").write(
                f"final={fin} elapsed={round(time.time() - t0, 1)}s\n"
                + "\n".join(errs[:30])
            )
            ok = fin == EXP_OUT
            print(
                f"OUT {route} -> {fin} t={round(time.time() - t0, 1)}s | errs:{len(errs)} fails:{len(fails)}",
                flush=True,
            )
        except Exception as e:
            fin = ""
            shot = ""
            print(f"OUT {route} BLOCKED {str(e)[:150]}", flush=True)
        with open(CSV, "a", newline="", encoding="utf-8") as f:
            csv.DictWriter(f, fieldnames=HDR).writerow(
                {
                    "route": route,
                    "state": STATE,
                    "final_url": fin,
                    "expected": EXP_OUT,
                    "redirect_ok": (fin == EXP_OUT),
                    "console_errors": " | ".join(errs[:5]),
                    "failed_requests": " | ".join(fails[:5]),
                    "screenshot": shot,
                    "verdict": ("PASS" if fin == EXP_OUT else "NO-REDIRECT"),
                    "notes": "v7",
                }
            )
        pg.close()
    ctx.close()
    b.close()
print("done", MODE, WIDTH)
