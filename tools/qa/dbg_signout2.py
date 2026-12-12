"""Capture the console error around workshop sign-out."""

import json
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1024, "height": 768})
    errs, fails, reqs = [], [], []
    pg.on(
        "console",
        lambda m: (
            errs.append(f"{m.type}: {m.text[:300]}") if m.type == "error" else None
        ),
    )
    pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:300]}"))
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.request.method} {r.url[:110]}")
            if r.status >= 400
            else None
        ),
    )
    pg.on(
        "request",
        lambda r: (
            reqs.append(f"{r.method} {r.url[:110]}") if "logout" in r.url else None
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
    errs.clear()
    fails.clear()
    pg.get_by_text("Settings", exact=True).first.click(timeout=8000, force=True)
    pg.wait_for_timeout(3000)
    pg.get_by_text("Sign out", exact=False).last.click(timeout=8000, force=True)
    pg.wait_for_timeout(5000)
    print("after:", pg.url)
    print("logout requests:", reqs)
    print("console errs:", errs)
    print("failed:", fails)
    b.close()
