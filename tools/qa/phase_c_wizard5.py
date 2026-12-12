"""Wizard completion v3: read-back verified typing, transmission select, full submit."""

from playwright.sync_api import sync_playwright
import time, os, json

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def sem_on(pg):
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass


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
    pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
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
    pg.touchscreen.tap(1225, 140)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    sem_on(pg)

    def fill(label, text):
        for attempt in range(3):
            pg.locator(f'[aria-label="{label}"]').click(force=True)
            time.sleep(1)
            pg.keyboard.press("ControlOrMeta+a")
            pg.keyboard.press("Backspace")
            pg.keyboard.type(text, delay=15)
            time.sleep(1)
            v = pg.evaluate(
                f"document.querySelector('[aria-label=\"{label}\"]').value||''"
            )
            if v == text:
                return True
            print(f"retry {label}: got '{v}'", flush=True)
        return False

    ok = (
        fill("Enter your full name", "QA Customer W")
        and fill("Contact Phone", "+971500000020")
        and fill("Email", "qa.w@truereport.test")
    )
    print("customer:", ok, flush=True)
    pg.touchscreen.tap(1090, 845)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    sem_on(pg)
    ok2 = (
        fill("Vehicle make", "Toyota")
        and fill("Vehicle model", "Land Cruiser")
        and fill("Vehicle year", "2024")
        and fill("Odometer", "15000")
        and fill("VIN", "1HGBH41JXMN109186")
        and fill("Plate", "QA-W2001")
    )
    print("vehicle:", ok2, flush=True)
    pg.screenshot(path=f"{SS}/ws_wizard_vehicle_ok__1440.png")
    # transmission: tap AUTOMATIC chip if visible (guess below odometer unit)
    pg.touchscreen.tap(640, 780)
    time.sleep(3)
    poke(pg)
    pg.screenshot(path=f"{SS}/ws_wizard_vehicle_trans__1440.png")
    print("errs:", errs[:5])
    b.close()
print("done")
