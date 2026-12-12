"""UI wizard completion v2: correct Next coords, per-step labels."""

from playwright.sync_api import sync_playwright
import time, os, hashlib, json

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


def labels(pg):
    try:
        return pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,40)"
        )
    except Exception:
        return []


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
        pg.locator(f'[aria-label="{label}"]').click(force=True)
        pg.keyboard.type(text, delay=5)

    fill("Enter your full name", "QA Customer W")
    fill("Contact Phone", "+971500000020")
    fill("Email", "qa.w@truereport.test")
    pg.touchscreen.tap(1090, 845)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    sem_on(pg)
    print("step2:", labels(pg), flush=True)
    pg.screenshot(path=f"{SS}/ws_wizard_vehicle2__1440.png")
    # fill whatever vehicle fields exist
    try:
        for lb in labels(pg):
            if (
                "vin" in lb.lower()
                or "plate" in lb.lower()
                or "make" in lb.lower()
                or "model" in lb.lower()
                or "year" in lb.lower()
                or "odometer" in lb.lower()
            ):
                print("vehicle field:", lb)
    except Exception:
        pass
    print("errs:", errs[:5])
    b.close()
print("done")
