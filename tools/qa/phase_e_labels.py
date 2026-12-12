"""Dump aria-labels on workshop signin."""

from playwright.sync_api import sync_playwright
import time

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(22)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(3)
    print(
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,20)"
        ),
        flush=True,
    )
    print(
        pg.evaluate("document.body.innerText.slice(0,200)").replace(chr(10), " | "),
        flush=True,
    )
    b.close()
print("done")
