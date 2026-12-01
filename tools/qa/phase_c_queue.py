"""Job detail scroll-through: review/publish/link/documents/delivery sections."""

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
    cdp = ctx.new_cdp_session(pg)

    # open jobs tab via pill map result later; for now tap known-good settings then jobs? use direct: tap 538,538?
    # Instead: tap first queue row directly is impossible without queue. Use settings->? No.
    # Reproduce tour2 path: tap 710 (settings area -> actually went to queue? no...)
    # Simplest: tap jobs tab x=538 (missed before) — try 500..560 sweep quickly with hash check
    def h():
        pg.screenshot(path="/tmp/wt.png")
        return hashlib.md5(open("/tmp/wt.png", "rb").read()).hexdigest()[:8]

    base = h()
    hit = None
    for x in [490, 505, 520, 535, 550, 565, 580]:
        pg.touchscreen.tap(x, 873)
        time.sleep(9)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        cur = h()
        if cur != base:
            hit = x
            print(f"queue hit at x={x}", flush=True)
            break
    print("queue tab:", hit, flush=True)
    pg.screenshot(path=f"{SS}/ws_jobs_queue2__1440.png")
    b.close()
print("done")
