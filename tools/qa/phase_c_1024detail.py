"""Phase C top-up: 1024 job detail + review scroll on clean stack."""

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
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.goto(
        "http://127.0.0.1:8156/workshop", wait_until="domcontentloaded", timeout=90000
    )
    t0 = time.time()
    while time.time() - t0 < 90:
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            if os.path.getsize("/tmp/wb.png") > 45000:
                break
        except Exception:
            pass
    print("booted", flush=True)
    # jobs tab at 1024 (dock mapped: 500 jobs earlier? re-tap known-good 500)
    pg.touchscreen.tap(500, 700)
    time.sleep(14)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_c_jobs1024__1024.png")
    print("jobs", os.path.getsize(f"{SS}/ws_c_jobs1024__1024.png"), flush=True)
    # first row -> detail
    pg.touchscreen.tap(300, 330)
    time.sleep(14)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_c_jobdetail1024__1024.png")
    print("detail", os.path.getsize(f"{SS}/ws_c_jobdetail1024__1024.png"), flush=True)
    cdp = ctx.new_cdp_session(pg)
    cdp.send(
        "Input.dispatchTouchEvent",
        {"type": "touchStart", "touchPoints": [{"x": 512, "y": 550, "id": 1}]},
    )
    for y in range(550, 150, 40):
        cdp.send(
            "Input.dispatchTouchEvent",
            {"type": "touchMove", "touchPoints": [{"x": 512, "y": y, "id": 1}]},
        )
        time.sleep(0.04)
    cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
    time.sleep(8)
    poke(pg)
    pg.screenshot(path=f"{SS}/ws_c_review1024__1024.png")
    print(
        "review",
        os.path.getsize(f"{SS}/ws_c_review1024__1024.png"),
        "errs:",
        errs[:6],
        flush=True,
    )
    b.close()
print("done")
