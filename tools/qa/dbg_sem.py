"""Debug: dump semantics structure of the release workshop signin."""

from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1024, "height": 768})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    pg.wait_for_timeout(3000)
    print(
        "placeholder:",
        pg.evaluate("!!document.querySelector('flt-semantics-placeholder')"),
    )
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    try:
        pg.wait_for_function(
            "(document.body.innerText || '').length > 50", timeout=120000
        )
        print("first frame ok")
    except Exception as e:
        print("first frame TIMEOUT")
    pg.wait_for_timeout(3000)
    print("body len:", pg.evaluate("(document.body.innerText || '').length"))
    print("body head:", (pg.evaluate("document.body.innerText") or "")[:500])
    print(
        "textbox count:",
        pg.evaluate("document.querySelectorAll('[role=\"textbox\"]').length"),
    )
    print(
        "aria-label count:",
        pg.evaluate("document.querySelectorAll('[aria-label]').length"),
    )
    print(
        "labels:",
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('role')+':'+e.getAttribute('aria-label')).slice(0,40)"
        ),
    )
    b.close()
