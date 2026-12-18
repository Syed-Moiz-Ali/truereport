/*
 * Marketing site checks (M7-05) - no framework, no dependencies:
 *
 *   node --test marketing/test/
 *
 * Covers what a static file can get wrong on its own: balanced HTML,
 * document basics, in-page anchors, local links that resolve, basic
 * accessibility rules, and the pricing page's contract with the public plans
 * endpoint (fetch path + fallback copy). The repo gate
 * (tools/gate_marketing_site.js) covers deploy secrets/trackers and Caddy.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.resolve(__dirname, '..');
const PAGES = fs
  .readdirSync(ROOT)
  .filter((name) => name.endsWith('.html'))
  .sort();

const VOID = new Set([
  'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input',
  'link', 'meta', 'param', 'source', 'track', 'wbr',
]);

function read(name) {
  return fs.readFileSync(path.join(ROOT, name), 'utf8');
}

/** Tiny tag-balance parser: enough for hand-written static pages. */
function assertBalancedTags(html, name) {
  const stack = [];
  const token = /<!--[\s\S]*?-->|<!doctype[^>]*>|<\/([a-zA-Z][a-zA-Z0-9-]*)\s*>|<([a-zA-Z][a-zA-Z0-9-]*)((?:"[^"]*"|'[^']*'|[^'">])*)>/gi;
  let match;
  while ((match = token.exec(html)) !== null) {
    if (match[1]) {
      const closing = match[1].toLowerCase();
      const open = stack.pop();
      assert.equal(open, closing, `${name}: </${closing}> closes <${open}>`);
    } else if (match[2]) {
      const tag = match[2].toLowerCase();
      const selfClosing = /\/\s*$/.test(match[3]);
      if (!VOID.has(tag) && !selfClosing) stack.push(tag);
    }
  }
  assert.deepEqual(stack, [], `${name}: every element is closed`);
}

function localHrefs(html) {
  const refs = [];
  const re = /(?:href|src)="([^"]+)"/g;
  let match;
  while ((match = re.exec(html)) !== null) {
    const value = match[1];
    if (/^(https?:|mailto:|tel:|data:|#)/i.test(value)) continue;
    refs.push(value.split('?')[0].split('#')[0]);
  }
  return refs;
}

test('every page is well-formed and accessible at the basics', () => {
  assert.ok(PAGES.length >= 4, `expected the full page set, found ${PAGES.join(', ')}`);
  for (const name of PAGES) {
    const html = read(name);
    assert.match(html, /^<!doctype html>/i, `${name}: doctype`);
    assert.match(html, /<html lang="en" dir="ltr">/, `${name}: language and direction`);
    assert.match(html, /<meta charset="utf-8">/, `${name}: charset`);
    assert.match(html, /<meta name="viewport" content="width=device-width, initial-scale=1">/,
      `${name}: viewport`);
    assert.match(html, /<title>[^<]+<\/title>/, `${name}: title`);
    assert.match(html, /<meta name="description" content="[^"]+">/, `${name}: description`);
    assert.equal((html.match(/<h1[\s>]/g) || []).length, 1, `${name}: exactly one h1`);
    assert.match(html, /<main id="main">/, `${name}: main landmark with the skip target`);
    assert.match(html, /class="skip-link" href="#main"/, `${name}: skip link`);
    assert.match(html, /<header class="site-header">/, `${name}: header landmark`);
    assert.match(html, /<nav class="site-nav" aria-label="Primary">/, `${name}: labelled nav`);
    assert.match(html, /<footer class="site-footer">/, `${name}: footer landmark`);
    for (const img of html.match(/<img\b[^>]*>/g) || []) {
      assert.match(img, /\balt="/, `${name}: every image has alt text (${img})`);
    }
    assert.doesNotMatch(html, /\son[a-z]+\s*=/i, `${name}: no inline event handlers`);
    assertBalancedTags(html, name);
  }
});

test('local links and in-page anchors resolve', () => {
  for (const name of PAGES) {
    const html = read(name);
    for (const ref of localHrefs(html)) {
      assert.ok(fs.existsSync(path.join(ROOT, ref)), `${name}: ${ref} exists`);
    }
    const ids = new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]));
    for (const anchor of html.matchAll(/href="#([^"]+)"/g)) {
      assert.ok(ids.has(anchor[1]), `${name}: #${anchor[1]} targets an existing id`);
    }
  }
});

test('pricing page is wired to the public plans endpoint with a fallback', () => {
  const html = read('pricing.html');
  const app = read('app.js');
  const config = read('config.js');

  assert.match(html, /data-plans-fallback/, 'fallback container exists');
  assert.match(html, /Pricing is temporarily unavailable/, 'fallback copy exists');
  assert.match(html, /data-plans-retry/, 'retry control exists');
  assert.match(html, /id="plan-template"/, 'plan card template exists');
  assert.match(app, /\/api\/v1\/public\/plans/, 'fetch path matches the server endpoint');
  assert.match(app, /fetch\(plansEndpoint\(\)/, 'pricing is fetched at runtime');
  assert.match(app, /catch \{/, 'fetch failures are handled');
  assert.match(app, /fallback\.hidden = false/, 'fallback is restored on failure');
  assert.match(config, /apexDomain: 'your-domain\.com'/, 'Q97 placeholder apex is documented');
  assert.match(config, /signupUrl:/, 'signup URL is a config constant');
});

test('sign-up CTAs carry a usable absolute URL without JavaScript', () => {
  for (const name of PAGES) {
    const html = read(name);
    for (const anchor of html.match(/<a\b[^>]*data-signup[^>]*>/g) || []) {
      assert.match(anchor, /href="https:\/\/[^"]+"/,
        `${name}: the CTA works before app.js rewrites it (${anchor})`);
    }
  }
});

test('the site is framework-free: no external scripts, styles or images', () => {
  for (const name of PAGES) {
    const html = read(name);
    for (const ref of html.matchAll(/<(?:script|link|img)\b[^>]*(?:src|href)="([^"]+)"/g)) {
      assert.doesNotMatch(ref[1], /^(https?:)?\/\//,
        `${name}: ${ref[1]} is loaded from this site, not a CDN`);
    }
  }
});
