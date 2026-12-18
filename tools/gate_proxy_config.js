#!/usr/bin/env node
/*
 * Gate: the edge reverse-proxy config (M6-01) stays deployable and safe.
 *
 * Docker and Caddy are not available in this repo's dev environment, so
 * `docker compose config` / `caddy validate` cannot run here. This gate
 * asserts the pieces that matter by reading the files: the proxy service
 * exists with the wildcard certificate mount, the Caddyfile keeps the
 * HTTP->HTTPS redirect, a >=50MB body limit (decision #10 / M1-08), Host
 * passthrough to the API, security headers and a private actuator - and no
 * certificate material is ever committed.
 *
 * Run from the repo root:
 *   node tools/gate_proxy_config.js          # human output
 *   node tools/gate_proxy_config.js --json   # findings for gate_all
 */
const fs = require('fs');
const path = require('path');

const repoRoot = path.resolve(__dirname, '..');
const jsonMode = process.argv.includes('--json');
const findings = [];
const GATE = 'proxy-config';

function read(rel) {
  const full = path.join(repoRoot, rel);
  return fs.existsSync(full) ? fs.readFileSync(full, 'utf8') : null;
}

function lineOf(text, index) {
  return text.slice(0, Math.max(0, index)).split('\n').length;
}

// A service/volume block of the compose file: from its header line until the
// next non-empty line indented less than 4 spaces (services are at 2).
function block(text, header) {
  if (text == null) return null;
  const lines = text.split(/\r?\n/);
  const start = lines.findIndex((line) => line.trim() === `${header}:`);
  if (start < 0) return null;
  let end = lines.length;
  for (let i = start + 1; i < lines.length; i++) {
    const line = lines[i];
    if (line.trim() === '') continue;
    const indent = line.match(/^ */)[0].length;
    if (indent < 4) {
      end = i;
      break;
    }
  }
  return { text: lines.slice(start, end).join('\n'), startLine: start + 1 };
}

function fail(file, line, message) {
  findings.push({ gate: GATE, file, line, text: message });
}

function expectMatch(file, scoped, re, message) {
  if (scoped == null) {
    fail(file, 0, `missing file or section (${message})`);
    return;
  }
  const match = re.exec(scoped.text);
  if (!match) {
    fail(file, scoped.startLine, message);
    return;
  }
  const line = scoped.startLine + lineOf(scoped.text, match.index) - 1;
  if (/TODO|FIXME|change-me/i.test(match[0])) {
    fail(file, line, `placeholder left in: ${message}`);
  }
}

function wholeFile(file, text) {
  return text == null ? null : { text, startLine: 1 };
}

// go-humanize style sizes (Caddy's parser): MB decimal, MiB binary.
const UNITS = {
  b: 1,
  kb: 1e3,
  mb: 1e6,
  gb: 1e9,
  kib: 1024,
  mib: 1024 ** 2,
  gib: 1024 ** 3,
};

function parseSize(value) {
  const match = /^([0-9]+(?:\.[0-9]+)?)\s*([a-z]+)?$/i.exec(value.trim());
  if (!match) return null;
  const unit = (match[2] || 'b').toLowerCase();
  return UNITS[unit] ? Number(match[1]) * UNITS[unit] : null;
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

// --- deploy/proxy/Caddyfile -------------------------------------------------
const CADDYFILE = 'deploy/proxy/Caddyfile';
const caddy = read(CADDYFILE);
const caddyAll = wholeFile(CADDYFILE, caddy);
expectMatch(CADDYFILE, caddyAll, /\*\.\{\$APEX_DOMAIN\}/, 'wildcard host {tenant}.{apex} is routed');
expectMatch(CADDYFILE, caddyAll, /^\{\$APEX_DOMAIN\}, \*\.\{\$APEX_DOMAIN\} \{/m, 'apex site block present');
expectMatch(CADDYFILE, caddyAll, /http:\/\/\{\$APEX_DOMAIN\}/, 'plain HTTP site block present');
expectMatch(CADDYFILE, caddyAll, /redir https:\/\/\{host\}\{uri\} 308/, 'HTTP->HTTPS redirect');
expectMatch(CADDYFILE, caddyAll, /tls \{\$TLS_CERT_PATH\} \{\$TLS_KEY_PATH\}/, 'wildcard certificate is mounted, not self-managed');
expectMatch(CADDYFILE, caddyAll, /encode[^\n]*gzip/, 'gzip for text responses');
expectMatch(CADDYFILE, caddyAll, /Strict-Transport-Security/, 'HSTS header');
expectMatch(CADDYFILE, caddyAll, /X-Content-Type-Options "nosniff"/, 'nosniff header');
expectMatch(CADDYFILE, caddyAll, /reverse_proxy api:8080/, 'upstream is the API service');
expectMatch(CADDYFILE, caddyAll, /flush_interval -1/, 'streaming/large responses are not buffered');
expectMatch(CADDYFILE, caddyAll, /not path \/actuator\/health/, 'actuator health stays public');
expectMatch(CADDYFILE, caddyAll, /respond @actuatorPrivate 404/, 'non-health actuator (Prometheus) is private');
// M7-05: the marketing site is served on the apex from the mounted dir;
// every other host and path keeps proxying to the API.
expectMatch(CADDYFILE, caddyAll, /@apexMarketing\s*\{[\s\S]*?host \{\$APEX_DOMAIN\}[\s\S]*?\}/, 'marketing handler is apex-only');
expectMatch(CADDYFILE, caddyAll, /handle @apexMarketing \{[\s\S]*?root \* \/srv\/marketing[\s\S]*?file_server[\s\S]*?\}/, 'marketing files are served statically');

// Body limit: at least 50MiB (decision #10 / M1-08), parsed from the config.
const bodyMatch = caddy && /request_body\s*\{[^}]*max_size\s+([^\n}]+)/.exec(caddy);
if (!bodyMatch) {
  fail(CADDYFILE, 0, 'request_body max_size is set');
} else {
  const bytes = parseSize(bodyMatch[1]);
  const line = lineOf(caddy, bodyMatch.index);
  if (bytes == null) {
    fail(CADDYFILE, line, `request_body max_size is not a size: ${bodyMatch[1].trim()}`);
  } else if (bytes < 50 * 1024 * 1024) {
    fail(CADDYFILE, line, `request_body max_size ${bodyMatch[1].trim()} is below 50MiB (decision #10)`);
  }
}

// --- deploy/docker-compose.yml ----------------------------------------------
const COMPOSE = 'deploy/docker-compose.yml';
const compose = read(COMPOSE);
const proxy = block(compose, 'proxy');
expectMatch(COMPOSE, proxy, /image:\s*caddy:\d+\.\d+/, 'proxy service pins a Caddy image');
expectMatch(COMPOSE, proxy, /profiles:\s*\[?\s*"?edge"?/, 'proxy runs under the edge profile');
expectMatch(COMPOSE, proxy, /depends_on:[\s\S]*?api:[\s\S]*?service_healthy/, 'proxy waits for a healthy API');
expectMatch(COMPOSE, proxy, /APEX_DOMAIN:\s*\$\{APEX_DOMAIN:\?/, 'APEX_DOMAIN is required');
expectMatch(COMPOSE, proxy, /TLS_CERT_PATH:/, 'TLS_CERT_PATH is wired');
expectMatch(COMPOSE, proxy, /TLS_KEY_PATH:/, 'TLS_KEY_PATH is wired');
expectMatch(COMPOSE, proxy, /"\$\{HTTP_PORT:-80\}:80"/, 'port 80 is published');
expectMatch(COMPOSE, proxy, /"\$\{HTTPS_PORT:-443\}:443"/, 'port 443 is published');
expectMatch(COMPOSE, proxy, /\.\/proxy\/Caddyfile:\/etc\/caddy\/Caddyfile:ro/, 'Caddyfile is mounted read-only');
expectMatch(COMPOSE, proxy, /\.\.\/marketing:\/srv\/marketing:ro/, 'marketing site is mounted read-only');
expectMatch(COMPOSE, proxy, /:\/etc\/caddy\/certs:ro/, 'certificate directory is mounted read-only');
const api = block(compose, 'api');
expectMatch(COMPOSE, api, /API_BIND/, 'API port binding is configurable for edge deployments');
expectMatch(COMPOSE, api, /TRUSTED_PROXY_HOPS:/, 'proxy hops reach the API (M0-07 XFF)');
expectMatch(COMPOSE, wholeFile(COMPOSE, compose), /^  caddy-data:/m, 'caddy data volume declared');
expectMatch(COMPOSE, wholeFile(COMPOSE, compose), /^  caddy-config:/m, 'caddy config volume declared');

// --- deploy/.env.example ----------------------------------------------------
const ENV = 'deploy/.env.example';
const env = read(ENV);
for (const name of [
  'APEX_DOMAIN',
  'HTTP_PORT',
  'HTTPS_PORT',
  'TLS_DIR',
  'TLS_CERT_PATH',
  'TLS_KEY_PATH',
  'API_BIND',
  'TRUSTED_PROXY_HOPS',
]) {
  expectMatch(ENV, wholeFile(ENV, env), new RegExp(`^${name}=`, 'm'), `${name} is documented (name only)`);
}

// --- no certificate material in the repo ------------------------------------
for (const file of walk(path.join(repoRoot, 'deploy'))) {
  if (/\.(pem|key|crt|cer|p12|pfx)$/i.test(file)) {
    fail(
      path.relative(repoRoot, file).replace(/\\/g, '/'),
      0,
      'certificate material must never be committed (mount it from the host)',
    );
  }
}
const CERTS_IGNORE = 'deploy/proxy/certs/.gitignore';
const certsIgnore = read(CERTS_IGNORE);
expectMatch(CERTS_IGNORE, wholeFile(CERTS_IGNORE, certsIgnore), /^\*$/m, 'cert directory ignores dropped files');
expectMatch(CERTS_IGNORE, wholeFile(CERTS_IGNORE, certsIgnore), /^!\.gitignore$/m, 'cert directory stays tracked');

// --- runbook ---------------------------------------------------------------
const RUNBOOK = 'deploy/REVERSE-PROXY.md';
const runbook = read(RUNBOOK);
expectMatch(RUNBOOK, wholeFile(RUNBOOK, runbook), /DNS-01/, 'DNS-01 issuance is documented');
expectMatch(RUNBOOK, wholeFile(RUNBOOK, runbook), /\| `\*\.your-domain\.com`/, 'wildcard DNS record is documented');
expectMatch(RUNBOOK, wholeFile(RUNBOOK, runbook), /## 6\. Verify/, 'verification steps are documented');
expectMatch(RUNBOOK, wholeFile(RUNBOOK, runbook), /## 7\. Rollback/, 'rollback is documented');
const DEPLOY_README = 'deploy/README.md';
expectMatch(DEPLOY_README, wholeFile(DEPLOY_README, read(DEPLOY_README)), /REVERSE-PROXY\.md/, 'deploy README links the runbook');

// --- output ----------------------------------------------------------------
if (jsonMode) {
  process.stdout.write(JSON.stringify(findings, null, 2) + '\n');
} else if (findings.length === 0) {
  console.log('proxy-config gate: PASS (Caddyfile, compose edge service, env names, cert hygiene, runbook)');
} else {
  console.log(`proxy-config gate: ${findings.length} finding(s)`);
  for (const finding of findings) {
    console.log(`  ${finding.file}:${finding.line}  ${finding.text}`);
  }
}
process.exit(findings.length === 0 ? 0 : 1);
