"""Focused redirect timing probe: /dashboard and /workshops/register signed-out."""

from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    for route in ("/dashboard", "/workshops/register", "/workshops/new", "/audit-log"):
        ctx = b.new_context(viewport={"width": 1440, "height": 900})
        pg = ctx.new_page()
        pg.goto(
            "http://127.0.0.1:8147" + route,
            wait_until="domcontentloaded",
            timeout=60000,
        )
        for i in range(8):
            pg.wait_for_timeout(3000)
            print(
                route,
                f"t={(i + 1) * 3}s",
                pg.url.replace("http://127.0.0.1:8147", ""),
                flush=True,
            )
            if pg.url.endswith(route) is False:
                break
        ctx.close()
    b.close()
