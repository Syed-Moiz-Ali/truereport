"""Phase B: UI login via real form + capture session for reuse."""

from playwright.sync_api import sync_playwright
import json

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    errs = []
    fails = []
    pg.on(
        "console",
        lambda m: (
            errs.append(f"{m.type}: {m.text[:200]}") if m.type in ("error",) else None
        ),
    )
    pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:250]}"))
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.url[:120]}")
            if r.status >= 400 and "sockjs" not in r.url and "hot" not in r.url
            else None
        ),
    )
    pg.goto(
        "http://127.0.0.1:8147/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    pg.wait_for_timeout(2500)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_timeout(2000)
    email = pg.locator('[aria-label="name@truereport.local"]')
    pwd = pg.locator('[aria-label="Enter your password"]')
    print("email/pwd count:", email.count(), pwd.count())
    email.click(force=True)
    pg.keyboard.type("platform@truereport.test", delay=10)
    pwd.click(force=True)
    pg.keyboard.type("Truereport#Local123", delay=10)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(6000)
    print("url after login:", pg.url)
    print("localStorage keys:", pg.evaluate("Object.keys(localStorage)"))
    for k in pg.evaluate("Object.keys(localStorage)"):
        v = pg.evaluate(f"localStorage.getItem({json.dumps(k)})")
        print("KEY:", k, "LEN:", len(v or ""), "HEAD:", (v or "")[:150])
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-b/screenshots/platform-admin/dashboard__1440.png"
    )
    print("---errors---")
    for e in errs[:15]:
        print(e)
    print("---failed requests---")
    for f in fails[:15]:
        print(f)
    b.close()
