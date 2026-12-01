"""Dump actionable nodes on the jobs list around the gate job row."""

import json, re
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"
JREF = json.load(open("docs/evidence/qa-2026-12-01/release-gate/gate_job.json"))[
    "reference"
]

with sync_playwright() as p:
    b = p.chromium.launch(headless=False)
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
    pg.get_by_text("Jobs", exact=True).first.click(timeout=15000)
    pg.wait_for_timeout(5000)
    # all buttons whose subtree mentions the gate ref or Review
    btns = pg.get_by_role("button")
    print("total buttons:", btns.count())
    for i in range(min(btns.count(), 60)):
        try:
            t = btns.nth(i).evaluate(
                "e => (e.innerText || '').slice(0, 80).replace(/\\n/g, ' | ')"
            )
            if JREF in t or re.search("review|approve|reject|decide", t, re.I):
                print(i, "=>", t)
        except Exception as e:
            print(i, "ERR", str(e)[:80])
    b.close()
