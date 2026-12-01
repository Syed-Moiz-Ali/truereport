"""Detail scroll sections + staff dossier + template preview taps (1440, clean stack)."""

from playwright.sync_api import sync_playwright
import time, os

EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/ws_storage_8156.json",
    )
    cdp = ctx.new_cdp_session if False else None
    pg = ctx.new_page()
    cdp = ctx.new_cdp_session(pg)
    pg.goto(
        "http://127.0.0.1:8156/workshop", wait_until="domcontentloaded", timeout=90000
    )
    t0 = time.time()
    while time.time() - t0 < 90:
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            if os.path.getsize("/tmp/wb.png") > 60000:
                break
        except Exception:
            pass
    print("booted", flush=True)
    # jobs tab
    pg.touchscreen.tap(706, 873)
    time.sleep(15)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_c_jobs__1440.png")
    # first row -> detail
    pg.touchscreen.tap(640, 360)
    time.sleep(12)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_c_detail_top__1440.png")
    print("detail shot", flush=True)
    # scroll down twice
    for i in (1, 2):
        cdp.send(
            "Input.dispatchTouchEvent",
            {"type": "touchStart", "touchPoints": [{"x": 720, "y": 600, "id": 1}]},
        )
        for y in range(600, 180, 40):
            cdp.send(
                "Input.dispatchTouchEvent",
                {"type": "touchMove", "touchPoints": [{"x": 720, "y": y, "id": 1}]},
            )
            time.sleep(0.05)
        cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
        time.sleep(8)
        poke(pg)
        pg.screenshot(path=f"{SS}/ws_c_detail_s{i}__1440.png")
        print(f"scroll{i}", flush=True)
    print("errs: done", flush=True)
    b.close()
print("done detail")
