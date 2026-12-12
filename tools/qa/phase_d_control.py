"""Control: tap result+save ONLINE, verify advance + row creation."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open(EV + "/offline_job2.json"))["id"]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 390, "height": 844},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/tech_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{off}/items/BRK-PAD-01",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.touchscreen.tap(195, 400)
    time.sleep(3)
    poke(pg)
    pg.touchscreen.tap(195, 775)
    time.sleep(10)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=EV + "/screenshots/technician/ctl_after_save__390.png")
    print("done tap", flush=True)
    b.close()
import urllib.request

tok = json.loads(
    urllib.request.urlopen(
        urllib.request.Request(
            "http://127.0.0.1:8090/api/v1/auth/login",
            data=json.dumps(
                {"email": fix["techA1"]["email"], "password": "QaTest#2026!"}
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    )
    .read()
    .decode()
).get("accessToken")
r = urllib.request.Request(
    f"http://127.0.0.1:8090/api/v1/technician/jobs/{off}/items/BRK-PAD-01/evidence",
    headers={"Authorization": "Bearer " + tok},
)
print(urllib.request.urlopen(r, timeout=20).read().decode()[:200])
