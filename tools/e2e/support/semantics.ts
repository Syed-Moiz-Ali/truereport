import { Locator, Page, expect } from '@playwright/test';

/**
 * Locate a control in the Flutter semantics tree.
 *
 * The apps are canvas-rendered, so the only accessible DOM is the semantics
 * tree Flutter exports when `ensureSemantics()` is active (E2E_SEMANTICS).
 * Fallback chain per the brief: role + label, then text, then a bounding-box
 * probe (reported, never silently passing).
 */
export async function semantics(
  page: Page,
  options: { role?: string; label: string | RegExp; timeout?: number },
): Promise<Locator> {
  const timeout = options.timeout ?? 15_000;
  const deadline = Date.now() + timeout;
  const role = options.role;

  while (Date.now() < deadline) {
    if (role) {
      const byRole = page.getByRole(role as never, { name: options.label });
      if (await byRole.count()) {
        return byRole.first();
      }
    }
    const byLabel = page.locator(
      typeof options.label === 'string'
        ? `[aria-label="${options.label}"]`
        : '[aria-label]',
    );
    const labelCount = await byLabel.count();
    for (let index = 0; index < labelCount; index++) {
      const candidate = byLabel.nth(index);
      const aria = (await candidate.getAttribute('aria-label')) ?? '';
      const matches =
        typeof options.label === 'string'
          ? aria.includes(options.label)
          : options.label.test(aria);
      if (matches) {
        return candidate;
      }
    }
    const byText = page.getByText(options.label);
    if (await byText.count()) {
      return byText.first();
    }
    await page.waitForTimeout(250);
  }

  // Bounding-box probe: report what is actually on the semantics layer so a
  // failure names the surface instead of timing out silently.
  const dump = await page
    .locator('[aria-label]')
    .evaluateAll((nodes) =>
      nodes.slice(0, 40).map((n) => n.getAttribute('aria-label')),
    );
  throw new Error(
    `semantics target not found: role=${role ?? '-'} label=${options.label}. ` +
      `On the semantics layer: ${JSON.stringify(dump)}`,
  );
}

/** Tap a semantics target and settle. */
export async function tap(
  page: Page,
  options: { role?: string; label: string | RegExp; timeout?: number },
): Promise<void> {
  const target = await semantics(page, options);
  await target.click({ force: true });
  await page.waitForTimeout(400);
}

/**
 * Type into a semantics text box by its label.
 *
 * Flutter web text fields are not native inputs until they own the focus:
 * the semantics node must be clicked first, then keystrokes arrive through
 * the editing host. `fill` therefore clicks and types.
 */
export async function fill(
  page: Page,
  label: string | RegExp,
  value: string,
): Promise<void> {
  const target = await semantics(page, { role: 'textbox', label });
  // A coordinate click hits the canvas above the semantics node, so Flutter
  // never sees the tap. Dispatch the DOM click on the semantics element
  // itself, then send real key events (Flutter's web input handles
  // keydown/keyup, not inserted text).
  await target.evaluate((element) => (element as HTMLElement).click());
  await page.waitForTimeout(500);
  await page.keyboard.type(value, { delay: 25 });
  await page.waitForTimeout(300);
}

/** The whole semantics layer as label strings (for assertions/diagnostics). */
export async function labels(page: Page): Promise<string[]> {
  return page
    .locator('[aria-label]')
    .evaluateAll((nodes) =>
      nodes.map((n) => (n.getAttribute('aria-label') ?? '').trim()).filter(Boolean),
    );
}

export async function expectLabel(
  page: Page,
  label: string | RegExp,
  timeout = 15_000,
): Promise<void> {
  await expect
    .poll(async () => (await labels(page)).join(' | '), { timeout })
    .toMatch(label);
}
