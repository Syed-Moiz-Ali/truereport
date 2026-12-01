"""QA-E4 debug: tap Settings tab, then Sign out, tracing each step."""

import json
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1024, "height": 768})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
    pg.wait_for_timeout(2500)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=120000)
    pg.wait_for_timeout(3000)
    pg.locator('//*[@aria-label="name@workshop.com"]').click(timeout=8000)
    pg.keyboard.type(EMAIL, delay=8)
    pg.locator('//*[@aria-label="Enter your password"]').click(timeout=8000)
    pg.keyboard.type(PW, delay=8)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(8000)
    print("after login:", pg.url)
    n = pg.get_by_text("Settings", exact=True).count()
    print("Settings exact matches:", n)
    pg.get_by_text("Settings", exact=True).first.click(timeout=8000, force=True)
    pg.wait_for_timeout(4000)
    txt = pg.evaluate("document.body.innerText") or ""
    print(
        "settings markers:",
        [w for w in ["Sign out", "Session", "Language", "Preferences"] if w in txt],
    )
    print("settings head:", txt[:400])
    m = pg.get_by_text("Sign out", exact=False).count()
    print("Sign-out matches:", m)
    roles = pg.evaluate(
        "Array.from(document.querySelectorAll('*')).filter(e=>e.innerText==='Sign out').map(e=>e.getAttribute('role')+':'+e.tagName).slice(0,6)"
    )
    print("roles:", roles)
    pg.get_by_text("Sign out", exact=False).last.click(timeout=8000, force=True)
    pg.wait_for_timeout(5000)
    print("after signout:", pg.url)
    b.close()
