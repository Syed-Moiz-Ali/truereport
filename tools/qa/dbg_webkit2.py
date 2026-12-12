"""Deep debug: focus/click behavior on WebKit Flutter text fields."""

from playwright.sync_api import sync_playwright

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
    box = pg.locator('//*[@aria-label="name@workshop.com"]').bounding_box()
    print("email box:", box)
    el = pg.locator('//*[@aria-label="name@workshop.com"]')
    try:
        el.click(timeout=8000)
        print("plain click ok")
    except Exception as e:
        print("plain click FAIL:", str(e)[:200])
    pg.wait_for_timeout(1000)
    print(
        "activeElement:",
        pg.evaluate("document.activeElement ? document.activeElement.tagName : 'none'"),
    )
    pg.keyboard.type("a@b.c", delay=30)
    pg.wait_for_timeout(1000)
    print(
        "body has typed text:",
        "a@b.c" in (pg.evaluate("document.body.innerText") or ""),
    )
    pg.screenshot(path="tools/qa/webkit_focus.png")
    print("shot saved")
    b.close()
