"""Debug: keyboard-navigate to the Reject pill and activate it."""

import json
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"
gate = json.load(open("docs/evidence/qa-2026-12-01/release-gate/gate_job.json"))
JREF = gate["reference"]

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
    pg.wait_for_timeout(2500)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=120000)
    pg.wait_for_timeout(2000)
    labs = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]'))"
        ".map(e=>e.getAttribute('aria-label')).filter(Boolean)"
    )
    elab = next((l for l in labs if "@" in l), None)
    plab = next((l for l in labs if "password" in l.lower()), None)
    pg.locator(f'//*[@aria-label="{elab}"]').click(timeout=8000)
    pg.keyboard.type(EMAIL, delay=8)
    pg.locator(f'//*[@aria-label="{plab}"]').click(timeout=8000)
    pg.keyboard.type(PW, delay=8)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(7000)
    pg.get_by_text("Jobs", exact=True).first.click(timeout=15000, force=True)
    pg.wait_for_timeout(4000)
    pg.get_by_text(JREF, exact=False).first.click(timeout=15000, force=True)
    pg.wait_for_timeout(4000)
    # keyboard walk: Tab until the Reject pill is focused, then Space
    hit = None
    for i in range(60):
        pg.keyboard.press("Tab")
        pg.wait_for_timeout(200)
        t = pg.evaluate(
            "(document.activeElement ? (document.activeElement.innerText || '') : '')"
        )
        if "Reject" in t and "Gate Reject" not in t:
            hit = (i, t[:60])
            break
    print("focused reject after tabs:", hit)
    if hit:
        pg.keyboard.press("Space")
        pg.wait_for_timeout(4000)
        body = pg.evaluate("document.body.innerText") or ""
        print("approve page:", "Approval reason" in body)
    b.close()
