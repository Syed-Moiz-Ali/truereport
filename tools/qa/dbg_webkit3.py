"""WebKit: verify typed value sticks, then submit via button."""

import json
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"

with sync_playwright() as p:
    b = p.webkit.launch(headless=True)
    pg = b.new_page(viewport={"width": 1024, "height": 768})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
    pg.wait_for_timeout(3000)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=120000)
    pg.wait_for_timeout(3000)
    pg.locator('//*[@aria-label="name@workshop.com"]').click(timeout=8000)
    pg.keyboard.type(EMAIL, delay=20)
    print(
        "email input value:",
        repr(
            pg.evaluate("document.activeElement ? document.activeElement.value : null")
        ),
    )
    pg.locator('//*[@aria-label="Enter your password"]').click(timeout=8000)
    pg.keyboard.type(PW, delay=20)
    print(
        "pwd input len:",
        pg.evaluate(
            "document.activeElement ? (document.activeElement.value || '').length : -1"
        ),
    )
    # Overlay intercepts hit-testing on WebKit; force dispatches at the point.
    pg.get_by_text("Sign in", exact=True).first.click(timeout=8000, force=True)
    pg.wait_for_timeout(10000)
    print("url:", pg.url)
    print("body head:", (pg.evaluate("document.body.innerText") or "")[:300])
    b.close()
