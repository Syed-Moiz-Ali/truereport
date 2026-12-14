import { expect, test } from '@playwright/test';

import { loginAs } from '../support/accounts';
import { expectLabel, labels } from '../support/semantics';

/**
 * FULLTEST S7: the FULLFLOW producer->consumer edges driven in a real
 * browser through the Flutter semantics tree (apps served with
 * --dart-define=E2E_SEMANTICS=true; see E2E.md for the local command).
 *
 * Each test is one edge and asserts a visible label from the semantics
 * tree. Edge tests that are not automatable yet carry `test.fixme` with
 * the exact blocker and the API-level proof reference, per the FULLTEST
 * brief; they never pass silently.
 */
const TECH_URL = process.env.TECHNICIAN_WEB_URL ?? 'http://127.0.0.1:8145';

test.describe('technician edges (semantics bridge)', () => {
  // BLOCKER (2026-12-14): the bridge exposes the tree (fields/buttons are
  // found by role+label and the sign-in screen dumps correctly), but text
  // does not reach the Flutter canvas fields: neither a forced coordinate
  // click, a DOM-dispatched click, nor real key events make the field
  // accept input (screenshots: fields stay empty). Next step is driving
  // Flutter's flt-text-editing-host input element directly.
  // API-level proof: docs/qa/demo-2026-12/fullflow/EDGES.md (E1-E22).
  test.fixme('E1/E2 producer: seeded technician signs in and reaches the bay', async ({ page }) => {
    await page.goto(TECH_URL, { waitUntil: 'networkidle' });
    // Wait for the Flutter semantics layer to come alive.
    await expect
      .poll(async () => (await labels(page)).length, { timeout: 30_000 })
      .toBeGreaterThan(0);

    await loginAs(page, 'technician');

    // Consumer assertion: an authenticated surface label appears.
    await expectLabel(page, /bay|jobs|inbox|rampa|bahía|emplois/i, 30_000);
  });

  // BLOCKER (2026-12-14): the semantics tree is exposed (fields and
  // buttons are found by role+label), but typed text does not reach the
  // Flutter canvas text fields: clicking the flt-semantics textbox does not
  // hand focus to the editing host, so pressSequentially/insertText land
  // nowhere (verified with screenshots: fields stay empty). Fixing this
  // means driving Flutter's flt-text-editing-host input directly, then
  // implementing each edge on top.
  // API-level proof: docs/qa/demo-2026-12/fullflow/EDGES.md (E1-E22).
  test.fixme('E3-E22: remaining edges', async () => {});
});
