"""1024 dock sweep at y=724."""

from playwright.sync_api import sync_playwright
import time, os, hashlib

EV = "docs/evidence/qa-2026-11-30/phase-c"
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1024, "height": 768},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/ws_storage_8156.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8156/workshop", wait_until="domcontentloaded", timeout=90000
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
            if os.path.getsize("/tmp/wb.png") > 45000:
                break
        except Exception:
            pass
    print("booted", flush=True)

    def h():
        pg.screenshot(path="/tmp/wt.png")
        return hashlib.md5(open("/tmp/wt.png", "rb").read()).hexdigest()[:8]

    base = h()
    for x in [500, 515, 530, 545, 560, 575, 590, 605, 620, 635, 650]:
        pg.touchscreen.tap(x, 724)
        time.sleep(9)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        cur = h()
        if cur != base:
            print(f"HIT x={x} {cur}", flush=True)
            pg.screenshot(
                path=f"{EV}/screenshots/workshop-admin/dock1024b_{x}__1024.png"
            )
            base = cur
    print("done", flush=True)
    b.close()
