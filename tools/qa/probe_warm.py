"""Instrument warm navigation: console auth logs + reboot detection."""

from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    logs = []
    pg.on("console", lambda m: logs.append(f"{m.type}: {m.text[:160]}"))
    pg.goto(
        "http://127.0.0.1:8147/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_timeout(25000)
    print("after boot:", pg.url.replace("http://127.0.0.1:8147", ""))
    auth_logs = [l for l in logs if "Auth" in l]
    print("auth logs:", auth_logs[:8])
    logs.clear()
    pg.goto(
        "http://127.0.0.1:8147/dashboard", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_timeout(15000)
    print("after goto dashboard:", pg.url.replace("http://127.0.0.1:8147", ""))
    print("logs since nav:")
    for l in logs[:30]:
        print(" ", l)
    ctx.close()
    b.close()
