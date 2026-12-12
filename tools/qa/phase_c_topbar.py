"""Avatar menu (settings/signout) + notifications bell via taps."""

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
    # bell first (top right ~1335,25)
    pg.touchscreen.tap(1335, 25)
    time.sleep(8)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    print("bell:", h() != base, flush=True)
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/ws_notifications__1440.png"
    )
    pg.go_back() if False else None
    # avatar menu
    pg.touchscreen.tap(1405, 25)
    time.sleep(8)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    print("avatar:", h() != base, flush=True)
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/ws_accountmenu__1440.png"
    )
    b.close()
print("done")
