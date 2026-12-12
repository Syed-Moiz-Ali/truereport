"""Pill-tracking tab map: tap x, find green pill center."""

from playwright.sync_api import sync_playwright
import time, os
from PIL import Image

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

    def pillx():
        pg.screenshot(path="/tmp/wp.png")
        img = Image.open("/tmp/wp.png").convert("RGB")
        xs = [
            x
            for x in range(340, 780)
            for y in (860, 870, 880)
            if (lambda q: q[1] > 90 and q[1] > q[0] + 20 and q[1] > q[2] + 10)(
                img.getpixel((x, y))
            )
        ]
        return (min(xs) + max(xs)) // 2 if xs else None

    print("pill at boot:", pillx(), flush=True)
    for x in [500, 530, 560, 590, 620, 650, 680, 710, 740]:
        pg.touchscreen.tap(x, 873)
        time.sleep(12)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        print(f"tap {x}: pill={pillx()}", flush=True)
    b.close()
print("done")
