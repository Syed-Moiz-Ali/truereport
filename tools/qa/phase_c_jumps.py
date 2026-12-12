"""Dashboard jump taps: View-all, In-the-bay card, donut segment."""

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
    for name, x, y in [
        ("viewall", 1130, 340),
        ("inbay", 530, 165),
        ("donut", 600, 690),
    ]:
        pg.touchscreen.tap(x, y)
        time.sleep(8)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        cur = h()
        print(f"{name}: changed={cur != base} {cur}", flush=True)
        pg.screenshot(
            path=f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/jump_{name}__1440.png"
        )
        base = cur
    b.close()
print("done")
