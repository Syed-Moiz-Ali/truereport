"""Decisive: full console + URL timeline for /dashboard, 100s."""

from playwright.sync_api import sync_playwright
import time

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    logs = []
    pg.on(
        "console",
        lambda m: logs.append(f"{round(time.time() - T0, 1)}s {m.type}:{m.text[:150]}"),
    )
    pg.on(
        "pageerror",
        lambda e: logs.append(
            f"{round(time.time() - T0, 1)}s pageerror:{str(e)[:150]}"
        ),
    )
    global T0
    T0 = time.time()
    pg.goto(
        "http://127.0.0.1:8147/dashboard", wait_until="domcontentloaded", timeout=90000
    )
    for i in range(10):
        time.sleep(10)
        try:
            u = pg.url.replace("http://127.0.0.1:8147", "")
        except Exception:
            u = "?"
        print(f"t={round(time.time() - T0, 1)}s url:{u} nlogs:{len(logs)}", flush=True)
        if u == "/signin":
            break
    for l in logs:
        print("  ", l)
    b.close()
