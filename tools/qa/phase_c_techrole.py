"""Technician wrong-role: login as tech, visit /workshop -> expect /unauthorized."""

from playwright.sync_api import sync_playwright
import time, os, json

BASE = "http://127.0.0.1:8156"
EV = "docs/evidence/qa-2026-11-30/phase-c"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    pg.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=90000)
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    time.sleep(3)
    poke(pg)
    time.sleep(2)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass
    pg.locator('[aria-label="name@workshop.com"]').click(force=True)
    pg.keyboard.type(fix["techA1"]["email"], delay=5)
    pg.locator('[aria-label="Enter your password"]').click(force=True)
    pg.keyboard.type("QaTest#2026!", delay=5)
    pg.keyboard.press("Enter")
    t0 = time.time()
    fin = ""
    while time.time() - t0 < 90:
        poke(pg)
        time.sleep(2)
        try:
            fin = pg.url.replace(BASE, "")
        except Exception:
            break
        if fin in ("/unauthorized", "/workshop"):
            break
    print("tech login lands:", fin, flush=True)
    pg.screenshot(path=EV + "/screenshots/workshop-admin/tech_wrongrole__1440.png")
    print(
        "size:",
        os.path.getsize(EV + "/screenshots/workshop-admin/tech_wrongrole__1440.png"),
    )
    b.close()
print("done")
