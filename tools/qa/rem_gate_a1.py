"""GATE A1 — QA-E3 reject, HEADED Chromium (headless=False), 1440x900.
Hardened after a misaimed tap approved a gate job: every tap verifies the
target's accessible identity first, and the job status is asserted via API
after each step (PENDING_REVIEW must hold until the real submit).
1. Empty reason -> Reject: inline validation, NO POST /reject fired.
2. Reason entered -> Reject: POST /reject 200, status REJECTED, audit entry.
Requires release-gate/gate_job.json (PENDING_REVIEW).
Output: release-gate/qa_e3_reject.json + har/ + screenshots/ + console/.
"""

import json, os, re, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-12-01/release-gate"
os.makedirs(EV + "/har", exist_ok=True)
os.makedirs(EV + "/screenshots", exist_ok=True)
os.makedirs(EV + "/console", exist_ok=True)
BASE = "http://127.0.0.1:8090"
APP = "http://127.0.0.1:8146"
out = {"headless": False, "engine": "chromium"}


def api(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            b = x.read()
            try:
                return x.status, json.loads(b.decode() or "null")
            except Exception:
                return x.status, b
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:300]


def login(e, pw):
    s, b = api("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
gate = json.load(open(f"{EV}/gate_job.json"))
JID, JREF = gate["jobId"], gate["reference"]
print("gate job:", JID, JREF, flush=True)


def job_status(tok):
    s, b = api("GET", f"/api/v1/workshop/jobs/{JID}", tok=tok)
    assert s == 200, (s, b)
    return b.get("status")


def enable_semantics(pg):
    pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    pg.wait_for_timeout(2500)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=180000)
    pg.wait_for_timeout(2000)


def labels_of(pg):
    return pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]'))"
        ".map(e=>e.getAttribute('aria-label')).filter(Boolean)"
    )


def do_login(pg, email, pw):
    pg.goto(APP + "/signin", wait_until="domcontentloaded", timeout=60000)
    enable_semantics(pg)
    labs = labels_of(pg)
    elab = next((l for l in labs if "@" in l), None)
    plab = next((l for l in labs if "password" in l.lower()), None)
    assert elab and plab, labs
    pg.locator(f'//*[@aria-label="{elab}"]').click(timeout=8000)
    pg.keyboard.type(email, delay=8)
    pg.locator(f'//*[@aria-label="{plab}"]').click(timeout=8000)
    pg.keyboard.type(pw, delay=8)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(7000)


def describe(el):
    try:
        return el.evaluate(
            "e => ((e.getAttribute('aria-label') || '') + ' / ' + "
            "(e.innerText || '').slice(0, 60))"
        )
    except Exception as e:
        return f"<unreadable {e!r}"[:120]


def click_reject(pg, tag):
    """Click the Reject button after verifying its identity. Returns identity."""
    cands = pg.get_by_role("button", name=re.compile("Reject", re.I))
    n = cands.count()
    assert n >= 1, f"{tag}: no Reject button found"
    ident = describe(cands.first)
    assert re.search(r"reject", ident, re.I), f"{tag}: wrong target: {ident}"
    assert not re.match(r"\s*approve", ident.strip(), re.I), (
        f"{tag}: target is Approve: {ident}"
    )
    cands.first.click(timeout=10000)
    return ident


def main():
    from playwright.sync_api import sync_playwright

    with sync_playwright() as p:
        b = p.chromium.launch(headless=False)
        ctx = b.new_context(
            viewport={"width": 1440, "height": 900},
            record_har_path=f"{EV}/har/qa_e3.har",
        )
        pg = ctx.new_page()
        errs, fails, reject_posts = [], [], []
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
            "request",
            lambda r: (
                reject_posts.append(f"{r.method} {r.url[:150]}")
                if "/reject" in r.url
                else None
            ),
        )
        try:
            do_login(pg, fix["adminA"]["email"], "QaTest#2026!")
            assert "/workshop" in pg.url, pg.url
            out["after_login"] = pg.url

            pg.get_by_text("Jobs", exact=True).first.click(timeout=15000)
            pg.wait_for_timeout(4000)
            pg.get_by_text(JREF, exact=False).first.click(timeout=15000)
            pg.wait_for_timeout(4000)
            out["detail_opened"] = JREF in (
                pg.evaluate("document.body.innerText") or ""
            )
            assert out["detail_opened"], "detail did not open"
            pg.screenshot(path=f"{EV}/screenshots/workshop_reject_detail_1440.png")

            # navigate: tap the verified Reject pill -> approve page. The
            # shell renders first; the decision card (single combined
            # aria-label) arrives with the job payload.
            click_reject(pg, "pill")
            try:
                pg.wait_for_function(
                    "() => /APPROVE AND ISSUE|Review and finalize/.test(document.body.innerText || '')",
                    timeout=30000,
                )
                shelled = True
            except Exception:
                shelled = False
            assert shelled, "approve page did not open"
            try:
                pg.wait_for_function(
                    """() => Array.from(document.querySelectorAll('[aria-label]')).some("""
                    """e => /eason/i.test(e.getAttribute('aria-label') || ''))""",
                    timeout=90000,
                )
                out["approve_page"] = True
            except Exception:
                out["approve_page"] = False
            assert out["approve_page"], "approve form did not render"
            pg.wait_for_timeout(2000)
            pg.screenshot(path=f"{EV}/screenshots/workshop_reject_form_1440.png")

            # 1. empty reason -> Reject: inline validation, NO POST /reject
            # (read innerHTML: the message node may lag behind innerText)
            n0 = len(reject_posts)
            click_reject(pg, "submit-empty")
            try:
                pg.wait_for_function(
                    "() => /reason is required/i.test(document.body.innerHTML || '')",
                    timeout=15000,
                )
                validation_shown = True
            except Exception:
                validation_shown = False
            pg.wait_for_timeout(1500)
            out["empty_reason"] = {
                "validation_shown": validation_shown,
                "reject_posts_fired": len(reject_posts) - n0,
            }
            print(
                "empty-reject: validation=",
                validation_shown,
                "posts=",
                len(reject_posts) - n0,
                flush=True,
            )
            pg.screenshot(path=f"{EV}/screenshots/workshop_reject_validation_1440.png")
            assert validation_shown, "inline validation must appear"
            assert len(reject_posts) == n0, "no POST /reject on empty reason"
            admT = login(fix["adminA"]["email"], "QaTest#2026!")
            assert job_status(admT) == "PENDING_REVIEW", "job must stay PENDING_REVIEW"

            # 2. enter reason -> Reject: POST /reject 200 + audit.
            # Type into the real DOM input (bare, no per-field label).
            reason = "Gate E2E rejection probe"
            filled = False
            try:
                pg.wait_for_selector("input", timeout=30000)
                pg.locator("input").first.click(timeout=8000)
                pg.keyboard.type(reason, delay=8)
                filled = True
            except Exception as e:
                out["fill_error"] = str(e)[:200]
            out["reason_filled"] = filled
            assert filled, "reason field not found"
            typed = pg.evaluate(
                "Array.from(document.querySelectorAll('input')).map(e => e.value)"
            )
            out["typed_values"] = typed
            assert any(reason in (v or "") for v in typed), typed
            with pg.expect_response(
                lambda r: "/reject" in r.url and r.request.method == "POST",
                timeout=30000,
            ) as resp:
                click_reject(pg, "submit-full")
            out["full_reason"] = {
                "reject_posts_fired": 1,
                "reject_status": resp.value.status,
                "reject_url": resp.value.url[:150],
            }
            print("full-reject status:", resp.value.status, flush=True)
            assert resp.value.status == 200, resp.value.status
            assert JID in resp.value.url, resp.value.url
            pg.wait_for_timeout(3000)
            pg.screenshot(path=f"{EV}/screenshots/workshop_reject_result_1440.png")

            admT = login(fix["adminA"]["email"], "QaTest#2026!")
            out["final_status"] = job_status(admT)
            platT = login("platform@truereport.test", "Truereport#Local123")
            s, aud = api(
                "GET",
                f"/api/v1/platform/audit-events?action=JOB_REJECTED&search={JID}",
                tok=platT,
            )
            items = aud if isinstance(aud, list) else aud.get("items", [])
            out["audit_entries"] = len(items)
            print(
                "final status:",
                out["final_status"],
                "| audit:",
                out["audit_entries"],
                flush=True,
            )
            assert out["final_status"] == "REJECTED", out["final_status"]
            assert out["audit_entries"] >= 1, "JOB_REJECTED audit entry missing"

            out["console_errors"] = errs
            out["failed_requests"] = [
                f for f in fails if "/reject" not in f or "401" not in f
            ]
            open(f"{EV}/console/qa_e3.log", "w").write(
                "\n".join(errs) + "\n---failed---\n" + "\n".join(fails)
            )
            json.dump(out, open(f"{EV}/qa_e3_reject.json", "w"), indent=2)
            print("A1 QA-E3 HEADED PASS", flush=True)
        finally:
            try:
                ctx.close()
            except Exception:
                pass
            try:
                b.close()
            except Exception:
                pass


main()
