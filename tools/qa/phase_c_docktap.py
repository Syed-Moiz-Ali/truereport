"""Definitive dock tap: glyph centers with 25s waits + viewed shots."""

from playwright.sync_api import sync_playwright
import time, os, hashlib

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state="docs/evidence/qa-2026-11-30/phase-c/ws_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    t0 = time.time()
    while time.time() - t0 < 90:
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            if os.path.getsize("/tmp/wb.png") > 60000:
                break
        except Exception:
            pass
    print("booted", flush=True)
    for i, x in enumerate([706, 758, 802, 846]):
        pg.touchscreen.tap(x, 860)
        time.sleep(22)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        pg.screenshot(
            path=f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/dock_{i}_{x}__1440.png"
        )
        print(f"x={x} shot", flush=True)
    b.close()
print("done")
