"""UI wizard completion: customer->vehicle->template->technician->submit."""

from playwright.sync_api import sync_playwright
import time, os, hashlib, json

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def snap(pg):
    pg.screenshot(path="/tmp/wz.png")
    return hashlib.md5(open("/tmp/wz.png", "rb").read()).hexdigest()[:8]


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
    print("booted", flush=True)
    pg.touchscreen.tap(1225, 140)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    print("wizard open", pg.url.replace(BASE, ""), flush=True)
    sem_on(pg)
    print("step1 labels:", labels(pg))
    # fill customer
    try:
        pg.locator('[aria-label="Customer name"]').click(force=True)
        pg.keyboard.type("QA Customer W", delay=5)
        pg.locator('[aria-label="Customer phone"]').click(force=True)
        pg.keyboard.type("+971500000020", delay=5)
        print("customer filled", flush=True)
    except Exception as e:
        print("fill fail:", str(e)[:150], flush=True)
    pg.screenshot(path=f"{SS}/ws_wizard_customer__1440.png")
    b.close()
print("wizard probe done")
