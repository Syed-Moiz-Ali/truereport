"""Gallery file-chooser probe on cover-photo step."""

from playwright.sync_api import sync_playwright
import time, json, os

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open(EV + "/offline_job2.json"))["id"]
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 390, "height": 844},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/tech_storage.json",
        accept_downloads=True,
    )
    pg = ctx.new_page()
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{off}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(6)
    pg.screenshot(path=EV + "/screenshots/technician/off_cover__390.png")
    # tap Gallery (lower button ~195,380 based on earlier shot)
    try:
        with pg.expect_file_chooser(timeout=15000) as fc:
            pg.touchscreen.tap(195, 380)
        chooser = fc.value
        print(
            "FILECHOOSER!",
            chooser.page.url if hasattr(chooser, "page") else "",
            flush=True,
        )
        chooser.set_files("/tmp/qa_ev.jpg")
        time.sleep(8)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        pg.screenshot(path=EV + "/screenshots/technician/off_gallery_uploaded__390.png")
    except Exception as e:
        print("no chooser:", str(e)[:200], flush=True)
        pg.touchscreen.tap(195, 315)
        time.sleep(5)
        pg.screenshot(path=EV + "/screenshots/technician/off_takephoto__390.png")
    b.close()
print("done")
