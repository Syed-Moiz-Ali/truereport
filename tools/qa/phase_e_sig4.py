"""Phase E: signature name via JS input event + draw + save."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
EVE = "docs/evidence/qa-2026-11-30/phase-e"
SS = EVE + "/screenshots/technician"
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
        storage_state=EV + "/tech_storage.json",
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
    n = pg.evaluate("document.querySelectorAll('input').length")
    print("inputs:", n, flush=True)
    ok = pg.evaluate("""() => {
      const inputs=[...document.querySelectorAll('input')];
      const el=inputs.find(i=>i.type!=='password'&&i.type!=='submit')||inputs[0];
      if(!el) return 'no-input';
      el.focus();
      const setter=Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype,'value').set;
      setter.call(el,'QA Spoof Signer');
      el.dispatchEvent(new Event('input',{bubbles:true}));
      el.dispatchEvent(new Event('change',{bubbles:true}));
      return 'set:'+el.value;
    }""")
    print(ok, flush=True)
    time.sleep(3)
    pg.screenshot(path=SS + "/sig4_named__390.png")
    pg.mouse.move(120, 470)
    pg.mouse.down()
    for x in range(120, 280, 10):
        pg.mouse.move(x, 475)
        time.sleep(0.02)
    pg.mouse.up()
    time.sleep(3)
    pg.screenshot(path=SS + "/sig4_drawn__390.png")
    pg.touchscreen.tap(140, 800)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=SS + "/sig4_saved__390.png")
    print(
        "after save:",
        pg.evaluate("document.body.innerText.slice(0,200)").replace("\n", " | "),
        flush=True,
    )
    b.close()
print("done sig4", flush=True)
