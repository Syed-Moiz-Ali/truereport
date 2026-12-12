"""Micro-experiment: console delivery + history + URL over 60s on /dashboard."""

from playwright.sync_api import sync_playwright
import time

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    got = []
    pg.on("console", lambda m: got.append(f"{m.type}:{m.text[:120]}"))
    pg.on("pageerror", lambda e: got.append(f"pageerror:{str(e)[:120]}"))
    pg.goto(
        "http://127.0.0.1:8147/dashboard", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(5)
    print("t5 url:", pg.url.replace("http://127.0.0.1:8147", ""), "nlogs:", len(got))
    pg.evaluate("console.log('HELLO-QA-PROBE')")
    time.sleep(2)
    print("heard own log:", any("HELLO-QA" in l for l in got), "nlogs:", len(got))
    for l in got[:12]:
        print("  ", l)
    for i in range(6):
        time.sleep(10)
        try:
            u = pg.url.replace("http://127.0.0.1:8147", "")
        except Exception:
            u = "?"
        h = pg.evaluate("history.length")
        print(f"t={15 + i * 10}s url:{u} history:{h} nlogs:{len(got)}")
    for l in got[:25]:
        print("  ", l)
    b.close()
