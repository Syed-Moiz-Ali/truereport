#!/usr/bin/env node
/*
 * Gate: the staging environment (M6-03) stays isolated, safe and documented.
 *
 * Docker is not available in this repo's dev environment, so
 * `docker compose config` cannot run here. This gate asserts the pieces that
 * matter by reading the files: the staging overlay is its own Compose project
 * with its own volumes and database, mail is captured by Mailpit (never
 * relayed), the seed toggle is env-only with a staging-only password, the
 * production domains/ports/secrets are never reused, and the runbook covers
 * bring-up, migrate, seed, smoke, data refresh, promotion and teardown.
 *
 * Run from the repo root:
 *   node tools/gate_staging_config.js          # human output
 *   node tools/gate_staging_config.js --json   # findings for gate_all
 */
const fs = require('fs');
const path = require('path');

const repoRoot = path.resolve(__dirname, '..');
const jsonMode = process.argv.includes('--json');
const findings = [];
const GATE = 'staging-config';

function read(rel) {
  const full = path.join(repoRoot, rel);
  return fs.existsSync(full) ? fs.readFileSync(full, 'utf8') : null;
}

function lineOf(text, index) {
  return text.slice(0, Math.max(0, index)).split('\n').length;
}

// A service block of the compose file: from its header line until the next
// non-empty line indented less than 4 spaces (services are at 2).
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

function expectAbsent(file, text, re, message) {
  if (text == null) return;
  const match = re.exec(text);
  if (match) {
    fail(file, lineOf(text, match.index), message);
  }
}

function wholeFile(file, text) {
  return text == null ? null : { text, startLine: 1 };
}

// A secret-ish name may appear only as an env reference or an empty value -
// never as a literal secret in a committed file (M6-03 has no secrets).
function assertNoSecretValues(file, text) {
  if (text == null) return;
  text.split(/\r?\n/).forEach((line, index) => {
    const match = /^\s*([A-Z0-9_]*(?:PASSWORD|SECRET|KEY)[A-Z0-9_]*)\s*[:=]?\s*(.*)$/.exec(line);
    if (!match) return;
    const value = match[2].trim();
    if (value === '' || value === '""' || value.startsWith('${')) return;
    fail(file, index + 1, `${match[1]} must reference an env name, never a literal value`);
  });
}

// --- deploy/docker-compose.staging.yml --------------------------------------
const COMPOSE = 'deploy/docker-compose.staging.yml';
const compose = read(COMPOSE);
const composeAll = wholeFile(COMPOSE, compose);
expectMatch(COMPOSE, composeAll, /^name:\s*truereport-staging$/m, 'staging is its own Compose project');
expectMatch(COMPOSE, composeAll, /^  mysql-data:\r?\n\s{4}name: truereport-staging-mysql-data$/m, 'staging DB volume has its own name');
expectMatch(COMPOSE, composeAll, /^  truereport-storage:\r?\n\s{4}name: truereport-staging-storage$/m, 'staging evidence volume has its own name');

const mailpit = block(compose, 'mailpit');
expectMatch(COMPOSE, mailpit, /image:\s*axllent\/mailpit:v\d+\.\d+/, 'mail capture service pins an image');
expectMatch(COMPOSE, mailpit, /\$\{MAILPIT_UI_BIND:-127\.0\.0\.1\}:\$\{MAILPIT_UI_PORT[^}]*\}:8025/, 'mail UI is bound to loopback');

const db = block(compose, 'db');
expectMatch(COMPOSE, db, /MYSQL_DATABASE:\s*\$\{DB_NAME:-truereport_staging\}/, 'staging database name is separate');
expectMatch(COMPOSE, db, /"127\.0\.0\.1:\$\{DB_HOST_PORT[^}]*\}:3306"/, 'database port is loopback-only');

const api = block(compose, 'api');
expectMatch(COMPOSE, api, /image:\s*\$\{TRUEREPORT_API_IMAGE:-truereport-api:staging\}/, 'staging image tag is separate (M6-04 hook)');
expectMatch(COMPOSE, api, /SPRING_PROFILES_ACTIVE:\s*\$\{STAGING_SPRING_PROFILES:-dev\}/, 'staging profile list is env-driven');
expectMatch(COMPOSE, api, /DEV_SEED_ENABLED:\s*\$\{STAGING_DEV_SEED_ENABLED:-false\}/, 'seed toggle is an env name');
expectMatch(COMPOSE, api, /DEV_SEED_PASSWORD:\s*\$\{STAGING_DEV_SEED_PASSWORD:-\}/, 'seed password is a staging-only env name');
expectMatch(COMPOSE, api, /JWT_ACCESS_TTL:/, 'production token lifetime is pinned');
expectMatch(COMPOSE, api, /SPRING_SERVLET_MULTIPART_MAX_FILE_SIZE:/, 'evidence file cap matches production');
expectMatch(COMPOSE, api, /SPRING_SERVLET_MULTIPART_MAX_REQUEST_SIZE:/, 'evidence request cap matches production');
expectMatch(COMPOSE, api, /DB_URL:[^\n]*\/\$\{DB_NAME/, 'API uses the staging database');
expectMatch(COMPOSE, api, /mailpit:[\s\S]*?condition:\s*service_started/, 'API waits for the mail capture service');
expectMatch(COMPOSE, api, /SMTP_HOST:\s*mailpit/, 'mail goes to the capture service');
expectMatch(COMPOSE, api, /SMTP_AUTH:\s*"?false"?/, 'capture SMTP does not authenticate');
expectMatch(COMPOSE, api, /SMTP_STARTTLS:\s*"?false"?/, 'capture SMTP does not use STARTTLS');
expectAbsent(COMPOSE, compose, /your-domain\.com/, 'no domain literal in the overlay (env names only)');
expectAbsent(COMPOSE, compose, /https?:\/\//, 'no URL literal in the overlay (env names only)');
expectAbsent(COMPOSE, compose, /0\.0\.0\.0/, 'nothing binds all interfaces in staging');
assertNoSecretValues(COMPOSE, compose);

// --- deploy/staging.env.example --------------------------------------------
const ENV = 'deploy/staging.env.example';
const env = read(ENV);
const envAll = wholeFile(ENV, env);
for (const [name, re] of [
  ['COMPOSE_PROJECT_NAME', /^COMPOSE_PROJECT_NAME=truereport-staging$/m],
  ['APEX_DOMAIN', /^APEX_DOMAIN=staging\.your-domain\.com$/m],
  ['PUBLIC_BASE_URL', /^PUBLIC_BASE_URL=https:\/\/api\.staging\.your-domain\.com$/m],
  ['CORS_ALLOWED_ORIGINS', /^CORS_ALLOWED_ORIGINS=https:\/\/admin\.staging\.your-domain\.com$/m],
  ['API_BIND', /^API_BIND=127\.0\.0\.1$/m],
  ['API_PORT', /^API_PORT=18080$/m],
  ['HTTP_PORT', /^HTTP_PORT=8080$/m],
  ['HTTPS_PORT', /^HTTPS_PORT=8443$/m],
  ['TRUSTED_PROXY_HOPS', /^TRUSTED_PROXY_HOPS=1$/m],
  ['TLS_DIR', /^TLS_DIR=\.\/proxy\/certs-staging$/m],
  ['DB_NAME', /^DB_NAME=truereport_staging$/m],
  ['DB_USER', /^DB_USER=truereport_staging$/m],
  ['DB_HOST_PORT', /^DB_HOST_PORT=13306$/m],
  ['STAGING_SPRING_PROFILES', /^STAGING_SPRING_PROFILES=dev$/m],
  ['STAGING_DEV_SEED_ENABLED', /^STAGING_DEV_SEED_ENABLED=false$/m],
  ['TRUEREPORT_API_IMAGE', /^TRUEREPORT_API_IMAGE=truereport-api:staging$/m],
  ['MAILPIT_UI_BIND', /^MAILPIT_UI_BIND=127\.0\.0\.1$/m],
  ['MAILPIT_UI_PORT', /^MAILPIT_UI_PORT=18025$/m],
  ['BACKUP_DIR', /^BACKUP_DIR=\/var\/backups\/truereport-staging$/m],
  ['BACKUP_TARGET', /^BACKUP_TARGET=$/m],
]) {
  expectMatch(ENV, envAll, re, `${name} is documented with a staging value`);
}
expectAbsent(ENV, env, /^APEX_DOMAIN=(?!staging\.)[^\r\n]+/m, 'never the production apex');
expectAbsent(ENV, env, /^PUBLIC_BASE_URL=(?!https:\/\/api\.staging\.)[^\r\n]+/m, 'never the production API origin');
expectAbsent(ENV, env, /0\.0\.0\.0/, 'nothing binds all interfaces in staging');
for (const name of [
  'DB_PASSWORD',
  'DB_ROOT_PASSWORD',
  'JWT_SECRET',
  'APP_ENCRYPTION_KEY',
  'DELIVERY_WEBHOOK_SECRET',
  'STAGING_DEV_SEED_PASSWORD',
  'BACKUP_ENCRYPTION_KEY',
  'MYSQL_PASSWORD',
]) {
  expectMatch(ENV, envAll, new RegExp(`^${name}=$`, 'm'), `${name} is a name with no committed value`);
}
assertNoSecretValues(ENV, env);

// --- deploy/STAGING.md runbook ----------------------------------------------
const RUNBOOK = 'deploy/STAGING.md';
const runbook = read(RUNBOOK);
const runbookAll = wholeFile(RUNBOOK, runbook);
expectMatch(RUNBOOK, runbookAll, /--env-file staging\.env/, 'the staging env file is always passed');
expectMatch(RUNBOOK, runbookAll, /-f docker-compose\.yml -f docker-compose\.staging\.yml/, 'both compose files are always passed');
expectMatch(RUNBOOK, runbookAll, /--profile edge/, 'the edge proxy profile is part of bring-up');
expectMatch(RUNBOOK, runbookAll, /[Mm]ailpit/, 'mail capture is documented');
expectMatch(RUNBOOK, runbookAll, /Flyway/, 'migrations are documented');
expectMatch(RUNBOOK, runbookAll, /## 4\. Bring-up/, 'bring-up section');
expectMatch(RUNBOOK, runbookAll, /## 5\. Migrate/, 'migrate section');
expectMatch(RUNBOOK, runbookAll, /## 6\. Seed/, 'seed section');
expectMatch(RUNBOOK, runbookAll, /## 7\. Smoke/, 'smoke section');
expectMatch(RUNBOOK, runbookAll, /## 8\. Data refresh policy/, 'data refresh policy section');
expectMatch(RUNBOOK, runbookAll, /## 9\. Promotion to production/, 'promotion section');
expectMatch(RUNBOOK, runbookAll, /## 10\. Teardown/, 'teardown section');
expectMatch(RUNBOOK, runbookAll, /anonymi[sz]e/i, 'production data must be anonymised before staging');
expectMatch(RUNBOOK, runbookAll, /M6-04/, 'the promotion pipeline owner is named');
expectMatch(RUNBOOK, runbookAll, /down -v/, 'teardown of staging volumes is documented');
expectMatch(RUNBOOK, runbookAll, /restore drill/i, 'the restore drill is documented');

// --- wiring ----------------------------------------------------------------
const DEPLOY_README = 'deploy/README.md';
expectMatch(DEPLOY_README, wholeFile(DEPLOY_README, read(DEPLOY_README)), /STAGING\.md/, 'deploy README links the runbook');
expectMatch('tools/gate_all.js', wholeFile('tools/gate_all.js', read('tools/gate_all.js')), /gate_staging_config\.js/, 'gate is wired into gate_all');
expectMatch('package.json', wholeFile('package.json', read('package.json')), /gate:staging/, 'gate has an npm script');
expectMatch('.gitignore', wholeFile('.gitignore', read('.gitignore')), /^deploy\/staging\.env$/m, 'the filled staging env file is gitignored');

// --- output ----------------------------------------------------------------
if (jsonMode) {
  process.stdout.write(JSON.stringify(findings, null, 2) + '\n');
} else if (findings.length === 0) {
  console.log('staging-config gate: PASS (staging isolation, Mailpit capture, seed toggle, env names, runbook)');
} else {
  console.log(`staging-config gate: ${findings.length} finding(s)`);
  for (const finding of findings) {
    console.log(`  ${finding.file}:${finding.line}  ${finding.text}`);
  }
}
process.exit(findings.length === 0 ? 0 : 1);
