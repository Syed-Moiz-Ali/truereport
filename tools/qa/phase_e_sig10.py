"""Phase E: signature full submit - name + draw + Save tap + API verify."""

from playwright.sync_api import sync_playwright
import time, json, urllib.request

EVD = "docs/evidence/qa-2026-11-30/phase-d"
EVE = "docs/evidence/qa-2026-11-30/phase-e"
TSS = EVE + "/screenshots/technician"
job = json.load(open(EVE + "/spoof_job.json"))["id"]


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
        storage_state=EVD + "/tech_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}/signature",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(4)
    pg.locator('[aria-label="Enter your full name"]').click(force=True)
    time.sleep(1)
    pg.keyboard.type("QA UIDCap", delay=15)
    time.sleep(2)
    pg.mouse.move(120, 470)
    pg.mouse.down()
    for x in range(120, 280, 10):
        pg.mouse.move(x, 475)
        time.sleep(0.02)
    pg.mouse.up()
    time.sleep(3)
    pg.screenshot(path=TSS + "/sig10_ready__390.png")
    pg.touchscreen.tap(105, 815)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=TSS + "/sig10_saved__390.png")
    print(
        "after save:",
        pg.evaluate("document.body.innerText.slice(0,200)").replace("\n", " | "),
        flush=True,
    )
    b.close()
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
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
    f"http://127.0.0.1:8090/api/v1/technician/jobs/{job}/summary",
    headers={"Authorization": "Bearer " + tok},
)
print(
    "summary:", urllib.request.urlopen(r, timeout=20).read().decode()[:300], flush=True
)
print("done sig10", flush=True)
