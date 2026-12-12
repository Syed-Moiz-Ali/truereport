"""Single careful tab click with viewed result."""

from playwright.sync_api import sync_playwright
import time, os

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state="docs/evidence/qa-2026-11-30/phase-c/ws_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    t0 = time.time()
    booted = False
    while time.time() - t0 < 90:
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wsboot.png")
            if os.path.getsize("/tmp/wsboot.png") > 60000:
                booted = True
                break
        except Exception:
            pass
    print("booted:", booted)
    pg.mouse.click(488, 873)
    time.sleep(8)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(5)
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/probe_jobstab__1440.png"
    )
    print(
        "shot size:",
        os.path.getsize(
            "docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/probe_jobstab__1440.png"
        ),
    )
    b.close()
