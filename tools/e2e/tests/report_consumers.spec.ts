import { expect, test } from '@playwright/test';

/**
 * FULLTEST S7 (consumer half): the public report surface renders in a real
 * browser without authentication, unknown tokens are dead ends, and the
 * pre-auth catalogs answer.
 *
 * Valid-token rendering (E17/E22) needs a fresh public link; the dev DB has
 * a single ACTIVE link whose token is only shown once (rotating it would
 * revoke the only live link). Its browser evidence exists in FULLFLOW.1
 * (`docs/qa/demo-2026-12/fullflow/evidence/E17/public_page_localhost.html`
 * + screenshots); re-running it here needs the FT- tenant seed, tracked in
 * E2E.md as the remaining S7 work.
 */
test('unavailable report page renders without auth', async ({ page }) => {
  const response = await page.goto('/report/unavailable');
  expect(response?.status()).toBe(200);
  await expect(page.locator('body')).not.toBeEmpty();
});

test('unknown report token is a dead end', async ({ page }) => {
  const response = await page.goto('/r/unknown-token-fulltest');
  expect(response?.status()).toBe(404);
});

test('unknown report token pdf is a dead end', async ({ request }) => {
  const response = await request.get('/r/unknown-token-fulltest/pdf');
  expect(response.status()).toBe(404);
});

test('pre-auth ui message manifest answers', async ({ request }) => {
  const response = await request.get('/api/v1/i18n/ui-messages/technician/manifest');
  expect(response.status()).toBe(200);
  const body = await response.json();
  expect(body).toBeTruthy();
});

test('pre-auth language list answers', async ({ request }) => {
  const response = await request.get('/api/v1/i18n/languages');
  expect(response.status()).toBe(200);
});

// Liveness is the stable contract. The aggregate /actuator/health also
// reports external indicators (mail, translation provider) and can be DOWN
// while the app serves perfectly (see LOAD.md S11).
for (const probe of ['liveness', 'readiness']) {
  test(`health ${probe} is up`, async ({ request }) => {
    const response = await request.get(`/actuator/health/${probe}`);
    expect(response.status()).toBe(200);
    const body = await response.json();
    expect(body.status).toBe('UP');
  });
}
