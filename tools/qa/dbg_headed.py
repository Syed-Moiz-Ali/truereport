"""Headless vs headed pill-tap comparison."""

import json, re
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"
JREF = json.load(open("docs/evidence/qa-2026-12-01/release-gate/gate_job.json"))[
    "reference"
]


def attempt(headless):
    with sync_playwright() as p:
        b = p.chromium.launch(headless=headless)
        pg = b.new_page(viewport={"width": 1440, "height": 900})
        pg.goto(
            "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=60000
        )
        pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
        pg.wait_for_timeout(2500)
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        pg.wait_for_function(
            "(document.body.innerText || '').length > 50", timeout=120000
        )
        pg.wait_for_timeout(2000)
        labs = pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]'))"
            ".map(e=>e.getAttribute('aria-label')).filter(Boolean)"
        )
        elab = next((l for l in labs if "@" in l), None)
        plab = next((l for l in labs if "password" in l.lower()), None)
        pg.locator(f'//*[@aria-label="{elab}"]').click(timeout=8000)
        pg.keyboard.type(EMAIL, delay=8)
        pg.locator(f'//*[@aria-label="{plab}"]').click(timeout=8000)
        pg.keyboard.type(PW, delay=8)
        pg.keyboard.press("Enter")
        pg.wait_for_timeout(7000)
        pg.get_by_text("Jobs", exact=True).first.click(timeout=15000, force=True)
        pg.wait_for_timeout(4000)
        pg.get_by_text(JREF, exact=False).first.click(timeout=15000, force=True)
        pg.wait_for_timeout(5000)
        pg.get_by_role("button", name=re.compile("Reject", re.I)).first.click(
            timeout=10000
        )
        pg.wait_for_timeout(5000)
        ok = "Approval reason" in (pg.evaluate("document.body.innerText") or "")
        print(f"headless={headless} -> approve:", ok, flush=True)
        b.close()
        return ok


def attempt(headless):
    ok = False
    try:
        with sync_playwright() as p:
            b = p.chromium.launch(headless=headless)
            pg = b.new_page(viewport={"width": 1440, "height": 900})
            pg.goto(
                "http://127.0.0.1:8146/signin",
                wait_until="domcontentloaded",
                timeout=60000,
            )
            pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
            pg.wait_for_timeout(2500)
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            pg.wait_for_function(
                "(document.body.innerText || '').length > 50", timeout=120000
            )
            pg.wait_for_timeout(2000)
            labs = pg.evaluate(
                "Array.from(document.querySelectorAll('[aria-label]'))"
                ".map(e=>e.getAttribute('aria-label')).filter(Boolean)"
            )
            elab = next((l for l in labs if "@" in l), None)
            plab = next((l for l in labs if "password" in l.lower()), None)
            pg.locator(f'//*[@aria-label="{elab}"]').click(timeout=8000)
            pg.keyboard.type(EMAIL, delay=8)
            pg.locator(f'//*[@aria-label="{plab}"]').click(timeout=8000)
            pg.keyboard.type(PW, delay=8)
            pg.keyboard.press("Enter")
            pg.wait_for_timeout(7000)
            pg.get_by_text("Jobs", exact=True).first.click(timeout=15000, force=True)
            pg.wait_for_timeout(4000)
            pg.get_by_text(JREF, exact=False).first.click(timeout=15000, force=True)
            pg.wait_for_timeout(5000)
            try:
                pg.get_by_role("button", name=re.compile("Reject", re.I)).first.click(
                    timeout=10000
                )
            except Exception as e:
                print(f"headless={headless} tap issue:", str(e)[:120])
            pg.wait_for_timeout(5000)
            ok = "Approval reason" in (pg.evaluate("document.body.innerText") or "")
            print(f"headless={headless} -> approve:", ok, flush=True)
            b.close()
    except Exception as e:
        print(f"headless={headless} ERROR:", str(e)[:200], flush=True)
    return ok


r1 = attempt(True)
r2 = attempt(False)
print("RESULT headless:", r1, "headed:", r2)
