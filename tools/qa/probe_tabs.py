"""Tab tap debug: click candidates, compare pixels."""

from playwright.sync_api import sync_playwright
import time, hashlib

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
    for i in range(8):
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(2)
    time.sleep(8)

    def shot():
        pg.screenshot(path="/tmp/ws_probe.png")
        return hashlib.md5(open("/tmp/ws_probe.png", "rb").read()).hexdigest()[:8]

    base = shot()
    print("base:", base)
    for x in (460, 482, 488, 500, 520):
        pg.mouse.click(x, 873)
        time.sleep(4)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        print(f"x={x}:", shot())
    b.close()
