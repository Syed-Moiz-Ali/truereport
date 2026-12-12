"""Dashboard scroll + jumps (View all, New job already proven)."""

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

    def snap(name):
        pg.screenshot(
            path=f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/{name}__1440.png"
        )
        return hashlib.md5(
            open(
                f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/{name}__1440.png",
                "rb",
            ).read()
        ).hexdigest()[:8]

    # scroll down to find staff jump + jobs-by-status
    pg.mouse.wheel(0, 600)
    time.sleep(5)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    print("scrolled:", snap("ws_dashboard_scrolled"), flush=True)
    # tap Jobs by status card area (640,770?)
    pg.mouse.wheel(0, 600)
    time.sleep(4)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    print("scrolled2:", snap("ws_dashboard_scrolled2"), flush=True)
    b.close()
print("done")
