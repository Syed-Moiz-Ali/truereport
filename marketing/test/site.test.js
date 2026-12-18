/*
 * Marketing site checks (M7-05, M7-06, M7-07) - no framework, no dependencies:
 *
 *   node --test marketing/test/
 *
 * Covers what a static file can get wrong on its own: balanced HTML,
 * document basics, in-page anchors, local links that resolve, basic
 * accessibility rules, and the pricing page's contract with the public plans
 * endpoint (fetch path + fallback copy). M7-06 adds the legal pages (they are
 * drafts, carry the banner, and no legal assertion goes unmarked) and the
 * help centre (every article is linked and links back). The repo gate
 * (tools/gate_marketing_site.js) covers deploy secrets/trackers and Caddy.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.resolve(__dirname, '..');

function walk(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name === 'test' || entry.name === 'node_modules') continue;
      walk(full, out);
    } else if (entry.name.endsWith('.html')) {
      out.push(path.relative(ROOT, full).replace(/\\/g, '/'));
    }
  }
  return out;
}

const PAGES = walk(ROOT).sort();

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
  assert.ok(PAGES.length >= 10, `expected the full page set, found ${PAGES.join(', ')}`);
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
    const pageDir = path.dirname(path.join(ROOT, name));
    for (const ref of localHrefs(html)) {
      assert.ok(fs.existsSync(path.resolve(pageDir, ref)), `${name}: ${ref} exists`);
    }
    const ids = new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]));
    for (const anchor of html.matchAll(/href="#([^"]+)"/g)) {
      assert.ok(ids.has(anchor[1]), `${name}: #${anchor[1]} targets an existing id`);
    }
  }
});

test('every footer carries the help, support and legal routes', () => {
  for (const name of PAGES) {
    const html = read(name);
    const footer = /<footer class="site-footer">([\s\S]*?)<\/footer>/.exec(html);
    assert.ok(footer, `${name}: footer exists`);
    const base = name.includes('/') ? '../' : '';
    for (const target of ['help.html', 'support.html', 'terms.html', 'privacy.html', 'dpa.html']) {
      assert.ok(footer[1].includes(`href="${base}${target}"`),
        `${name}: footer links ${target}`);
    }
  }
});

test('legal pages are clearly drafts and no legal assertion is unmarked', () => {
  const LEGAL = ['terms.html', 'privacy.html', 'dpa.html'];
  for (const name of LEGAL) {
    const html = read(name);
    assert.match(html, /class="draft-banner"/, `${name}: draft banner is present`);
    assert.match(html, /DRAFT - founder\/legal review required/i,
      `${name}: the banner says it is a draft needing review`);
    assert.match(html, /not legal advice/i, `${name}: the banner says it is not legal advice`);
    assert.match(html, /<strong>Version:<\/strong> DRAFT/,
      `${name}: the version stamp says DRAFT`);

    const markers = (html.match(/\[FOUNDER-LEGAL\]/g) || []).length;
    assert.ok(markers >= 5, `${name}: has placeholder markers for founder/legal (${markers})`);

    const withoutBanner = html.replace(/<aside class="draft-banner"[\s\S]*?<\/aside>/g, '');
    for (const paragraph of withoutBanner.matchAll(/<p\b[^>]*>([\s\S]*?)<\/p>/g)) {
      const text = paragraph[1];
      if (/\b(shall|governed by)\b/i.test(text)) {
        assert.ok(text.includes('[FOUNDER-LEGAL]'),
          `${name}: legal assertion carries [FOUNDER-LEGAL]: ${text.replace(/<[^>]+>/g, '').slice(0, 120)}`);
      }
    }
  }
});

test('privacy policy describes the real retention classes', () => {
  const html = read('privacy.html');
  for (const term of ['Audit records', 'Backups', '14 daily + 4 weekly', 'Exports']) {
    assert.ok(html.includes(term), `privacy.html covers ${term}`);
  }
});

test('DPA lists the subprocessor categories that exist in the product', () => {
  const html = read('dpa.html');
  for (const term of ['SMTP email', 'Payment gateway', 'LibreTranslate', 'Hosting and infrastructure']) {
    assert.ok(html.includes(term), `dpa.html lists ${term}`);
  }
});

test('help centre links every article and every article links back', () => {
  const articles = PAGES.filter((name) => name.startsWith('help/') && name !== 'help.html');
  assert.ok(articles.length >= 6, `expected the article set, found ${articles.join(', ')}`);
  const index = read('help.html');
  for (const article of articles) {
    assert.ok(index.includes(`href="${article}"`), `help.html links ${article}`);
    const page = read(article);
    assert.ok(page.includes('href="../help.html"'), `${article} links back to the help centre`);
    assert.match(page, /class="article-nav"/, `${article} has article navigation`);
  }
});

test('support page covers channels, response target, escalation, status and disclosure', () => {
  const html = read('support.html');
  assert.match(html, /href="mailto:support@your-domain\.com"/, 'support mailbox is a mailto link');
  assert.match(html, /href="mailto:security@your-domain\.com"/, 'security reports have their own mailbox');
  assert.match(html, /one business day/i, 'the first-response target is published');
  assert.match(html, /not a contractual service level/i, 'the target is labelled as an aspiration');
  assert.match(html, /ESCALATION/, 'the escalation marker is documented');
  assert.match(html, /status\.your-domain\.com/, 'the status page placeholder is documented');
  assert.match(html, /not live yet/i, 'the status page is honestly marked as a placeholder');
  assert.match(html, /Report a security issue/i, 'responsible disclosure is linked from the page');
  assert.match(html, /never a public issue tracker/i, 'security issues are not sent to public trackers');
  assert.match(html, /privacy\.html/, 'data questions point at the privacy policy');
  assert.match(html, /dpa\.html/, 'data questions point at the DPA');
  assert.ok(read('help.html').includes('href="support.html"'), 'the help centre links the support page');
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
