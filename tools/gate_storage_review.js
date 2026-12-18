#!/usr/bin/env node
/*
 * Gate: the M6-12 storage review stays runnable and its baseline honest.
 *
 * The quarterly review is a recurring card: nothing compiles it, so it rots
 * silently unless something pins it. This gate asserts that the sizing tool
 * exists with its fixture self-test and env-only password handling, that at
 * least one baseline JSON parses with the documented shape and no
 * secret-looking keys, and that the runbook and review documents reference
 * the tool and the recurrence.
 *
 * Run from the repo root:
 *   node tools/gate_storage_review.js          # human output
 *   node tools/gate_storage_review.js --json   # findings for gate_all
 */
const fs = require('fs');
const path = require('path');

const repoRoot = path.resolve(__dirname, '..');
const jsonMode = process.argv.includes('--json');
const findings = [];
const GATE = 'storage-review';

const TOOL = 'tools/ops/storage-review.mjs';
const README = 'docs/qa/m6-12/README.md';
const REVIEW = 'docs/qa/m6-12/STORAGE-SIZING-REVIEW.md';
const BASELINE_DIR = 'docs/qa/m6-12';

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

function expectMatch(file, text, re, message) {
  if (text == null) {
    fail(file, 0, `missing file (${message})`);
    return;
  }
  const match = re.exec(text);
  if (!match) {
    fail(file, 0, message);
    return;
  }
  const line = lineOf(text, match.index);
  if (/TODO|FIXME/i.test(match[0])) fail(file, line, `placeholder left in: ${message}`);
}

// --- the sizing tool -------------------------------------------------------
const tool = read(TOOL);
expectMatch(TOOL, tool, /--self-test/, 'tool exposes the fixture self-test');
expectMatch(TOOL, tool, /export function selfTest\(\)/, 'self-test is an exported pure function');
expectMatch(TOOL, tool, /MYSQL_PWD:\s*connection\.password/, 'DB password travels via the child MYSQL_PWD env');
expectMatch(TOOL, tool, /refusing to send a non-SELECT statement/, 'tool refuses non-SELECT statements (read-only)');
expectMatch(TOOL, tool, /information_schema\.TABLES/, 'sizing reads information_schema.TABLES');
expectMatch(TOOL, tool, /storage-baseline-\$\{opts\.date\}\.json/, 'baseline file name is date-stamped');
if (tool && /--password=|['"]-p['"]/.test(tool.replace(/\/\*[\s\S]*?\*\//g, ''))) {
  fail(TOOL, 1, 'password must never be passed on the mysql command line');
}

// --- baseline JSON history --------------------------------------------------
const baselineDir = path.join(repoRoot, BASELINE_DIR);
const baselines = fs.existsSync(baselineDir)
  ? fs.readdirSync(baselineDir).filter((name) => /^storage-baseline-\d{4}-\d{2}-\d{2}\.json$/.test(name)).sort()
  : [];
if (baselines.length === 0) {
  fail(BASELINE_DIR, 0, 'no storage-baseline-YYYY-MM-DD.json baseline committed');
}
const SECRET_KEY = /password|secret|token|credential|api[_-]?key/i;
for (const name of baselines) {
  const rel = `${BASELINE_DIR}/${name}`;
  let doc;
  try {
    doc = JSON.parse(fs.readFileSync(path.join(baselineDir, name), 'utf8'));
  } catch (error) {
    fail(rel, 1, `baseline does not parse: ${error.message}`);
    continue;
  }
  const expectedDate = name.replace(/^storage-baseline-|\.json$/g, '');
  if (doc.date !== expectedDate) fail(rel, 1, `date ${doc.date} does not match the file name`);
  if (typeof doc.schema !== 'string' || doc.schema.length === 0) fail(rel, 1, 'schema is recorded');
  if (!Array.isArray(doc.tables) || doc.tables.length === 0) fail(rel, 1, 'tables array is recorded');
  if (!Array.isArray(doc.modules) || doc.modules.length === 0) fail(rel, 1, 'module grouping is recorded');
  if (!doc.totals || typeof doc.totals.totalBytes !== 'number') fail(rel, 1, 'totals are recorded');
  if (!Array.isArray(doc.flags)) fail(rel, 1, 'threshold flags are recorded (even when empty)');
  for (const table of doc.tables ?? []) {
    if (typeof table.table !== 'string' || typeof table.module !== 'string'
      || typeof table.dataBytes !== 'number' || typeof table.indexBytes !== 'number') {
      fail(rel, 1, 'every table row carries table/module/dataBytes/indexBytes');
      break;
    }
  }
  const secretKeys = [];
  const scanKeys = (value) => {
    if (Array.isArray(value)) value.forEach(scanKeys);
    else if (value && typeof value === 'object') {
      for (const [key, inner] of Object.entries(value)) {
        if (SECRET_KEY.test(key)) secretKeys.push(key);
        scanKeys(inner);
      }
    }
  };
  scanKeys(doc);
  if (secretKeys.length > 0) {
    fail(rel, 1, `baseline carries secret-looking keys (${secretKeys.join(', ')}) - a sizing report must never hold credentials`);
  }
}

// --- runbook + review documents -------------------------------------------
const readme = read(README);
expectMatch(README, readme, /storage-review\.mjs/, 'runbook names the tool');
expectMatch(README, readme, /2027-03-18/, 'runbook records the next quarterly date');
expectMatch(README, readme, /Thresholds|threshold/i, 'runbook documents the off-cycle thresholds');
expectMatch(README, readme, /DB_PASSWORD/, 'runbook lists the connection env names');
expectMatch(README, readme, /Never delete a baseline/, 'runbook protects the baseline history');

const review = read(REVIEW);
expectMatch(REVIEW, review, /storage-review\.mjs/, 'review cites the tool');
expectMatch(REVIEW, review, /## Recurrence/, 'review documents recurrence instructions');
expectMatch(REVIEW, review, /2027-03-18/, 'review records the next review date');
expectMatch(REVIEW, review, /per-job evidence bytes/i, 'review carries the per-job projection');
expectMatch(REVIEW, review, /never purged/i, 'review notes that audit is never purged');
expectMatch(REVIEW, review, /14 daily \+ 4 weekly/, 'review notes the backup retention');

// --- output ----------------------------------------------------------------
if (jsonMode) {
  process.stdout.write(JSON.stringify(findings, null, 2) + '\n');
} else if (findings.length === 0) {
  console.log(`storage-review gate: PASS (${baselines.length} baseline(s), tool self-test wired, runbook and review linked)`);
} else {
  console.log(`storage-review gate: ${findings.length} finding(s)`);
  for (const finding of findings) {
    console.log(`  ${finding.file}:${finding.line}  ${finding.text}`);
  }
}
process.exit(findings.length === 0 ? 0 : 1);
