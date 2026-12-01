"""Consolidated: job detail scrolls, staff dossier, 1024 set, signout. Clean 8156."""

from playwright.sync_api import sync_playwright
import time, os, hashlib

EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def H(pg, path):
    pg.screenshot(path=path)
    return hashlib.md5(open(path, "rb").read()).hexdigest()[:8]


def boot(pg, base, w, h):
    pg.goto(base + "/workshop", wait_until="domcontentloaded", timeout=90000)
    t0 = time.time()
    while time.time() - t0 < 90:
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            if os.path.getsize("/tmp/wb.png") > (60000 if w >= 700 else 25000):
                break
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
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    boot(pg, "http://127.0.0.1:8156", 1440, 900)
    print("booted", flush=True)
    cdp = ctx.new_cdp_session(pg)

    def drag(n=1):
        for _ in range(n):
            cdp.send(
                "Input.dispatchTouchEvent",
                {"type": "touchStart", "touchPoints": [{"x": 720, "y": 600, "id": 1}]},
            )
            for y in range(600, 200, 40):
                cdp.send(
                    "Input.dispatchTouchEvent",
                    {"type": "touchMove", "touchPoints": [{"x": 720, "y": y, "id": 1}]},
                )
                time.sleep(0.04)
            cdp.send(
                "Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []}
            )
            time.sleep(6)
            poke(pg)

    # jobs
    pg.touchscreen.tap(706, 873)
    time.sleep(15)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_f_jobs__1440.png")
    print("jobs", flush=True)
    # detail
    pg.touchscreen.tap(640, 360)
    time.sleep(12)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_f_detail0__1440.png")
    print("detail0", flush=True)
    for i in (1, 2, 3):
        drag()
        pg.screenshot(path=f"{SS}/ws_f_detail_s{i}__1440.png")
        print(f"ds{i}", flush=True)
    # back to queue via app back arrow, then staff
    pg.touchscreen.tap(140, 30)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.touchscreen.tap(730, 873)
    time.sleep(15)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_f_staff__1440.png")
    print("staff", flush=True)
    pg.touchscreen.tap(640, 360)
    time.sleep(12)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_f_dossier__1440.png")
    print("dossier", flush=True)
    # sign out via account menu
    pg.touchscreen.tap(1405, 25)
    time.sleep(6)
    poke(pg)
    pg.screenshot(path=f"{SS}/ws_f_acctmenu__1440.png")
    pg.touchscreen.tap(1175, 250)
    time.sleep(8)
    poke(pg)
    print("after signout:", pg.url.replace("http://127.0.0.1:8156", ""), flush=True)
    pg.screenshot(path=f"{SS}/ws_f_signedout__1440.png")
    print("errs:", errs[:8])
    b.close()
print("done f1440")
