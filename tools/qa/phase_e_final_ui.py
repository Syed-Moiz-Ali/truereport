"""Phase E: jobA via Published pill (corrected x) + full signature capture."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
EVD = "docs/evidence/qa-2026-11-30/phase-d"
SS = EV + "/screenshots/workshop-admin"
TSS = EV + "/screenshots/technician"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/workshop_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.mouse.click(700, 857)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.mouse.click(1100, 249)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/jobs_published_filter2__1440.png")
    print(
        "filter2:",
        pg.evaluate("document.body.innerText.slice(0,120)").replace("\n", " | "),
        flush=True,
    )
    pg.mouse.click(700, 340)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/jobA_published_detail__1440.png")
    print("A detail taken", flush=True)
    pg.mouse.wheel(0, 1000)
    time.sleep(4)
    poke(pg)
    time.sleep(2)
    pg.screenshot(path=f"{SS}/jobA_published_scroll__1440.png")
    pg.mouse.wheel(0, 1000)
    time.sleep(4)
    poke(pg)
    time.sleep(2)
    pg.screenshot(path=f"{SS}/jobA_published_scroll2__1440.png")
    print("done A", flush=True)
    pg.close()
    # signature full flow on spoof job
    job = json.load(open(EV + "/spoof_job.json"))["id"]
    ctx2 = b.new_context(
        viewport={"width": 390, "height": 844},
        is_mobile=True,
        has_touch=True,
        storage_state=EVD + "/tech_storage.json",
    )
    pg2 = ctx2.new_page()
    pg2.goto(
        f"http://127.0.0.1:8145/jobs/{job}/signature",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    try:
        pg2.evaluate("document.title")
    except Exception:
        pass
    time.sleep(6)
    pg2.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(4)
    pg2.locator('[aria-label="Enter your full name"]').click(force=True)
    time.sleep(1)
    pg2.keyboard.type("QA Spoof Signer", delay=15)
    time.sleep(2)
    pg2.screenshot(path=TSS + "/sig8_named__390.png")
    pg2.mouse.move(120, 470)
    pg2.mouse.down()
    for x in range(120, 280, 10):
        pg2.mouse.move(x, 475)
        time.sleep(0.02)
    pg2.mouse.up()
    time.sleep(3)
    pg2.screenshot(path=TSS + "/sig8_drawn__390.png")
    # find Save via semantics and click
    lbls = pg2.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,16)"
    )
    print(lbls, flush=True)
    pg2.screenshot(path=TSS + "/sig8_predraw2__390.png")
    b.close()
print("done", flush=True)
