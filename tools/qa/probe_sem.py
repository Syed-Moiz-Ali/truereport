"""Semantics depth probe on dashboard + workshops."""

from playwright.sync_api import sync_playwright
import json

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8147/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    pg.wait_for_timeout(2000)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_timeout(1500)
    pg.locator('[aria-label="name@truereport.local"]').click(force=True)
    pg.keyboard.type("platform@truereport.test", delay=5)
    pg.locator('[aria-label="Enter your password"]').click(force=True)
    pg.keyboard.type("Truereport#Local123", delay=5)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(7000)
    for route in ("/dashboard", "/workshops", "/audit-log", "/checklist/items"):
        pg.goto(
            "http://127.0.0.1:8147" + route,
            wait_until="domcontentloaded",
            timeout=60000,
        )
        pg.wait_for_timeout(5000)
        n0 = pg.evaluate("document.querySelectorAll('[aria-label]').length")
        ph = pg.evaluate(
            "document.querySelectorAll('flt-semantics-placeholder').length"
        )
        pg.evaluate(
            "var el=document.querySelector('flt-semantics-placeholder'); if(el) el.click()"
        )
        pg.wait_for_timeout(1500)
        n1 = pg.evaluate("document.querySelectorAll('[aria-label]').length")
        roles = pg.evaluate(
            "JSON.stringify(Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('role')).reduce((a,r)=>(a[r]=(a[r]||0)+1,a),{}))"
        )
        print(
            route,
            "placeholder:",
            ph,
            "labels before/after:",
            n0,
            n1,
            "roles:",
            roles,
            flush=True,
        )
    b.close()
