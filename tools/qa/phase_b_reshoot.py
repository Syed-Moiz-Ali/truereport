"""Re-shoot: render-gated screenshots (file-size gate) for signed-in routes, 1440 + 390 (+1024 extras)."""

from playwright.sync_api import sync_playwright
import json, os, time, sys

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
WSA = fix["workshopA"]
ITEM = "01a22b6b-40b8-7580-ada9-0699cd1b289f"
ROUTES = [
    "/signin",
    "/dashboard",
    "/workshops",
    "/workshops/new",
    f"/workshops/{WSA}",
    "/workshops/does-not-exist",
    "/workshops/123/details",
    "/checklist/items",
    "/checklist/items/new",
    f"/checklist/items/{ITEM}/edit",
    "/checklist/categories",
    "/checklist/option-sets",
    "/checklist/health",
    "/configuration/transitions",
    "/configuration/translations",
    "/reports/document-types",
    "/profile",
    "/profile/languages",
    "/audit-log",
]
EXTRA1024 = ["/dashboard", "/workshops", "/checklist/items", "/audit-log"]


def slug(route):
    return (route.replace("/", "_").replace(":", "") or "root").strip("_") or "root"


WIDTHS = [int(x) for x in sys.argv[1:]] or [1440]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    kw0 = {
        "viewport": {"width": 1440, "height": 900},
        "storage_state": EV + "/storage_state.json",
    }
    for WIDTH in WIDTHS:
        MOBILE = WIDTH < 700
        kw = {
            "viewport": {"width": WIDTH, "height": 900 if WIDTH >= 700 else 844},
            "storage_state": EV + "/storage_state.json",
        }
        if MOBILE:
            kw.update(is_mobile=True, has_touch=True)
        ctx = b.new_context(**kw)
        routes = ROUTES + (
            [r for r in EXTRA1024 if r not in ROUTES] if WIDTH == 1024 else []
        )
        for route in routes:
            pg = ctx.new_page()
            tag = f"{slug(route)}_in"
            shot = f"{SS}/{tag}__{WIDTH}.png"
            try:
                pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
                t0 = time.time()
                size = 0
                while time.time() - t0 < 75:
                    poke(pg)
                    time.sleep(4)
                    try:
                        pg.screenshot(path=shot)
                        size = os.path.getsize(shot)
                    except Exception:
                        size = 0
                    if size > 20000:
                        break
                print(
                    f"SHOT {WIDTH} {route} size={size} t={round(time.time() - t0, 1)}s",
                    flush=True,
                )
            except Exception as e:
                print(f"SHOT {WIDTH} {route} FAIL {str(e)[:120]}", flush=True)
            pg.close()
        ctx.close()
    b.close()
print("reshoot done")
