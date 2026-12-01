"""Final tap strategy: fresh resolve -> scroll into view -> mouse click at
fresh center -> verify navigation. Repeat until approve opens or budget out."""

import json, re
from playwright.sync_api import sync_playwright

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"
JREF = json.load(open("docs/evidence/qa-2026-12-01/release-gate/gate_job.json"))[
    "reference"
]


def fresh_body(pg):
    return pg.evaluate("document.body.innerText") or ""


with sync_playwright() as p:
    b = p.chromium.launch(headless=False)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=60000
    )
    pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
    pg.wait_for_timeout(2500)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=120000)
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
    pg.get_by_text("Jobs", exact=True).first.click(timeout=15000)
    pg.wait_for_timeout(4000)
    pg.get_by_text(JREF, exact=False).first.click(timeout=15000)
    pg.wait_for_timeout(5000)
    print("on detail:", "Pending review" in fresh_body(pg), flush=True)

    opened = False
    for attempt in range(8):
        try:
            loc = pg.get_by_role("button", name=re.compile("Reject", re.I)).first
            loc.scroll_into_view_if_needed(timeout=5000)
            box = loc.bounding_box(timeout=5000)
            if not box:
                print(f"try {attempt}: no box", flush=True)
                pg.wait_for_timeout(2000)
                continue
            print(
                f"try {attempt}: box x={box['x']:.0f} y={box['y']:.0f} "
                f"w={box['width']:.0f} h={box['height']:.0f}",
                flush=True,
            )
            pg.mouse.click(box["x"] + box["width"] / 2, box["y"] + box["height"] / 2)
            pg.wait_for_timeout(2500)
            if "Approval reason" in fresh_body(pg):
                opened = True
                print(f"try {attempt}: APPROVE PAGE OPEN", flush=True)
                break
        except Exception as e:
            print(f"try {attempt}: {str(e)[:120]}", flush=True)
        pg.wait_for_timeout(1500)
    print("RESULT approve opened:", opened, flush=True)
    if opened:
        pg.screenshot(
            path="docs/evidence/qa-2026-12-01/release-gate/shots_nav_proof_1440.png"
        )
    b.close()
