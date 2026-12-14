import { defineConfig } from '@playwright/test';

/**
 * FULLTEST S7 harness.
 *
 * The three product apps are Flutter web (canvas-rendered), so UI automation
 * there needs a Flutter semantics bridge; the public report pages are real
 * HTML and are the browser-verifiable consumer surface. Projects below keep
 * each surface explicit instead of pretending one baseURL fits all.
 */
export default defineConfig({
  testDir: './tests',
  timeout: 120_000,
  retries: 0, // FULLTEST: flaky = broken, never retry
  reporter: [['list'], ['json', { outputFile: '../../evidence/fulltest/playwright-results.json' }]],
  use: {
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
  },
  projects: [
    {
      name: 'report-consumers',
      testMatch: /report_consumers\.spec\.ts/,
      use: { baseURL: process.env.API_BASE_URL ?? 'http://127.0.0.1:8080' },
    },
    {
      name: 'app-shells',
      testMatch: /app_shells\.spec\.ts/,
      use: { baseURL: process.env.PLATFORM_WEB_URL ?? 'http://127.0.0.1:8143' },
    },
    {
      name: 'edges',
      testMatch: /edges\.spec\.ts/,
      use: { baseURL: process.env.TECHNICIAN_WEB_URL ?? 'http://127.0.0.1:8145' },
    },
  ],
});
