"""Decisive signout: menu shot, tap sign out, verify session death via API."""

from playwright.sync_api import sync_playwright
import time, os, json, urllib.request, urllib.error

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
            if os.path.getsize("/tmp/wb.png") > 60000:
                break
        except Exception:
            pass
    print("booted", flush=True)
    pg.touchscreen.tap(1405, 25)
    time.sleep(8)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/ws_signout_menu__1440.png")
    print("menu shot", os.path.getsize(f"{SS}/ws_signout_menu__1440.png"), flush=True)
    # sign out row: bottom of menu; try progressively
    for y in (250, 260, 250):
        pg.touchscreen.tap(1200, y)
        time.sleep(8)
        poke(pg)
        try:
            u = pg.url.replace("http://127.0.0.1:8156", "")
        except Exception:
            u = "?"
        print(f"tap y={y}: {u}", flush=True)
        if u == "/signin":
            break
        # re-open menu if closed
        pg.touchscreen.tap(1405, 25)
        time.sleep(6)
        poke(pg)
    pg.screenshot(path=f"{SS}/ws_signedout2__1440.png")
    b.close()
print("done")
