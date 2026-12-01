"""Phase E: vehicle-photo UI upload via file chooser on spoof job hub."""

from playwright.sync_api import sync_playwright
import time, json
from PIL import Image

EV = "docs/evidence/qa-2026-11-30/phase-d"
EVE = "docs/evidence/qa-2026-11-30/phase-e"
SS = EVE + "/screenshots/technician"
job = json.load(open(EVE + "/spoof_job.json"))["id"]
img = Image.new("RGB", (800, 600), color=(20, 60, 120))
img.save("/tmp/qa_vehicle.jpg", quality=85)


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
        accept_downloads=True,
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=SS + "/veh_hub__390.png")
    # probe taps across upper area to find upload affordance
    for y in (250, 330, 410, 490, 570, 650):
        try:
            with pg.expect_file_chooser(timeout=5000) as fc:
                pg.touchscreen.tap(195, y)
                time.sleep(1)
            print("chooser at y=", y, flush=True)
            fc.value.set_files("/tmp/qa_vehicle.jpg")
            time.sleep(10)
            poke(pg)
            time.sleep(4)
            pg.screenshot(path=SS + "/veh_uploaded__390.png")
            print(
                "after upload:",
                pg.evaluate("document.body.innerText.slice(0,200)").replace(
                    "\n", " | "
                ),
                flush=True,
            )
            break
        except Exception as e:
            continue
    print("errs:", errs[:8], flush=True)
    b.close()
import urllib.request

tok = json.loads(
    urllib.request.urlopen(
        urllib.request.Request(
            "http://127.0.0.1:8090/api/v1/auth/login",
            data=json.dumps(
                {
                    "email": json.load(
                        open("docs/evidence/qa-2026-11-30/fixtures.json")
                    )["techA1"]["email"],
                    "password": "QaTest#2026!",
                }
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    )
    .read()
    .decode()
).get("accessToken")
r = urllib.request.Request(
    f"http://127.0.0.1:8090/api/v1/technician/jobs/{job}/vehicle-photo",
    headers={"Authorization": "Bearer " + tok},
)
try:
    resp = urllib.request.urlopen(r, timeout=20)
    print(
        "vehicle-photo api:",
        resp.status,
        resp.headers.get("Content-Type"),
        len(resp.read()),
        flush=True,
    )
except Exception as e:
    print("vehicle-photo api:", str(e)[:150], flush=True)
print("done veh", flush=True)
