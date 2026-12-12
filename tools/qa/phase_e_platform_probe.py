"""Phase E: platform admin UI - login, dashboard, audit-log, deliveries(document-types proxy)."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/platform-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    errs = []
    fails = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.url[-70:]}")
            if (r.status >= 400 and "127.0.0.1:8090" in r.url)
            else None
        ),
    )
    pg.goto(
        "http://127.0.0.1:8147/signin", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(10)
    poke(pg)
    time.sleep(8)
    boxes = pg.get_by_role("textbox").all()
    print("textboxes:", len(boxes), flush=True)
    if len(boxes) >= 2:
        pg.mouse.click(1120, 380)
        time.sleep(2)
        pg.screenshot(path=SS + "/signin_probe__1440.png")
        print("probe shot", flush=True)
    print(
        "labels:",
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,6)"
        ),
        flush=True,
    )
    b.close()
print("done probe", flush=True)
