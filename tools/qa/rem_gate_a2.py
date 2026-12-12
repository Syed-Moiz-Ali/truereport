"""GATE A2 — QA-E4 sign-out, HEADED Chromium + Firefox (headless=False).
Asserts: /signin landing, POST /auth/logout 204, zero failed requests,
zero console errors, refresh-token reuse -> 401.
Output: release-gate/qa_e4_signout_{chromium,firefox}.json + shots.
"""

import json, os, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-12-01/release-gate"
os.makedirs(EV + "/screenshots", exist_ok=True)
os.makedirs(EV + "/console", exist_ok=True)
BASE = "http://127.0.0.1:8090"
APP = "http://127.0.0.1:8146"


def login(e, pw):
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.loads(urllib.request.urlopen(r, timeout=20).read())


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EMAIL, PW = fix["adminA"]["email"], "QaTest#2026!"


def enable_semantics(pg):
    pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    pg.wait_for_timeout(2500)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=180000)
    pg.wait_for_timeout(2000)


def do_login(pg):
    pg.goto(APP + "/signin", wait_until="domcontentloaded", timeout=60000)
    enable_semantics(pg)
    labs = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]'))"
        ".map(e=>e.getAttribute('aria-label')).filter(Boolean)"
    )
    elab = next((l for l in labs if "@" in l), None)
    plab = next((l for l in labs if "password" in l.lower()), None)
    assert elab and plab, labs
    pg.locator(f'//*[@aria-label="{elab}"]').click(timeout=8000)
    pg.keyboard.type(EMAIL, delay=8)
    pg.locator(f'//*[@aria-label="{plab}"]').click(timeout=8000)
    pg.keyboard.type(PW, delay=8)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(7000)


def run_engine(p, name, launch):
    out = {"headless": False, "engine": name}
    try:
        b = launch()
    except Exception as e:
        out["error"] = f"launch failed: {e!r}"[:200]
        json.dump(out, open(f"{EV}/qa_e4_signout_{name}.json", "w"), indent=2)
        return out
    try:
        pg = b.new_page(viewport={"width": 1440, "height": 900})
        errs, fails, logouts = [], [], []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:250]}") if m.type == "error" else None
            ),
        )
        pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:250]}"))
        pg.on(
            "response",
            lambda r: (
                fails.append(f"{r.status} {r.request.method} {r.url[:130]}")
                if r.status >= 400
                else None
            ),
        )
        pg.on(
            "response",
            lambda r: (
                logouts.append(r.status) if "/api/v1/auth/logout" in r.url else None
            ),
        )
        do_login(pg)
        assert "/workshop" in pg.url, pg.url
        out["after_login"] = pg.url
        # capture tokens for the reuse probe before signing out
        stored = pg.evaluate("""(() => {
          const out = {};
          for (let i = 0; i < localStorage.length; i++) {
            const k = localStorage.key(i);
            if (/session|token|refresh/i.test(k)) out[k] = (localStorage.getItem(k) || '').slice(0, 60);
          }
          return out;
        })()""")
        out["stored_keys"] = list(stored.keys())
        pg.get_by_text("Settings", exact=True).first.click(timeout=15000, force=True)
        pg.wait_for_timeout(4000)
        pg.get_by_text("Sign out", exact=False).last.click(timeout=10000, force=True)
        pg.wait_for_timeout(5000)
        out["signed_out_url"] = pg.url
        out["signed_out"] = "/signin" in pg.url
        out["logout_posts"] = logouts
        pg.screenshot(path=f"{EV}/screenshots/workshop_signedout_1440_{name}.png")

        # refresh-token reuse after logout must 401 (session revoked server-side)
        reuse = None
        try:
            full = pg.evaluate("""(() => {
              for (let i = 0; i < localStorage.length; i++) {
                const k = localStorage.key(i);
                const v = localStorage.getItem(k) || '';
                if (/refresh/i.test(v) && v.length > 40) return v;
                try {
                  const j = JSON.parse(v);
                  if (j && j.refreshToken) return j.refreshToken;
                } catch (e) {}
              }
              return null;
            })()""")
            if full:
                r = urllib.request.Request(
                    BASE + "/api/v1/auth/refresh",
                    data=json.dumps({"refreshToken": full}).encode(),
                    headers={"Content-Type": "application/json"},
                    method="POST",
                )
                try:
                    urllib.request.urlopen(r, timeout=15)
                    reuse = "unexpected-200"
                except urllib.error.HTTPError as e:
                    reuse = e.code
        except Exception as e:
            reuse = f"probe-error: {e!r}"[:120]
        out["refresh_reuse"] = reuse
        out["console_errors"] = errs
        out["failed_requests"] = fails
        open(f"{EV}/console/qa_e4_{name}.log", "w").write(
            "\n".join(errs) + "\n---failed---\n" + "\n".join(fails)
        )
        assert out["signed_out"], out["signed_out_url"]
        assert 204 in logouts, logouts
        assert not fails, fails
        assert not errs, errs
        assert reuse == 401, reuse
        out["verdict"] = "PASS"
        print(name, "QA-E4 HEADED PASS", flush=True)
    except Exception as e:
        out["verdict"] = f"FAIL: {e!r}"[:400]
        print(name, "QA-E4 FAIL:", str(e)[:300], flush=True)
    finally:
        try:
            b.close()
        except Exception:
            pass
    json.dump(out, open(f"{EV}/qa_e4_signout_{name}.json", "w"), indent=2)
    return out


def main():
    from playwright.sync_api import sync_playwright

    res = {}
    with sync_playwright() as p:
        res["chromium"] = run_engine(
            p, "chromium", lambda: p.chromium.launch(headless=False)
        )
        res["firefox"] = run_engine(
            p, "firefox", lambda: p.firefox.launch(headless=False)
        )
    print(json.dumps({k: v.get("verdict", v) for k, v in res.items()}, indent=1))


main()
