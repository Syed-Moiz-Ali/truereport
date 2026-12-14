import { expect, test } from '@playwright/test';

import { injectSession } from '../support/session';
import { expectLabel, labels, tap } from '../support/semantics';

/**
 * FULLTEST S7: the FULLFLOW edges in a real browser through the Flutter
 * semantics tree (apps served with --dart-define=E2E_SEMANTICS=true; see
 * README.md for the local command).
 *
 * Authentication is injected at the storage layer (injectSession) instead
 * of typing into canvas fields. Every test asserts a visible label from
 * the semantics tree. Edges that still cannot be automated carry
 * `test.fixme` with the exact blocker and the API-level proof reference.
 */
const TECH_URL = process.env.TECHNICIAN_WEB_URL ?? 'http://127.0.0.1:8145';

async function waitForSemantics(page: import('@playwright/test').Page) {
  await expect
    .poll(async () => (await labels(page)).length, { timeout: 30_000 })
    .toBeGreaterThan(0);
}

test.describe('technician edges (semantics bridge)', () => {
  test('E1/E2: injected technician session reaches the bay', async ({ page }) => {
    await injectSession(page, 'technician');
    await page.goto(TECH_URL, { waitUntil: 'networkidle' });
    await waitForSemantics(page);

    // Signed-in shell, asserted by label rather than a screenshot: the bay
    // lists job rows ("<n> of <m>") and names the workshop.
    await expectLabel(page, /\d+ of \d+|workshop|taller|atelier|bay/i, 30_000);
  });

  // OBSERVED BLOCKER (2026-12-14): opening a bay row leaves the semantics
  // tree EMPTY for 30s+ (the destination screen never publishes labels in
  // this dev dataset, or is stuck loading). E1/E2 (signed-in bay) passes.
  // API-level proof: docs/qa/demo-2026-12/fullflow/EDGES.md (E3).
  test.fixme('E3: bay rows open a job', async ({ page }) => {
    await injectSession(page, 'technician');
    await page.goto(TECH_URL, { waitUntil: 'networkidle' });
    await waitForSemantics(page);

    // Open the first bay row (its label carries the vehicle/reference).
    await tap(page, { role: 'button', label: /toyota|yaris|FX4|of \d+/i });
    await expectLabel(page, /item|elemento|élément|section|inspection/i, 30_000);
  });

  // Remaining edges are blocked on the same two capabilities:
  //  - canvas gesture capture (markup/signature) needs CDP pointer events
  //    into a Flutter-rendered canvas;
  //  - seeded FT- job states for workshop approve/publish/public-link legs.
  // API-level proof: docs/qa/demo-2026-12/fullflow/EDGES.md (E1-E22).
  test.fixme('E4-E22: evidence, summary, sign-off, publish, public link, 410, two-admin approval, language switch, sync retry, delivery blocked, audit', async () => {});
});
