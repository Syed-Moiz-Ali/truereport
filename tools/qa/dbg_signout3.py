"""Capture the exact logout request headers + app token from storage."""

import json
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1024, "height": 768})
    seen = []
    pg.on(
        "request",
        lambda r: (
            seen.append(
                (
                    r.method,
                    r.url[:90],
                    (r.headers.get("authorization", "")[:28] + "...")
                    if r.headers.get("authorization")
                    else "-",
                )
            )
            if "logout" in r.url or "refresh" in r.url
            else None
        ),
    )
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
    print("logged in:", pg.url)
    print("localStorage keys:", pg.evaluate("Object.keys(localStorage)"))
    pg.get_by_text("Settings", exact=True).first.click(timeout=8000, force=True)
    pg.wait_for_timeout(3000)
    pg.get_by_text("Sign out", exact=False).last.click(timeout=8000, force=True)
    pg.wait_for_timeout(5000)
    print("after:", pg.url)
    print("auth requests:", seen)
    b.close()
