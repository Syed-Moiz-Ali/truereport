import { expect, test } from '@playwright/test';

/**
 * FULLTEST S7 (shell half): the three product apps boot their Flutter web
 * shell in a real browser with no page errors. Deep UI assertions are
 * excluded: the apps render to canvas, so Playwright would need a Flutter
 * semantics bridge to press real controls (documented in E2E.md).
 */
const APP_URLS = [
  ['platform_admin', process.env.PLATFORM_WEB_URL ?? 'http://127.0.0.1:8143'],
  ['workshop_admin', process.env.WORKSHOP_WEB_URL ?? 'http://127.0.0.1:8144'],
  ['technician', process.env.TECHNICIAN_WEB_URL ?? 'http://127.0.0.1:8145'],
] as const;

for (const [name, url] of APP_URLS) {
  test(`${name} shell loads without page errors`, async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', (error) => errors.push(error.message));

    const response = await page.goto(url, { waitUntil: 'networkidle' });
    expect(response?.status(), `${url} responds`).toBe(200);

    // Flutter web bootstraps through flutter_bootstrap.js / main.dart.js.
    const html = await page.content();
    expect(html).toMatch(/flutter|dart/i);

    expect(errors, `page errors while booting ${name}`).toEqual([]);
  });
}
