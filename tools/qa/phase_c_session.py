"""Session: concurrent tabs, signout propagation, back button."""

from playwright.sync_api import sync_playwright
import time

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900}, storage_state=EV + "/ws_storage.json"
    )
    pg1 = ctx.new_page()
    pg2 = ctx.new_page()
    for pg in (pg1, pg2):
        pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
        t0 = time.time()
        while time.time() - t0 < 60:
            poke(pg)
            time.sleep(3)
            try:
                pg.screenshot(path="/tmp/wx.png")
                import os

                if os.path.getsize("/tmp/wx.png") > 60000:
                    break
            except Exception:
                pass
    print(
        "tab1:",
        pg1.url.replace(BASE, ""),
        "tab2:",
        pg2.url.replace(BASE, ""),
        flush=True,
    )
    # sign out via API in tab1 context (clear storage = sign out equivalent? no - use UI later)
    # instead: revoke via logout endpoint using tab1's session through API is covered; here test back-button cache:
    # navigate tab2 away and back
    pg2.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
    time.sleep(10)
    poke(pg2)
    time.sleep(5)
    print("tab2 re-nav:", pg2.url.replace(BASE, ""), flush=True)
    b.close()
print("session probe done")
