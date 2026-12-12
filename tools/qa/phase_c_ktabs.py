"""Exact Tab-count tab switching: fresh page per tab, focus pill, Tab xN, Enter."""

from playwright.sync_api import sync_playwright
import time, os, hashlib

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"
NAMES = ["jobs", "staff", "templates", "settings"]
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    for idx, name in enumerate(NAMES, start=1):
        ctx = b.new_context(
            viewport={"width": 1440, "height": 900},
            is_mobile=True,
            has_touch=True,
            storage_state=EV + "/ws_storage.json",
        )
        pg = ctx.new_page()
        pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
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
        pg.touchscreen.tap(418, 873)
        time.sleep(3)  # focus selected pill
        for i in range(idx):
            pg.keyboard.press("Tab")
            time.sleep(1.2)
        pg.keyboard.press("Enter")
        time.sleep(9)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(4)
        pg.screenshot(path=f"{SS}/ws_ktab_{name}__1440.png")
        print(name, os.path.getsize(f"{SS}/ws_ktab_{name}__1440.png"), flush=True)
        ctx.close()
    b.close()
print("done")
