"""Headed check: video cards open the dialog and the video actually plays."""

from playwright.sync_api import sync_playwright

TOKEN = "TeM9Vqh9ubcVjqC-pJtyVKPAdhi4Jrd7VL8TwlaOc4M"
PUB = f"http://127.0.0.1:8090/r/{TOKEN}"
errs, fails = [], []
with sync_playwright() as p:
    b = p.chromium.launch(headless=False)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    pg.on("console", lambda m: errs.append(m.text[:160]) if m.type == "error" else None)
    pg.on("pageerror", lambda e: errs.append(str(e)[:160]))
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.request.method} {r.url[:120]}")
            if r.status >= 400
            else None
        ),
    )
    pg.goto(PUB, wait_until="networkidle", timeout=60000)
    pg.wait_for_timeout(2500)
    n = pg.locator(".videos-grid .video-card").count()
    print("video cards:", n, flush=True)
    assert n > 0
    pg.locator(".videos-grid .video-card").first.scroll_into_view_if_needed(
        timeout=10000
    )
    pg.wait_for_timeout(1000)
    pg.locator(".videos-grid .video-card").first.click(timeout=10000)
    pg.wait_for_timeout(2500)
    opened = pg.evaluate(
        "() => document.getElementById('part-detail-dialog')?.open === true"
    )
    vsrc = pg.evaluate(
        "() => document.getElementById('dialog-part-video')?.currentSrc || ''"
    )
    print("dialog open:", opened, "| video src:", vsrc[:100], flush=True)
    assert opened and "/video/" in vsrc, "video dialog did not open with video"
    pg.wait_for_timeout(3000)
    state = pg.evaluate("""() => {
      const v = document.getElementById('dialog-part-video');
      return {ready: v.readyState, paused: v.paused, time: v.currentTime,
              err: v.error ? v.error.code : 0, net: v.networkState};
    }""")
    print("video state:", state, flush=True)
    assert state["ready"] >= 2 and state["err"] == 0, f"video not playable: {state}"
    box_visible = pg.evaluate(
        "() => getComputedStyle(document.getElementById('dialog-video-box')).display !== 'none'"
    )
    print("video box visible:", box_visible, flush=True)
    assert box_visible
    pg.screenshot(
        path="docs/evidence/qa-2026-12-01/public-report/screenshots/video-dialog-playing.png"
    )
    print("errors:", errs, "failed:", fails, flush=True)
    assert not errs and not fails
    b.close()
print("VIDEO PLAYBACK PASS", flush=True)
