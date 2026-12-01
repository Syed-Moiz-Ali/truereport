"""Touch-drag scroll via CDP + keyboard fallback."""

from playwright.sync_api import sync_playwright
import time, os, hashlib, json

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state="docs/evidence/qa-2026-11-30/phase-c/ws_storage.json",
    )
    pg = ctx.new_page()
    cdp = ctx.new_cdp_session(pg)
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
    print("base:", base)
    # CDP touch drag upward (scroll down)
    cdp.send("Input.synthesizeTap", {}) if False else None
    cdp.send(
        "Input.dispatchTouchEvent",
        {"type": "touchStart", "touchPoints": [{"x": 720, "y": 600, "id": 1}]},
    )
    for y in range(600, 300, -30):
        cdp.send(
            "Input.dispatchTouchEvent",
            {"type": "touchMove", "touchPoints": [{"x": 720, "y": y, "id": 1}]},
        )
        time.sleep(0.05)
    cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
    time.sleep(6)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    print("after drag:", h())
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/ws_scrolled_cdp__1440.png"
    )
    b.close()
print("done")
