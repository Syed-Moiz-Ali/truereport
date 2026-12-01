"""Debug: enumerate Reject nodes on the gate job detail page."""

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
    print("url:", pg.url)
    loc = pg.get_by_text("Reject", exact=False)
    print("count via get_by_text:", loc.count())
    for i in range(loc.count()):
        print(
            i,
            loc.nth(i).evaluate(
                "e => ({tag: e.tagName, role: e.getAttribute('role'), "
                "label: e.getAttribute('aria-label'), text: (e.innerText || '').slice(0, 60)})"
            ),
        )
        try:
            print("   box:", loc.nth(i).bounding_box())
        except Exception as e:
            print("   box FAIL:", str(e)[:100])
    import re as _re

    print("ALL BUTTONS:")
    _all = pg.get_by_role("button")
    print("count:", _all.count())
    for _i in range(_all.count()):
        try:
            print(
                _i,
                _all.nth(_i).evaluate(
                    "e => ({name: e.getAttribute('aria-label'), text: (e.innerText || '').slice(0, 50)})"
                ),
            )
        except Exception as _e:
            print(_i, "ERR", str(_e)[:100])
    b.close()
