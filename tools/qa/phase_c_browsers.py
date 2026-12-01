"""Browser matrix: firefox + webkit signin render smoke."""

from playwright.sync_api import sync_playwright
import time

for browser in ("firefox", "webkit"):
    try:
        with sync_playwright() as p:
            b = getattr(p, browser).launch(headless=True)
            ctx = b.new_context(viewport={"width": 1440, "height": 900})
            pg = ctx.new_page()
            pg.goto(
                "http://127.0.0.1:8146/signin",
                wait_until="domcontentloaded",
                timeout=90000,
            )
            time.sleep(15)
            try:
                pg.evaluate("document.title")
            except Exception:
                pass
            time.sleep(10)
            pg.screenshot(
                path=f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/signin_{browser}__1440.png"
            )
            import os

            print(
                browser,
                "shot size:",
                os.path.getsize(
                    f"docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/signin_{browser}__1440.png"
                ),
                flush=True,
            )
            b.close()
    except Exception as e:
        print(browser, "FAIL:", ascii(str(e)[:300]), flush=True)
print("matrix done")
