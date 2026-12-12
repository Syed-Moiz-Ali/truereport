"""Debug WebKit login + dump workshop home labels for QA-E4."""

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
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
    except Exception:
        print("NO PLACEHOLDER")
    pg.wait_for_timeout(3000)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    except Exception as e:
        print("sem click fail", e)
    try:
        pg.wait_for_function(
            "(document.body.innerText || '').length > 50", timeout=120000
        )
        print("first frame ok")
    except Exception:
        print("first frame TIMEOUT")
    pg.wait_for_timeout(3000)
    labels = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]'))"
        ".map(e=>e.getAttribute('aria-label')).filter(Boolean)"
    )
    print("labels:", labels[:20])
    # try login
    email_lab = next((l for l in labels if "@" in l), None)
    print("email_lab:", email_lab)
    if email_lab:
        pg.locator(f'//*[@aria-label="{email_lab}"]').click(force=True)
        pg.keyboard.type(EMAIL, delay=20)
        pwd_lab = next((l for l in labels if "password" in l.lower()), None)
        print("pwd_lab:", pwd_lab)
        pg.locator(f'//*[@aria-label="{pwd_lab}"]').click(force=True)
        pg.keyboard.type(PW, delay=20)
        # WebKit quirk: Enter may not submit — click the Sign in button.
        try:
            pg.get_by_text("Sign in", exact=True).first.click(timeout=5000, force=True)
        except Exception:
            pg.keyboard.press("Enter")
        pg.wait_for_timeout(8000)
        print("url after login:", pg.url)
        print("body head:", (pg.evaluate("document.body.innerText") or "")[:600])
    b.close()
