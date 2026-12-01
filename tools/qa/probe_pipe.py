"""Pipe test: does console delivery work at all right now?"""

from playwright.sync_api import sync_playwright
import time

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context()
    pg = ctx.new_page()
    got = []
    pg.on("console", lambda m: got.append(f"{m.type}:{m.text[:100]}"))
    pg.goto("about:blank")
    time.sleep(1)
    pg.evaluate("console.log('PIPE-TEST-123')")
    time.sleep(2)
    print("heard:", [l for l in got])
    # now the app
    pg.goto(
        "http://127.0.0.1:8147/dashboard", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(8)
    print("url:", pg.url.replace("http://127.0.0.1:8147", ""), "nlogs:", len(got))
    pg.evaluate("console.log('PIPE-TEST-456')")
    time.sleep(2)
    print("heard456:", any("456" in l for l in got), "nlogs:", len(got))
    for l in got[:10]:
        print("  ", l)
    b.close()
