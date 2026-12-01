"""1024 captures: dashboard, jobs, staff, templates."""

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
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            if os.path.getsize("/tmp/wb.png") > 50000:
                break
        except Exception:
            pass
    print("booted", flush=True)

    def shot(name, wait=12):
        time.sleep(wait)
        poke(pg)
        time.sleep(3)
        pg.screenshot(path=f"{SS}/{name}__1024.png")
        print(name, os.path.getsize(f"{SS}/{name}__1024.png"), flush=True)

    shot("ws_dashboard")
    for name, x in [("ws_jobs", 706), ("ws_staff", 730), ("ws_templates", 802)]:
        pg.touchscreen.tap(x, 873)
        time.sleep(14)
        poke(pg)
        time.sleep(4)
        shot(name)
    # job detail via first row
    pg.touchscreen.tap(706, 873)
    time.sleep(14)
    poke(pg)
    time.sleep(4)
    pg.touchscreen.tap(500, 340)
    time.sleep(12)
    poke(pg)
    time.sleep(4)
    shot("ws_detail")
    # review state is on detail; scroll for publish/link/docs sections
    cdp = ctx.new_cdp_session(pg)
    cdp.send(
        "Input.dispatchTouchEvent",
        {"type": "touchStart", "touchPoints": [{"x": 512, "y": 500, "id": 1}]},
    )
    for y in range(500, 150, 40):
        cdp.send(
            "Input.dispatchTouchEvent",
            {"type": "touchMove", "touchPoints": [{"x": 512, "y": y, "id": 1}]},
        )
        time.sleep(0.04)
    cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
    time.sleep(8)
    poke(pg)
    shot("ws_review")
    b.close()
print("done 1024")
