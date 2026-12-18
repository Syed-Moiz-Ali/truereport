#!/usr/bin/env node
/*
 * Gate: the marketing site (M7-05) stays a static, dependency-free, private
 * surface that is actually served.
 *
 * The node test suite (marketing/test/site.test.js) covers HTML balance,
 * links and accessibility basics. This gate covers what must hold at the repo
 * level: no trackers or third-party scripts, no secrets or inline code, the
 * pricing page reading the exact path the server exposes, and the Caddyfile /
 * compose mount serving every marketing asset on the apex without disturbing
 * the wildcard proxy.
 *
 * Run from the repo root:
 *   node tools/gate_marketing_site.js          # human output
 *   node tools/gate_marketing_site.js --json   # findings for gate_all
 */
const fs = require('fs');
const path = require('path');

const repoRoot = path.resolve(__dirname, '..');
const jsonMode = process.argv.includes('--json');
const findings = [];
const GATE = 'marketing-site';

const MARKETING = 'marketing';
const ENDPOINT = '/api/v1/public/plans';
const ENDPOINT_FILE = 'server/src/main/java/com/truereport/billing/api/PublicPlansController.java';
const CADDYFILE = 'deploy/proxy/Caddyfile';
const COMPOSE = 'deploy/docker-compose.yml';
const PROXY_MOUNT = '../marketing:/srv/marketing:ro';

function read(rel) {
  const full = path.join(repoRoot, rel);
  return fs.existsSync(full) ? fs.readFileSync(full, 'utf8') : null;
}

function fail(file, line, message) {
  findings.push({ gate: GATE, file, line, text: message });
}

function lineOf(text, index) {
  return text.slice(0, Math.max(0, index)).split('\n').length;
}

function walk(dir, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, out);
    else out.push(full);
  }
  return out;
}

function rel(full) {
  return path.relative(repoRoot, full).replace(/\\/g, '/');
}

// --- the site exists -------------------------------------------------------
const REQUIRED = [
  'index.html', 'pricing.html', 'about.html', 'contact.html',
  'styles.css', 'app.js', 'config.js', 'favicon.svg', 'README.md',
];
for (const name of REQUIRED) {
  if (!fs.existsSync(path.join(repoRoot, MARKETING, name))) {
    fail(`${MARKETING}/${name}`, 0, 'required marketing file is missing');
  }
}

const siteFiles = walk(path.join(repoRoot, MARKETING)).filter(
  (file) => /\.(html|css|js|svg|md)$/i.test(file),
);

// --- no secrets, no inline code ------------------------------------------
const SECRET_PATTERNS = [
  [/-----BEGIN [A-Z ]+-----/, 'private key material'],
  [/\bAKIA[0-9A-Z]{16}\b/, 'AWS access key'],
  [/\b(?:sk|pk)_(?:live|test)_[A-Za-z0-9]{10,}\b/, 'payment provider key'],
  [/\bBearer\s+[A-Za-z0-9._~+/-]{20,}=*/, 'bearer token'],
  [/\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\./, 'JWT'],
  [/(?:password|secret|api[_-]?key|access[_-]?token)\s*[:=]\s*['"][^'"]{8,}['"]/i, 'credential literal'],
  [/\b[0-9a-f]{40,}\b/i, 'long hex literal (key-like)'],
];
for (const file of siteFiles) {
  if (/[\\/]test[\\/]/.test(file)) continue;
  const text = fs.readFileSync(file, 'utf8');
  for (const [pattern, label] of SECRET_PATTERNS) {
    const match = pattern.exec(text);
    if (match) fail(rel(file), lineOf(text, match.index), `no ${label} on the marketing site`);
  }
  if (file.endsWith('.html')) {
    const inlineScript = /<script(?![^>]*\bsrc=)[^>]*>([\s\S]*?)<\/script>/i.exec(text);
    if (inlineScript && inlineScript[1].trim() !== '') {
      fail(rel(file), lineOf(text, inlineScript.index), 'inline script (use config.js/app.js)');
    }
    const handler = /\son[a-z]+\s*=/i.exec(text);
    if (handler) fail(rel(file), lineOf(text, handler.index), 'inline event handler');
    const style = /\sstyle="/i.exec(text);
    if (style) fail(rel(file), lineOf(text, style.index), 'inline style attribute');
    const jsUrl = /href="javascript:/i.exec(text);
    if (jsUrl) fail(rel(file), lineOf(text, jsUrl.index), 'javascript: URL');
  }
}

// --- no external trackers or third-party resources -----------------------
const TRACKERS =
  /googletagmanager|google-analytics|\bgtag\(|facebook\.net|hotjar|segment\.(?:com|io)|mixpanel|doubleclick|clarity\.ms|plausible\.io|matomo|fullstory|amplitude/i;
for (const file of siteFiles) {
  const text = fs.readFileSync(file, 'utf8');
  if (/[\\/]README\.md$/.test(file)) continue;
  const tracker = TRACKERS.exec(text);
  if (tracker) fail(rel(file), lineOf(text, tracker.index), 'no analytics/tracker snippet');
  for (const tag of text.matchAll(/<(?:script|link|img|iframe)\b[^>]*?(?:src|href)="([^"]+)"/gi)) {
    if (/^(?:https?:)?\/\//.test(tag[1])) {
      fail(rel(file), lineOf(text, tag.index), `third-party resource: ${tag[1]}`);
    }
  }
  if (/<iframe\b/i.test(text)) fail(rel(file), 0, 'no third-party embeds');
}

// --- the pricing page reads the real endpoint ---------------------------
const controller = read(ENDPOINT_FILE);
if (controller == null) {
  fail(ENDPOINT_FILE, 0, 'public plans controller is missing');
} else {
  const mapping = /@RequestMapping\("([^"]+)"\)/.exec(controller);
  if (!mapping || mapping[1] !== ENDPOINT) {
    fail(ENDPOINT_FILE, mapping ? lineOf(controller, mapping.index) : 0,
      `controller mapping must be ${ENDPOINT}`);
  }
}
const app = read(`${MARKETING}/app.js`);
if (app == null || !app.includes(ENDPOINT)) {
  fail(`${MARKETING}/app.js`, 0, `pricing fetch must use ${ENDPOINT}`);
}
const pricing = read(`${MARKETING}/pricing.html`);
for (const marker of ['data-plans', 'data-plans-fallback', 'id="plan-template"', 'Pricing is temporarily unavailable']) {
  if (pricing == null || !pricing.includes(marker)) {
    fail(`${MARKETING}/pricing.html`, 0, `pricing page must keep ${marker}`);
  }
}

// --- Caddy serves the site on the apex ----------------------------------
const caddy = read(CADDYFILE);
if (caddy == null) {
  fail(CADDYFILE, 0, 'Caddyfile is missing');
} else {
  const apexBlock = /@apexMarketing\s*\{([\s\S]*?)\n\s*\}/.exec(caddy);
  if (!apexBlock) {
    fail(CADDYFILE, 0, 'apex marketing matcher @apexMarketing is missing');
  } else {
    if (!/host \{\$APEX_DOMAIN\}/.test(apexBlock[1])) {
      fail(CADDYFILE, lineOf(caddy, apexBlock.index), 'marketing matcher must be apex-only');
    }
    const pathLine = /path ([^\n]+)/.exec(apexBlock[1]);
    const routed = pathLine ? pathLine[1].trim().split(/\s+/) : [];
    for (const entry of fs.readdirSync(path.join(repoRoot, MARKETING), { withFileTypes: true })) {
      if (!entry.isFile() || !/\.(html|css|js|svg)$/.test(entry.name)) continue;
      const wanted = entry.name === 'index.html' ? '/' : `/${entry.name}`;
      if (!routed.includes(wanted)) {
        fail(CADDYFILE, pathLine ? lineOf(caddy, apexBlock.index) : 0,
          `${wanted} is not routed to the marketing site`);
      }
    }
  }
  const root = /root \* \/srv\/marketing/.exec(caddy);
  if (!root) fail(CADDYFILE, 0, 'marketing root /srv/marketing is missing');
  const fileServer = /\bfile_server\b/.exec(caddy);
  if (!fileServer) fail(CADDYFILE, 0, 'marketing files are served by file_server');
}
const compose = read(COMPOSE);
if (compose == null || !compose.includes(PROXY_MOUNT)) {
  fail(COMPOSE, 0, `proxy must mount the site read-only (${PROXY_MOUNT})`);
}

// --- docs: Q97 placeholder is recorded ----------------------------------
const readme = read(`${MARKETING}/README.md`);
if (readme == null) {
  fail(`${MARKETING}/README.md`, 0, 'marketing README is missing');
} else {
  if (!readme.includes('Q97') || !readme.includes('your-domain.com')) {
    fail(`${MARKETING}/README.md`, 0, 'Q97 placeholder domain must be documented');
  }
  if (!readme.includes('/srv/marketing')) {
    fail(`${MARKETING}/README.md`, 0, 'serving path /srv/marketing must be documented');
  }
}

// --- output ------------------------------------------------------------
if (jsonMode) {
  process.stdout.write(JSON.stringify(findings, null, 2) + '\n');
} else if (findings.length === 0) {
  console.log('marketing-site gate: PASS (static, no trackers/secrets, pricing endpoint in sync, Caddy serves the apex)');
} else {
  console.log(`marketing-site gate: ${findings.length} finding(s)`);
  for (const finding of findings) {
    console.log(`  ${finding.file}:${finding.line}  ${finding.text}`);
  }
}
process.exit(findings.length === 0 ? 0 : 1);
