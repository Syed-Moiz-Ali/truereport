"""WebKit: keyboard-only login without the semantics overlay."""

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
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=120000)
    pg.wait_for_timeout(3000)
    # Tab through focusables to the first text input.
    focused = None
    for i in range(12):
        pg.keyboard.press("Tab")
        pg.wait_for_timeout(300)
        tag = pg.evaluate(
            "document.activeElement ? document.activeElement.tagName : 'none'"
        )
        if tag == "INPUT":
            focused = i
            break
    print("focused INPUT after tabs:", focused)
    pg.keyboard.type(EMAIL, delay=20)
    print("email value:", repr(pg.evaluate("document.activeElement.value")))
    pg.keyboard.press("Tab")
    pg.wait_for_timeout(500)
    print(
        "after tab:",
        pg.evaluate("document.activeElement ? document.activeElement.tagName : 'none'"),
    )
    pg.keyboard.type(PW, delay=20)
    # Tab to the submit button, then Space.
    for i in range(8):
        pg.keyboard.press("Tab")
        pg.wait_for_timeout(300)
    pg.keyboard.press("Space")
    pg.wait_for_timeout(8000)
    print("url:", pg.url)
    b.close()
