#!/usr/bin/env node
/*
 * Runs all repo gates as a shrink-only ratchet against
 * tools/gate_baseline.json (RELEASE.1).
 *
 * Each gate script supports `--json` and prints findings as
 * [{gate, file, line, text}]. A finding's stable key is
 * gate + file + hash(normalized text) — line numbers are excluded so
 * refactors do not churn the baseline. The gate fails ONLY on
 * findings that are not in the baseline; resolved findings are
 * reported informationally (shrink the baseline with
 * --update-baseline when you fix one).
 *
 *   node tools/gate_all.js                 # verify (CI / npm run gate)
 *   node tools/gate_all.js --update-baseline   # rewrite the baseline
 */
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { spawnSync } = require('child_process');

const toolsDir = __dirname;
const baselinePath = path.join(toolsDir, 'gate_baseline.json');
const updateBaseline = process.argv.includes('--update-baseline');

const GATE_SCRIPTS = [
  'gate_no_literals.js',
  'gate_no_status_switch.js',
  'gate_no_code_arrays.js',
  'gate_proxy_config.js',
  'gate_staging_config.js',
  'gate_image_pipeline.js',
  'gate_observability.js',
  'gate_storage_review.js',
  'gate_marketing_site.js',
];

function normalize(text) {
  return String(text || '')
    .replace(/\s+/g, ' ')
    .trim();
}

function findingKey(finding) {
  const hash = crypto
    .createHash('sha256')
    .update(normalize(finding.text))
    .digest('hex')
    .slice(0, 16);
  return `${finding.gate}|${finding.file}|${hash}`;
}

function runGate(script) {
  const result = spawnSync(process.execPath, [path.join(toolsDir, script), '--json'], {
    encoding: 'utf8',
  });
  if (result.error) {
    throw result.error;
  }
  const stdout = (result.stdout || '').trim();
  try {
    return JSON.parse(stdout || '[]');
  } catch (error) {
    console.error(`gate ${script} did not emit JSON: ${error.message}`);
    console.error(stdout.slice(0, 2000));
    process.exit(1);
  }
}

let baseline = { findings: [] };
if (fs.existsSync(baselinePath)) {
  baseline = JSON.parse(fs.readFileSync(baselinePath, 'utf8'));
} else if (!updateBaseline) {
  console.error(`Missing ${baselinePath} — run: node tools/gate_all.js --update-baseline`);
  process.exit(1);
}
const baselineKeys = new Set((baseline.findings || []).map((f) => f.key));

const current = [];
for (const script of GATE_SCRIPTS) {
  current.push(...runGate(script));
}

if (updateBaseline) {
  const findings = current
    .map((finding) => ({
      gate: finding.gate,
      file: finding.file,
      hash: findingKey(finding).split('|')[2],
      key: findingKey(finding),
    }))
    .sort((a, b) => a.key.localeCompare(b.key));
  const unique = [...new Map(findings.map((f) => [f.key, f])).values()];
  const doc = {
    _comment:
      'Shrink-only gate baseline (RELEASE.1). Key = gate + file + sha256(normalized text)[0:16]; line numbers excluded. Regenerate ONLY by deliberately accepting current findings: node tools/gate_all.js --update-baseline. Fixing a finding shrinks this file; never add entries to silence new debt. Updating this baseline requires a written justification in the commit/PR description.',
    version: 1,
    findings: unique.sort((a, b) => a.key.localeCompare(b.key)),
  };
  fs.writeFileSync(baselinePath, JSON.stringify(doc, null, 2) + '\n', 'utf8');
  console.log('');
  console.log('=== GATE BASELINE UPDATED ===');
  console.log(`Wrote ${unique.length} baseline findings to tools/gate_baseline.json`);
  console.log('Review the diff carefully before committing.');
  console.log('==============================');
  process.exit(0);
}

const currentKeys = new Set(current.map(findingKey));
const newFindings = current.filter((f) => !baselineKeys.has(findingKey(f)));
const resolvedCount = [...baselineKeys].filter((k) => !currentKeys.has(k)).length;

const byGate = {};
for (const f of current) {
  byGate[f.gate] = (byGate[f.gate] || 0) + 1;
}
console.log(
  `gate ratchet: ${current.length} current finding(s) ` +
    `(${Object.entries(byGate)
      .map(([g, n]) => `${g}: ${n}`)
      .join(', ') || 'none'}), ` +
    `baseline ${baselineKeys.size}, new ${newFindings.length}, resolved ${resolvedCount}.`,
);

if (newFindings.length > 0) {
  console.log('');
  console.log('New gate findings (not in baseline):');
  for (const f of newFindings) {
    console.log(`  ${f.file}:${f.line}  [${f.gate}] ${normalize(f.text)}`);
  }
  console.log('');
  console.log(
    'Fix these, or — only for deliberate pre-existing debt — run ' +
      'node tools/gate_all.js --update-baseline and commit the baseline change.',
  );
  process.exit(1);
}

console.log('gate: PASS (no new findings vs baseline)');
process.exit(0);
