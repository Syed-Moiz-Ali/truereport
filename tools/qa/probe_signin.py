"""Probe Flutter web semantics on signin page v2."""

from playwright.sync_api import sync_playwright
import json

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    errs = []
    pg.on("console", lambda m: errs.append(f"{m.type}: {m.text[:160]}"))
    pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:200]}"))
    pg.goto(
        "http://127.0.0.1:8147/signin", wait_until="domcontentloaded", timeout=60000
    )
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception as e:
        print("no placeholder after 120s:", str(e)[:200])
    pg.wait_for_timeout(3000)
    print(
        "placeholder count:",
        pg.evaluate("document.querySelectorAll('flt-semantics-placeholder').length"),
    )
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_timeout(4000)
    labels = pg.evaluate("""Array.from(document.querySelectorAll('[aria-label]')).map(e => ({
        role: e.getAttribute('role'), label: e.getAttribute('aria-label'),
        tag: e.tagName, text: (e.innerText||'').slice(0,80)
    })).slice(0, 160)""")
    print(json.dumps(labels, indent=1)[:7000])
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-b/screenshots/platform-admin/signin__1440.png"
    )
    print("---console---")
    for e in errs[:20]:
        print(e)
    b.close()
