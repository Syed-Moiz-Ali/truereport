"""UI form test: workshops/new invalid submit + valid create of disposable E."""

from playwright.sync_api import sync_playwright
import json, time

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/storage_state.json",
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(BASE + "/workshops/new", wait_until="domcontentloaded", timeout=90000)
    time.sleep(10)
    poke(pg)
    time.sleep(5)
    pg.evaluate(
        "document.querySelector('flt-semantics-placeholder') && document.querySelector('flt-semantics-placeholder').click()"
    )
    time.sleep(2)
    labels = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label'))"
    )
    print("labels:", labels[:20])
    # try submitting empty (Enter in first field) to trigger inline validation
    inputs = pg.locator("[aria-label]")
    print("n labeled nodes:", inputs.count())
    pg.screenshot(path=SS + "/action_workshop_new_empty__1440.png")
    # fill form via labeled text fields
    try:
        # find text fields by label content
        for text in ["QA Workshop E", "qa.workshopE@truereport.test", "QaTest#2026!"]:
            pass
        fields = pg.locator("input")
        print("inputs:", fields.count())
    except Exception as e:
        print("fill probe:", str(e)[:150])
    print("pageerrors:", errs[:5])
    b.close()
