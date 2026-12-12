"""Queue->detail->scroll: tap 715, row tap, CDP scroll sections."""

from playwright.sync_api import sync_playwright
import time, os, hashlib

EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/ws_storage.json",
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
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
    pg.touchscreen.tap(715, 873)
    time.sleep(20)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    cur = h()
    print("queue attempt changed:", cur != base, flush=True)
    pg.screenshot(path=f"{SS}/ws_queue2__1440.png")
    # row tap
    pg.touchscreen.tap(640, 360)
    time.sleep(12)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    print("detail attempt:", h() != cur, flush=True)
    pg.screenshot(path=f"{SS}/ws_detail2__1440.png")
    # scroll down twice via CDP
    cdp = ctx.new_cdp_session(pg)
    for i, (x0, y0) in enumerate([(720, 600), (720, 600)]):
        cdp.send(
            "Input.dispatchTouchEvent",
            {"type": "touchStart", "touchPoints": [{"x": x0, "y": y0, "id": 1}]},
        )
        for y in range(y0, 200, -40):
            cdp.send(
                "Input.dispatchTouchEvent",
                {"type": "touchMove", "touchPoints": [{"x": x0, "y": y, "id": 1}]},
            )
            time.sleep(0.05)
        cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
        time.sleep(6)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        pg.screenshot(path=f"{SS}/ws_detail_scroll{i}__1440.png")
        print(f"scroll{i} shot", flush=True)
    print("errs:", errs[:8])
    b.close()
print("done")
