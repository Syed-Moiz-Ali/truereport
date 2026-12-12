"""Firefox smoke: signin render."""

from playwright.sync_api import sync_playwright
import time, os

with sync_playwright() as p:
    b = p.firefox.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(25)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(10)
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/signin_firefox__1440.png"
    )
    print(
        "firefox shot:",
        os.path.getsize(
            "docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/signin_firefox__1440.png"
        ),
        flush=True,
    )
    b.close()
print("ff done")
