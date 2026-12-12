"""Phase E: public report screenshots 1440 + 390 (substituted host, recorded)."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/public-report"
pub = json.load(open(EV + "/public_link.json"))
token = pub["url"].rsplit("/r/", 1)[-1]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    for w, h, tag in [(1440, 900, "1440"), (390, 844, "390")]:
        pg = b.new_page(viewport={"width": w, "height": h})
        pg.goto(
            f"http://127.0.0.1:8090/r/{token}",
            wait_until="domcontentloaded",
            timeout=90000,
        )
        time.sleep(12)
        poke(pg)
        time.sleep(6)
        pg.screenshot(path=f"{SS}/public_top__{tag}.png", full_page=(tag == "390"))
        print(tag, pg.title()[:60], flush=True)
        pg.mouse.wheel(0, 1500)
        time.sleep(4)
        poke(pg)
        time.sleep(2)
        pg.screenshot(path=f"{SS}/public_mid__{tag}.png")
        pg.close()
    b.close()
print("done pubscreens", flush=True)
