"""Dock hitbox map: tap every 10px across 360-760, record changes."""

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

    def h():
        pg.screenshot(path="/tmp/wt.png")
        return hashlib.md5(open("/tmp/wt.png", "rb").read()).hexdigest()[:8]

    base = h()
    hits = {}
    for x in range(360, 770, 10):
        pg.touchscreen.tap(x, 873)
        time.sleep(5)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        cur = h()
        if cur != base:
            print(f"HIT x={x} {cur}", flush=True)
            pg.screenshot(
                path=f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/dockhit_{x}__1440.png"
            )
            hits[x] = cur
            base = cur
    print("hits:", list(hits.keys()))
    b.close()
print("done")
