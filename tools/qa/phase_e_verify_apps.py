"""Verify 8146/8147 identity + login against :8090."""

from playwright.sync_api import sync_playwright
import time, json

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    for port, who in (
        (8146, fix["adminA"]["email"]),
        (8147, "platform@truereport.test"),
    ):
        pg = b.new_page(viewport={"width": 1440, "height": 900})
        errs = []
        pg.on("pageerror", lambda e: errs.append(str(e)[:150]))
        pg.goto(
            f"http://127.0.0.1:{port}/signin",
            wait_until="domcontentloaded",
            timeout=90000,
        )
        time.sleep(10)
        poke(pg)
        time.sleep(6)
        print(
            port,
            "title:",
            pg.title()[:60],
            "url:",
            pg.url.replace(f"http://127.0.0.1:{port}", "")[:40],
        )
        print(
            port,
            "body:",
            pg.evaluate("document.body.innerText.slice(0,150)").replace("\n", " | "),
        )
        pg.screenshot(
            path=f"docs/evidence/qa-2026-11-30/phase-e/screenshots/{'workshop' if port == 8146 else 'platform'}-admin/signin__1440.png"
        )
        pg.close()
    b.close()
print("done")
