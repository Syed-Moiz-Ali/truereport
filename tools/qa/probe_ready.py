"""Quick readiness probe: is the workshop debug app serving Flutter content?"""

from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1024, "height": 768})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_timeout(15000)
    print("title:", pg.title())
    checks = pg.evaluate(
        "({placeholder: !!document.querySelector('flt-semantics-placeholder'),"
        " glass: !!document.querySelector('flt-glass-pane'),"
        " bootstrap: !!document.querySelector('script[src*=\"flutter_bootstrap\"]'),"
        " splash: !!document.getElementById('app-splash'),"
        " bodyLen: (document.body.innerText || '').length})"
    )
    print("checks:", checks)
    print("body head:", (pg.evaluate("document.body.innerText") or "")[:300])
    b.close()
