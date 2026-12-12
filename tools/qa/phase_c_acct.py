"""Account menu flows: Settings, language, sign out."""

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

    def shot(n):
        time.sleep(6)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        pg.screenshot(
            path=f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/{n}__1440.png"
        )
        return os.path.getsize(
            f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/{n}__1440.png"
        )

    # settings via account menu
    pg.touchscreen.tap(1405, 25)
    time.sleep(6)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    pg.touchscreen.tap(1175, 140)
    time.sleep(8)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    print("settings size:", shot("ws_settings_menu"), flush=True)
    print("url:", pg.url.replace("http://127.0.0.1:8146", ""))
    print("errs:", errs[:8])
    b.close()
print("done")
