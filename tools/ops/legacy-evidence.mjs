#!/usr/bin/env node
/*
 * M6-10 legacy retirement evidence (manual, evidence-gated).
 *
 * Proves the two evidence conditions from docs/qa/m2-05/LEGACY-RETIREMENT.md §4
 * and docs/enterprise-plan/M2-permissions-console.md §G.8 / M2 rule 8 before
 * ANY legacy endpoint is retired or table dropped:
 *
 *   1. ZERO legacy-endpoint traffic for the window (default 14 days) in the
 *      environment's Prometheus:
 *        sum by (path) (increase(legacy_endpoint_total[<days>d]))
 *   2. ZERO client callers of the legacy paths in the repo (api_client/apps).
 *
 * The drop itself never happens here - see docs/qa/m6-10/LEGACY-DROP-RUNBOOK.md
 * and docs/qa/m6-10/legacy-drop.sql (both manual and gated).
 *
 * Usage:
 *   node tools/ops/legacy-evidence.mjs --prometheus-url http://127.0.0.1:9090
 *   node tools/ops/legacy-evidence.mjs --prometheus-url ... --days 14 --json
 *   node tools/ops/legacy-evidence.mjs --self-test
 *
 * Auth (optional): pass --token-env NAME (default PROMETHEUS_TOKEN) and export
 * the token there. The value is read from the environment only - a token is
 * never accepted on the command line and never printed.
 *
 * Exit codes: 0 = PASS (zero traffic AND zero callers), 1 = FAIL, 2 = usage or
 * network error. --self-test exits 0 when every fixture expectation holds.
 */
import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

/** Path templates emitted by LegacyEndpointMetricsFilter (M2-05 §1). */
export const EXPECTED_LEGACY_PATHS = [
  '/workshop/legacy/jobs',
  '/workshop/legacy/jobs/{id}/assignments',
  '/workshop/legacy/jobs/counts',
];

/** Matches the legacy bridge references a client could call. */
export const CLIENT_CALLER_PATTERN = /legacy\/jobs|workshop\/legacy|workshopJobs/;

/** The single non-caller reference: the dead getter declaration (M2-05 §5). */
const GETTER_DECLARATION = /String\s+get\s+workshopJobs\b/;

const USAGE = `usage: node tools/ops/legacy-evidence.mjs --prometheus-url URL [options]

  --prometheus-url URL   Prometheus base URL (or PROMETHEUS_URL)
  --days N               evidence window in days (default 14)
  --client-dir DIR       client source root to grep (default: client)
  --token-env NAME       env var holding an optional bearer token
                         (default PROMETHEUS_TOKEN; never a literal)
  --json                 machine-readable output
  --self-test            run fixture checks only, no network
  --help                 this text`;

function parseArgs(argv) {
  const opts = {
    prometheusUrl: process.env.PROMETHEUS_URL || '',
    days: 14,
    clientDir: 'client',
    tokenEnv: 'PROMETHEUS_TOKEN',
    json: false,
    selfTest: false,
    help: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--prometheus-url') opts.prometheusUrl = argv[++i] || '';
    else if (arg === '--days') opts.days = Number(argv[++i]);
    else if (arg === '--client-dir') opts.clientDir = argv[++i] || 'client';
    else if (arg === '--token-env') opts.tokenEnv = argv[++i] || 'PROMETHEUS_TOKEN';
    else if (arg === '--json') opts.json = true;
    else if (arg === '--self-test') opts.selfTest = true;
    else if (arg === '--help' || arg === '-h') opts.help = true;
    else throw new Error(`unknown argument: ${arg}`);
  }
  if (!opts.selfTest && !opts.help) {
    if (!opts.prometheusUrl) throw new Error('--prometheus-url is required (or set PROMETHEUS_URL)');
    if (!Number.isFinite(opts.days) || opts.days <= 0) throw new Error('--days must be a positive number');
  }
  return opts;
}

/** Instant-query result: one row per legacy path with its calls over the window. */
export function callsByPath(instant) {
  const calls = new Map();
  for (const series of instant?.data?.result ?? []) {
    const name = series.metric?.path ?? '';
    calls.set(name, Number(series.value?.[1] ?? 0));
  }
  return calls;
}

/**
 * Range-query result (increase over 1d at a 1d step) -> last timestamp each
 * path actually saw traffic. Counter resets are handled by increase().
 */
export function lastSeenByPath(range) {
  const lastSeen = new Map();
  for (const series of range?.data?.result ?? []) {
    const name = series.metric?.path ?? '';
    for (const [ts, value] of series.values ?? []) {
      if (Number(value) > 0) {
        lastSeen.set(name, Math.max(lastSeen.get(name) ?? 0, Number(ts)));
      }
    }
  }
  return lastSeen;
}

/** Verdict table: every expected path is always listed, even without a series. */
export function trafficRows(instant, range, expectedPaths = EXPECTED_LEGACY_PATHS) {
  const calls = callsByPath(instant);
  const lastSeen = lastSeenByPath(range);
  const names = [...new Set([...expectedPaths, ...calls.keys(), ...lastSeen.keys()])].sort();
  return names.map((name) => {
    const count = calls.get(name) ?? 0;
    const seen = lastSeen.get(name);
    return {
      path: name,
      calls: count,
      lastSeen: seen ? new Date(seen * 1000).toISOString() : 'never',
      verdict: count === 0 ? 'PASS' : 'FAIL',
    };
  });
}

/** Classify one grep hit: only the dead getter declaration is not a caller. */
export function classifyClientHit(lineText) {
  const text = lineText.trim();
  if (text.startsWith('//') || text.startsWith('/*') || text.startsWith('*')) return 'comment';
  return GETTER_DECLARATION.test(text) ? 'declaration' : 'caller';
}

const SKIP_DIRS = new Set(['build', '.dart_tool', '.git', 'failures', 'node_modules']);

/** Recursively grep .dart files under root for legacy bridge references. */
export function scanClientCallers(root) {
  const hits = [];
  const walk = (dir) => {
    let entries;
    try {
      entries = readdirSync(dir, { withFileTypes: true });
    } catch {
      return;
    }
    for (const entry of entries) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) {
        if (!SKIP_DIRS.has(entry.name)) walk(full);
      } else if (entry.isFile() && entry.name.endsWith('.dart')) {
        const lines = readFileSync(full, 'utf8').split(/\r?\n/);
        lines.forEach((text, index) => {
          if (CLIENT_CALLER_PATTERN.test(text)) {
            hits.push({
              file: path.relative(root, full).split(path.sep).join('/'),
              line: index + 1,
              text: text.trim(),
              kind: classifyClientHit(text),
            });
          }
        });
      }
    }
  };
  walk(root);
  return hits;
}

export function overallVerdict(rows, callerHits) {
  const trafficPass = rows.every((row) => row.verdict === 'PASS');
  const callersPass = callerHits.filter((hit) => hit.kind === 'caller').length === 0;
  return trafficPass && callersPass ? 'PASS' : 'FAIL';
}

function header(text) {
  const line = '='.repeat(Math.max(8, text.length));
  return `${line}\n${text}\n${line}`;
}

function renderTable(rows) {
  const head = ['path', 'calls', 'last seen', 'verdict'];
  const data = rows.map((r) => [r.path, String(r.calls), r.lastSeen, r.verdict]);
  const widths = head.map((h, i) => Math.max(h.length, ...data.map((d) => d[i].length)));
  const fmt = (cells) => cells.map((c, i) => c.padEnd(widths[i])).join('  ');
  return [fmt(head), widths.map((w) => '-'.repeat(w)).join('  '), ...data.map(fmt)].join('\n');
}

async function prometheusGet(baseUrl, apiPath, params, token) {
  const url = new URL(apiPath, baseUrl.endsWith('/') ? baseUrl : `${baseUrl}/`);
  for (const [key, value] of Object.entries(params)) url.searchParams.set(key, value);
  const headers = { accept: 'application/json' };
  if (token) headers.authorization = `Bearer ${token}`;
  const response = await fetch(url, { headers });
  if (!response.ok) {
    throw new Error(`Prometheus ${apiPath} answered HTTP ${response.status}`);
  }
  const body = await response.json();
  if (body.status !== 'success') {
    throw new Error(`Prometheus ${apiPath} returned status=${body.status}`);
  }
  return body;
}

async function collectEvidence(opts) {
  const token = process.env[opts.tokenEnv] || '';
  const window = `${opts.days}d`;
  const [instant, range] = await Promise.all([
    prometheusGet(opts.prometheusUrl, '/api/v1/query', {
      query: `sum by (path) (increase(legacy_endpoint_total[${window}]))`,
    }, token),
    prometheusGet(opts.prometheusUrl, '/api/v1/query_range', {
      query: 'sum by (path) (increase(legacy_endpoint_total[1d]))',
      start: String(Math.floor(Date.now() / 1000) - opts.days * 86400),
      end: String(Math.floor(Date.now() / 1000)),
      step: '86400',
    }, token),
  ]);
  const rows = trafficRows(instant, range);
  const callerHits = scanClientCallers(opts.clientDir);
  return { rows, callerHits, verdict: overallVerdict(rows, callerHits) };
}

/* ------------------------------------------------------------------ */
/* Self-test: fixture-only, no network, no repo state.                 */
/* ------------------------------------------------------------------ */

const FIXTURES = {
  zeroTraffic: {
    instant: { data: { result: [] } },
    range: { data: { result: [] } },
  },
  nonZeroTraffic: {
    instant: {
      data: {
        result: [{ metric: { path: '/workshop/legacy/jobs' }, value: [1700000000, '3'] }],
      },
    },
    range: {
      data: {
        result: [
          {
            metric: { path: '/workshop/legacy/jobs' },
            values: [
              [1699833600, '0'],
              [1699920000, '3'],
              [1700006400, '0'],
            ],
          },
        ],
      },
    },
  },
};

export function selfTest() {
  const checks = [];
  const check = (name, condition) => checks.push({ name, ok: Boolean(condition) });

  const zero = trafficRows(FIXTURES.zeroTraffic.instant, FIXTURES.zeroTraffic.range);
  check('zero traffic lists every expected path', zero.length === EXPECTED_LEGACY_PATHS.length);
  check('zero traffic -> all PASS', zero.every((r) => r.verdict === 'PASS'));
  check('zero traffic -> 0 calls, never seen', zero.every((r) => r.calls === 0 && r.lastSeen === 'never'));
  check('zero traffic -> overall PASS', overallVerdict(zero, []) === 'PASS');

  const busy = trafficRows(FIXTURES.nonZeroTraffic.instant, FIXTURES.nonZeroTraffic.range);
  const busyRow = busy.find((r) => r.path === '/workshop/legacy/jobs');
  check('nonzero traffic -> that path FAIL', busyRow?.verdict === 'FAIL');
  check('nonzero traffic -> calls counted', busyRow?.calls === 3);
  check(
    'nonzero traffic -> last seen from the 1d buckets',
    busyRow?.lastSeen === new Date(1699920000 * 1000).toISOString(),
  );
  check('nonzero traffic -> overall FAIL', overallVerdict(busy, []) === 'FAIL');

  check(
    'getter declaration is not a caller',
    classifyClientHit("  String get workshopJobs => '$_root/workshop/legacy/jobs';") === 'declaration',
  );
  check('getter usage is a caller', classifyClientHit('  client.workshopJobs,') === 'caller');
  check(
    'path literal is a caller',
    classifyClientHit("  static const legacy = '/api/v1/workshop/legacy/jobs';") === 'caller',
  );
  check(
    'comment mention is not a caller',
    classifyClientHit('/// TODO(phase6): backend `/workshop/legacy/jobs` has no clean equivalent;') === 'comment',
  );

  const declarationOnly = [
    { file: 'api_endpoints.dart', line: 175, kind: 'declaration' },
  ];
  check('declaration-only -> overall PASS', overallVerdict(zero, declarationOnly) === 'PASS');
  const withCaller = [...declarationOnly, { file: 'jobs_screen.dart', line: 42, kind: 'caller' }];
  check('one caller -> overall FAIL', overallVerdict(zero, withCaller) === 'FAIL');

  return checks;
}

function runSelfTest() {
  const checks = selfTest();
  for (const check of checks) {
    console.log(`${check.ok ? 'PASS' : 'FAIL'}  ${check.name}`);
  }
  const failed = checks.filter((c) => !c.ok).length;
  console.log(failed === 0
    ? `\nself-test: PASS (${checks.length}/${checks.length} fixture checks)`
    : `\nself-test: FAIL (${failed}/${checks.length} fixture checks failed)`);
  return failed === 0 ? 0 : 1;
}

async function runEvidence(opts) {
  const { rows, callerHits, verdict } = await collectEvidence(opts);
  const callers = callerHits.filter((hit) => hit.kind === 'caller');
  const declarations = callerHits.filter((hit) => hit.kind === 'declaration');
  const comments = callerHits.filter((hit) => hit.kind === 'comment');

  if (opts.json) {
    console.log(JSON.stringify({
      days: opts.days,
      prometheus: opts.prometheusUrl,
      traffic: rows,
      clientHits: callerHits,
      callers: callers.length,
      verdict,
    }, null, 2));
    return verdict === 'PASS' ? 0 : 1;
  }

  console.log(header(`M6-10 legacy evidence - last ${opts.days} days`));
  console.log(`Prometheus: ${opts.prometheusUrl}\n`);
  console.log('Traffic (legacy_endpoint_total, every environment must be zero):');
  console.log(renderTable(rows));
  console.log('\nClient callers (repo grep):');
  if (callerHits.length === 0) {
    console.log('  none');
  } else {
    for (const hit of callerHits) {
      console.log(`  [${hit.kind}] ${hit.file}:${hit.line}  ${hit.text}`);
    }
  }
  console.log(`\n  callers: ${callers.length}  (dead declarations: ${declarations.length}, comments: ${comments.length})`);
  console.log(`\nVERDICT: ${verdict}${verdict === 'PASS'
    ? ' - evidence window complete; attach this output to the runbook record'
    : ' - do NOT flip the 410 flag and do NOT drop anything'}`);
  return verdict === 'PASS' ? 0 : 1;
}

async function main() {
  let opts;
  try {
    opts = parseArgs(process.argv.slice(2));
  } catch (error) {
    console.error(`error: ${error.message}\n\n${USAGE}`);
    return 2;
  }
  if (opts.help) {
    console.log(USAGE);
    return 0;
  }
  if (opts.selfTest) return runSelfTest();
  try {
    return await runEvidence(opts);
  } catch (error) {
    console.error(`error: ${error.message}`);
    return 2;
  }
}

// Only run when executed directly (so tests can import the pure functions).
const isMain = process.argv[1]
  && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;
if (isMain) {
  main().then((code) => process.exit(code));
}
