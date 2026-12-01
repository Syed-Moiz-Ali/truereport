"""Tab tap debug 2: verify boot, keyboard, canvas."""

from playwright.sync_api import sync_playwright
import time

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
    for i in range(10):
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(2)
    time.sleep(8)
    print(
        "canvas:",
        pg.evaluate("document.querySelectorAll('canvas').length"),
        "url:",
        pg.url.replace("http://127.0.0.1:8146", ""),
    )
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/probe_boot__1440.png"
    )
    # keyboard attempt
    for i in range(12):
        pg.keyboard.press("Tab")
        time.sleep(0.4)
    pg.keyboard.press("Enter")
    time.sleep(5)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/probe_keyb__1440.png"
    )
    print("after keyb url:", pg.url.replace("http://127.0.0.1:8146", ""))
    b.close()
