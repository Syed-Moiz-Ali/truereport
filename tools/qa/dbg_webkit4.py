"""WebKit: capture console/network around submit."""

import json
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"

with sync_playwright() as p:
    b = p.webkit.launch(headless=True)
    pg = b.new_page(viewport={"width": 1024, "height": 768})
    errs, fails = [], []
    pg.on(
        "console",
        lambda m: (
            errs.append(f"{m.type}: {m.text[:200]}") if m.type == "error" else None
        ),
    )
    pg.on("requestfailed", lambda r: fails.append(f"FAIL {r.url[:120]} {r.failure}"))
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.url[:120]}") if r.status >= 400 else None
        ),
    )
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
    pg.locator('//*[@aria-label="Enter your password"]').click(timeout=8000)
    pg.keyboard.type(PW, delay=20)
    pg.get_by_text("Sign in", exact=True).first.click(timeout=8000, force=True)
    pg.wait_for_timeout(10000)
    print("url:", pg.url)
    print("FULL BODY:")
    print((pg.evaluate("document.body.innerText") or "")[:2000])
    print("console errs:", errs[:10])
    print("failed req:", fails[:10])
    b.close()
