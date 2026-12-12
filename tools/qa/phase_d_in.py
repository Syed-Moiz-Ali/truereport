"""Phase D signed-in sweep (technician release 8145): login + all routes, poke-gated."""

from playwright.sync_api import sync_playwright
import json, csv, time, os

BASE = "http://127.0.0.1:8145"
EV = "docs/evidence/qa-2026-11-30/phase-d"
SS = EV + "/screenshots/technician"
CON = EV + "/console"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
JOB = fix["jobId"]
ROUTES = [
    "/jobs",
    f"/jobs/{JOB}",
    f"/jobs/{JOB}/items/ENG-OIL-01",
    f"/jobs/{JOB}/summary",
    f"/jobs/{JOB}/signature",
    f"/jobs/{JOB}/completed",
    "/profile",
    "/sync",
    "/sync/conflicts/x",
    "/unauthorized",
    "/nope-xyz",
    "/signin",
]
CSV = EV + "/surfaces.csv"
HDR = [
    "surface",
    "signed_out",
    "signed_in",
    "actions",
    "console",
    "screenshot",
    "verdict",
    "notes",
]


def slug(r):
    return (r.replace("/", "_").replace(":", "") or "root").strip("_") or "root"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx0 = b.new_context(
        viewport={"width": 390, "height": 844}, is_mobile=True, has_touch=True
    )
    pg0 = ctx0.new_page()
    pg0.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=90000)
    try:
        pg0.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    time.sleep(3)
    poke(pg0)
    time.sleep(2)
    try:
        pg0.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass
    n = pg0.evaluate("document.querySelectorAll('[aria-label]').length")
    if n <= 1:
        try:
            pg0.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            time.sleep(2)
        except Exception:
            pass
    pg0.locator('[aria-label="name@workshop.com"]').click(force=True)
    pg0.keyboard.type(fix["techA1"]["email"], delay=8)
    pg0.locator('[aria-label="Enter your password"]').click(force=True)
    pg0.keyboard.type("QaTest#2026!", delay=8)
    pg0.keyboard.press("Enter")
    t0 = time.time()
    while time.time() - t0 < 90:
        poke(pg0)
        time.sleep(2)
        try:
            u = pg0.url.replace(BASE, "")
        except Exception:
            break
        if u == "/jobs":
            break
    print("tech login lands:", pg0.url.replace(BASE, ""), flush=True)
    pg0.screenshot(path=f"{SS}/jobs_in__390.png")
    ctx0.storage_state(path=EV + "/tech_storage.json")
    ctx0.close()
    ctx = b.new_context(
        viewport={"width": 390, "height": 844},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/tech_storage.json",
    )
    for route in ROUTES:
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:180]}") if m.type == "error" else None
            ),
        )
        pg.on("pageerror", lambda e: errs.append(str(e)[:250]))
        pg.on(
            "response",
            lambda r: (
                fails.append(f"{r.status} {r.url[:120]}")
                if (r.status >= 400 and "127.0.0.1:8090" in r.url)
                else None
            ),
        )
        try:
            pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
            time.sleep(3)
            poke(pg)
            t1 = time.time()
            fin = ""
            while time.time() - t1 < 45:
                poke(pg)
                time.sleep(2)
                try:
                    fin = pg.url.replace(BASE, "")
                except Exception:
                    break
                if fin:
                    break
            time.sleep(4)
            poke(pg)
            tag = f"{slug(route)}_in"
            shot = f"{SS}/{tag}__390.png"
            pg.screenshot(path=shot)
            print(
                f"IN {route} -> {fin} | errs:{len(errs)} fails:{len(fails)}", flush=True
            )
        except Exception as e:
            fin = ""
            shot = ""
            print(f"IN {route} BLOCKED {str(e)[:120]}", flush=True)
        exp = route if route not in ("/signin",) else "/jobs"
        with open(CSV, "a", newline="", encoding="utf-8") as f:
            csv.DictWriter(f, fieldnames=HDR).writerow(
                {
                    "surface": route,
                    "signed_out": "",
                    "signed_in": fin,
                    "actions": "",
                    "console": " | ".join(errs[:4]),
                    "screenshot": shot,
                    "verdict": ("PASS" if not errs and not fails else "REVIEW"),
                    "notes": "in",
                }
            )
        pg.close()
    ctx.close()
    b.close()
print("done signed-in")
