#!/usr/bin/env node
/*
 * M6-12 storage growth + sizing review (quarterly ops card).
 *
 * Produces a READ-ONLY sizing report of the TrueReport MySQL schema and the
 * evidence storage volume:
 *
 *   - per-table rows + data/index bytes from information_schema.TABLES
 *     (InnoDB estimates - no COUNT(*) ever runs against a live table),
 *     grouped per module;
 *   - filesystem usage of the storage root when one is configured
 *     (STORAGE_DIR env or --storage-dir; skipped otherwise);
 *   - growth vs the previous baseline JSON (top growth tables);
 *   - a markdown report on stdout and a JSON baseline under
 *     docs/qa/m6-12/storage-baseline-YYYY-MM-DD.json.
 *
 * Only SELECT statements are ever sent. The DB password travels in the
 * MYSQL_PWD environment of the child mysql client - never on the command
 * line and never printed.
 *
 * Connection (same names as the backend launcher):
 *   DB_URL      jdbc:mysql://host:port/schema?... or mysql://host:port/schema
 *               (default jdbc:mysql://127.0.0.1:3306/truereport)
 *   DB_USER     database user (required)
 *   DB_PASSWORD database password (required; never echoed)
 *   MYSQL_BIN   mysql client binary (default: `mysql` on PATH)
 *
 * Usage:
 *   node tools/ops/storage-review.mjs
 *   node tools/ops/storage-review.mjs --storage-dir server/.truereport-storage
 *   node tools/ops/storage-review.mjs --previous docs/qa/m6-12/storage-baseline-2026-09-18.json
 *   node tools/ops/storage-review.mjs --dry-run --json
 *   node tools/ops/storage-review.mjs --self-test
 *
 * Exit codes: 0 = report written, 1 = self-test failed, 2 = usage/DB error.
 * See docs/qa/m6-12/README.md for the recurrence runbook and thresholds.
 */
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, statfsSync, statSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const REPORT_DIR = path.join(REPO_ROOT, 'docs', 'qa', 'm6-12');
const DEFAULT_SCHEMA = 'truereport';

/* ------------------------------------------------------------------ */
/* Module grouping (pure - fixture-tested by --self-test).            */
/* ------------------------------------------------------------------ */

/** Modules the quarterly review reports on (M6-12 card scope). */
export const MODULES = [
  'jobs',
  'evidence',
  'reports',
  'audit',
  'content-translation',
  'billing',
  'sso',
  'webhooks',
  'rate-limits',
  'idempotency',
  'notifications',
  'exports',
  'device-tokens',
  'leases',
  'delivery',
  'auth',
  'tenancy',
  'templates',
  'masterdata',
  'other',
];

/** Exact table -> module entries that a prefix rule would get wrong. */
const EXACT = new Map(Object.entries({
  platform_jobs: 'jobs',
  platform_outbox_events: 'webhooks',
  platform_idempotency_keys: 'idempotency',
  account_idempotency_keys: 'idempotency',
  platform_notifications: 'notifications',
  device_tokens: 'device-tokens',
  worker_leases: 'leases',
  rate_limit_buckets: 'rate-limits',
  platform_audit_events: 'audit',
  audit_events: 'audit',
  refresh_tokens: 'auth',
  password_reset_tokens: 'auth',
  totp_recovery_codes: 'auth',
  consent_records: 'auth',
  api_keys: 'auth',
  organisations: 'tenancy',
  workshops: 'tenancy',
  users: 'tenancy',
  organisation_memberships: 'tenancy',
  organisation_membership_branches: 'tenancy',
  workshop_memberships: 'tenancy',
  invitations: 'tenancy',
  org_backfill_report: 'tenancy',
  plans: 'billing',
  usage_counters: 'billing',
  platform_public_links: 'reports',
  public_share_links: 'reports',
  inspection_final_snapshots: 'reports',
  status_transition: 'jobs',
  findings: 'jobs',
  assessments: 'jobs',
  inspection_jobs: 'jobs',
  inspection_status_history: 'jobs',
  inspection_item_snapshots: 'jobs',
  platform_categories: 'masterdata',
  platform_document_types: 'masterdata',
  platform_dropdowns: 'masterdata',
  platform_dropdown_values: 'masterdata',
  platform_equipment: 'masterdata',
  platform_reasons: 'masterdata',
  platform_guide_images: 'masterdata',
  platform_evidence_rules: 'masterdata',
}));

/** Ordered prefix rules; the first match wins, everything else is 'other'. */
const RULES = [
  [/^org_data_/, 'exports'],
  [/^webhook_/, 'webhooks'],
  [/sso/, 'sso'],
  [/^invoice|^payment_|^subscription/, 'billing'],
  [/evidence_assets|evidence_derivatives/, 'evidence'],
  [/^report_|^platform_report_/, 'reports'],
  [/^content_translation|^localized_content$|^platform_translation|^platform_language|^translation_glossary$|^translatable_field$/, 'content-translation'],
  [/^platform_job_|^job_|^inspection_/, 'jobs'],
  [/^delivery_/, 'delivery'],
  [/^platform_template|^platform_item|^platform_assessment|^platform_issue|^platform_option|^platform_grade|^platform_measurement_|^platform_score|^platform_scoring/, 'templates'],
  [/^master_|^equipment$|^guide_images$/, 'masterdata'],
];

/** Map one table name to its reporting module (pure). */
export function moduleForTable(name) {
  if (EXACT.has(name)) return EXACT.get(name);
  for (const [pattern, module] of RULES) {
    if (pattern.test(name)) return module;
  }
  return 'other';
}

/**
 * Attach the module to each sized table row. Row shape:
 * { table, rows, dataBytes, indexBytes }.
 */
export function classifyTables(tableRows) {
  return tableRows.map((row) => ({ ...row, module: moduleForTable(row.table) }));
}

/**
 * Group sized tables per module: table count, estimated rows, data/index/total
 * bytes, sorted by total bytes descending (then module name). Share is filled
 * from the grand total so it always sums to 100.
 */
export function groupTables(tables) {
  const groups = new Map();
  for (const row of tables) {
    const group = groups.get(row.module)
      ?? { module: row.module, tables: 0, rows: 0, dataBytes: 0, indexBytes: 0, totalBytes: 0 };
    group.tables += 1;
    group.rows += row.rows;
    group.dataBytes += row.dataBytes;
    group.indexBytes += row.indexBytes;
    group.totalBytes += row.dataBytes + row.indexBytes;
    groups.set(row.module, group);
  }
  const total = [...groups.values()].reduce((sum, g) => sum + g.totalBytes, 0);
  return [...groups.values()]
    .map((g) => ({ ...g, share: total === 0 ? 0 : g.totalBytes / total }))
    .sort((a, b) => b.totalBytes - a.totalBytes || a.module.localeCompare(b.module));
}

/** Grand totals across every sized table. */
export function summariseTables(tables) {
  return tables.reduce(
    (acc, row) => ({
      tables: acc.tables + 1,
      rows: acc.rows + row.rows,
      dataBytes: acc.dataBytes + row.dataBytes,
      indexBytes: acc.indexBytes + row.indexBytes,
      totalBytes: acc.totalBytes + row.dataBytes + row.indexBytes,
    }),
    { tables: 0, rows: 0, dataBytes: 0, indexBytes: 0, totalBytes: 0 },
  );
}

/**
 * Growth per table vs a previous baseline. A table missing from the previous
 * report is flagged `isNew` and its whole size is the delta; a shrunk table
 * keeps a negative delta. Sorted by delta descending, capped at `limit`.
 */
export function growthRows(previous, current, limit = 10) {
  const before = new Map((previous?.tables ?? []).map((t) => [t.table, t]));
  const rows = current.map((row) => {
    const old = before.get(row.table);
    const totalBytes = row.dataBytes + row.indexBytes;
    const previousBytes = old ? old.dataBytes + old.indexBytes : 0;
    return {
      table: row.table,
      module: row.module,
      totalBytes,
      previousBytes,
      deltaBytes: totalBytes - previousBytes,
      deltaRows: row.rows - (old ? old.rows : 0),
      isNew: !old,
    };
  });
  const removedTables = [...before.keys()].filter((name) => !current.some((t) => t.table === name));
  return {
    rows: rows.sort((a, b) => b.deltaBytes - a.deltaBytes || a.table.localeCompare(b.table)).slice(0, limit),
    removedTables,
    previousTableCount: before.size,
  };
}

/** Fixture-testable pick of the newest baseline older than `date`. */
export function findPreviousBaseline(fileNames, date) {
  const dated = fileNames
    .map((name) => /^storage-baseline-(\d{4}-\d{2}-\d{2})\.json$/.exec(name))
    .filter((match) => match && match[1] < date)
    .map((match) => ({ name: match[0], date: match[1] }))
    .sort((a, b) => b.date.localeCompare(a.date));
  return dated.length > 0 ? dated[0].name : null;
}

/**
 * Storage filesystem summary from walked files [{path, bytes}] where `path`
 * is relative with forward slashes. `.sha256` checksum sidecars are excluded to
 * mirror StorageMetrics.scanUsedBytes; prefixes are `orgs/{oid}` for org data
 * and the first path segment otherwise (so per-org usage stays readable).
 */
export function summariseStorage(entries) {
  const prefixes = new Map();
  let files = 0;
  let bytes = 0;
  for (const entry of entries) {
    if (entry.path.endsWith('.sha256')) continue;
    const segments = entry.path.split('/').filter(Boolean);
    const prefix = segments[0] === 'orgs' && segments.length > 1
      ? `orgs/${segments[1]}`
      : (segments[0] ?? '(root)');
    const group = prefixes.get(prefix) ?? { prefix, files: 0, bytes: 0 };
    group.files += 1;
    group.bytes += entry.bytes;
    prefixes.set(prefix, group);
    files += 1;
    bytes += entry.bytes;
  }
  return {
    files,
    bytes,
    prefixes: [...prefixes.values()].sort((a, b) => b.bytes - a.bytes || a.prefix.localeCompare(b.prefix)),
  };
}

/**
 * Default off-cycle triggers (documented in docs/qa/m6-12/README.md):
 * one module over half the DB, a table over 1 GiB, storage below 20% free,
 * or a table that grew >25% and >50 MiB since the previous baseline.
 */
export function reviewFlags({ modules, tables, storage, growth }) {
  const flags = [];
  const total = tables.reduce((sum, t) => sum + t.dataBytes + t.indexBytes, 0);
  for (const group of modules) {
    if (total > 0 && group.totalBytes / total > 0.5) {
      flags.push(`module ${group.module} holds ${Math.round((group.totalBytes / total) * 100)}% of database bytes`);
    }
  }
  for (const table of tables) {
    if (table.dataBytes + table.indexBytes > 1024 ** 3) flags.push(`table ${table.table} exceeds 1 GiB`);
  }
  if (storage && storage.capacityBytes > 0 && storage.freeBytes / storage.capacityBytes < 0.2) {
    flags.push('storage volume is below 20% free - expand the disk before the next quarter');
  }
  for (const row of growth?.rows ?? []) {
    if (!row.isNew && row.previousBytes > 0 && row.deltaBytes > 50 * 1024 * 1024
      && row.deltaBytes / row.previousBytes > 0.25) {
      flags.push(`table ${row.table} grew ${Math.round((row.deltaBytes / row.previousBytes) * 100)}% since the previous baseline`);
    }
  }
  return flags;
}

/** Binary-friendly human size. */
export function formatBytes(bytes) {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B';
  if (bytes < 1024) return `${bytes} B`;
  const units = ['KiB', 'MiB', 'GiB', 'TiB'];
  let value = bytes;
  let unit = -1;
  do {
    value /= 1024;
    unit += 1;
  } while (value >= 1024 && unit < units.length - 1);
  const digits = value >= 100 ? 0 : value >= 10 ? 1 : 2;
  return `${value.toFixed(digits)} ${units[unit]}`;
}

/** Bytes -> MiB with one decimal (the table columns). */
export function toMb(bytes) {
  return Math.round((bytes / (1024 * 1024)) * 10) / 10;
}

/* ------------------------------------------------------------------ */
/* Connection / SQL (read-only).                                      */
/* ------------------------------------------------------------------ */

/**
 * Parse DB_URL into { host, port, schema }. Accepts the JDBC form the
 * launcher uses and a plain mysql:// URL; userinfo is deliberately dropped -
 * credentials only ever come from DB_USER / DB_PASSWORD.
 */
export function parseDbUrl(raw) {
  const fallback = { host: '127.0.0.1', port: 3306, schema: DEFAULT_SCHEMA };
  if (!raw) return fallback;
  const cleaned = raw.replace(/^jdbc:/i, '');
  const match = /^mysql:\/\/(?:[^@/]*@)?([^/:?]+)(?::(\d+))?\/([^?]+)/i.exec(cleaned);
  if (!match) throw new Error('DB_URL must look like jdbc:mysql://host:port/schema');
  const schema = decodeURIComponent(match[3]).trim();
  if (!/^[A-Za-z0-9_]+$/.test(schema)) {
    throw new Error(`DB_URL schema must be a plain identifier, got: ${schema}`);
  }
  return { host: match[1], port: Number(match[2] || 3306), schema };
}

/** Connection settings from the environment; never returns a printable password. */
export function connectionFromEnv(env = process.env) {
  const parsed = parseDbUrl(env.DB_URL);
  if (!env.DB_USER) throw new Error('DB_USER is not set (see docs/qa/m6-12/README.md)');
  if (!env.DB_PASSWORD) throw new Error('DB_PASSWORD is not set (see docs/qa/m6-12/README.md)');
  return { ...parsed, user: env.DB_USER, password: env.DB_PASSWORD };
}

function mysqlBinary(env = process.env) {
  if (env.MYSQL_BIN) return env.MYSQL_BIN;
  const probe = spawnSync('mysql', ['--version'], { encoding: 'utf8' });
  if (!probe.error && probe.status === 0) return 'mysql';
  throw new Error(
    'no MySQL client found: add mysql to PATH or set MYSQL_BIN '
    + '(docs/qa/m6-12/README.md)',
  );
}

/** Run one SELECT through the mysql client; the password is env-only. */
export function runQuery(connection, sql, env = process.env) {
  const statement = sql.trim();
  if (!/^SELECT\b/i.test(statement)) throw new Error('refusing to send a non-SELECT statement');
  const args = [
    `--host=${connection.host}`,
    `--port=${connection.port}`,
    `--user=${connection.user}`,
    '--protocol=TCP',
    '--batch',
    '--raw',
    '--skip-column-names',
    '--connect-timeout=10',
    '-e',
    statement,
  ];
  const result = spawnSync(mysqlBinary(env), args, {
    encoding: 'utf8',
    maxBuffer: 64 * 1024 * 1024,
    env: { ...env, MYSQL_PWD: connection.password },
  });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    const stderr = (result.stderr || '')
      .split(/\r?\n/)
      .filter((line) => line && !line.includes(connection.password))
      .join(' ')
      .trim();
    throw new Error(`mysql exited with ${result.status}: ${stderr || 'no stderr output'}`);
  }
  return (result.stdout || '').trim();
}

/**
 * Parse `--batch --skip-column-names` output of
 * table_name, table_rows, data_length, index_length.
 * NULL prints as the literal NULL in batch mode.
 */
export function parseTableRows(raw) {
  const num = (value) => {
    if (value == null || value === 'NULL' || value === '') return 0;
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : 0;
  };
  return raw
    .split(/\r?\n/)
    .filter((line) => line.length > 0)
    .map((line) => {
      const [table, rows, dataLength, indexLength] = line.split('\t');
      return { table, rows: num(rows), dataBytes: num(dataLength), indexBytes: num(indexLength) };
    });
}

/** The one sizing query - information_schema estimates only, no table scan. */
export function sizingQuery(schema) {
  if (!/^[A-Za-z0-9_]+$/.test(schema)) throw new Error(`unsafe schema name: ${schema}`);
  return [
    'SELECT table_name, table_rows, data_length, index_length',
    'FROM information_schema.TABLES',
    `WHERE table_schema = '${schema}' AND table_type = 'BASE TABLE'`,
    'ORDER BY (COALESCE(data_length, 0) + COALESCE(index_length, 0)) DESC, table_name',
  ].join(' ');
}

/* ------------------------------------------------------------------ */
/* Storage walk (filesystem).                                         */
/* ------------------------------------------------------------------ */

/** Walk a storage root; returns relative [{path, bytes}] for regular files. */
export function walkStorage(root) {
  const entries = [];
  const walk = (dir, relative) => {
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      const rel = relative ? `${relative}/${entry.name}` : entry.name;
      if (entry.isDirectory()) walk(full, rel);
      else if (entry.isFile()) {
        try {
          entries.push({ path: rel, bytes: statSync(full).size });
        } catch {
          // unreadable file: skip, the report is best-effort
        }
      }
    }
  };
  walk(root, '');
  return entries;
}

/** Free/capacity bytes of the volume holding `root` (0 when unavailable). */
export function volumeSpace(root) {
  try {
    const stats = statfsSync(root);
    return { freeBytes: stats.bavail * stats.bsize, capacityBytes: stats.blocks * stats.bsize };
  } catch {
    return { freeBytes: 0, capacityBytes: 0 };
  }
}

/* ------------------------------------------------------------------ */
/* Report rendering.                                                  */
/* ------------------------------------------------------------------ */

function table(headers, rows) {
  const widths = headers.map((h, i) => Math.max(h.length, ...rows.map((r) => String(r[i] ?? '').length)));
  const fmt = (cells) => cells.map((c, i) => String(c ?? '').padEnd(widths[i])).join(' | ');
  return [
    `| ${fmt(headers)} |`,
    `| ${widths.map((w) => '-'.repeat(w)).join(' | ')} |`,
    ...rows.map((r) => `| ${fmt(r)} |`),
  ].join('\n');
}

/** Markdown report from the collected facts (pure). */
export function renderMarkdown(report) {
  const { date, schema, host, tables, modules, totals, storage, growth, flags } = report;
  const lines = [];
  lines.push(`# Storage sizing review - ${date}`);
  lines.push('');
  lines.push(`Schema \`${schema}\` on ${host} - source: information_schema.TABLES `
    + '(InnoDB estimates; row counts are approximate by design). Read-only report.');
  lines.push('');
  lines.push('## Totals');
  lines.push('');
  lines.push(`- Tables: **${totals.tables}** (${formatBytes(totals.dataBytes)} data + `
    + `${formatBytes(totals.indexBytes)} index = **${formatBytes(totals.totalBytes)}**)`);
  lines.push(`- Estimated rows: **${totals.rows.toLocaleString('en-US')}**`);
  if (storage) {
    lines.push(`- Storage volume: **${formatBytes(storage.bytes)}** in ${storage.files.toLocaleString('en-US')} files `
      + `(${formatBytes(storage.freeBytes)} free of ${formatBytes(storage.capacityBytes)})`);
  }
  lines.push('');
  lines.push('## By module');
  lines.push('');
  lines.push(table(
    ['module', 'tables', 'rows (est.)', 'data MiB', 'index MiB', 'total', 'share'],
    modules.map((m) => [
      m.module,
      m.tables,
      m.rows.toLocaleString('en-US'),
      toMb(m.dataBytes).toFixed(1),
      toMb(m.indexBytes).toFixed(1),
      formatBytes(m.totalBytes),
      `${(m.share * 100).toFixed(1)}%`,
    ]),
  ));
  lines.push('');
  lines.push('## Top tables');
  lines.push('');
  lines.push(table(
    ['table', 'module', 'rows (est.)', 'data MiB', 'index MiB', 'total'],
    tables.slice(0, report.top).map((t) => [
      t.table,
      t.module,
      t.rows.toLocaleString('en-US'),
      toMb(t.dataBytes).toFixed(1),
      toMb(t.indexBytes).toFixed(1),
      formatBytes(t.dataBytes + t.indexBytes),
    ]),
  ));
  if (growth) {
    lines.push('');
    lines.push(`## Growth since previous baseline (${growth.previousFile})`);
    lines.push('');
    lines.push(table(
      ['table', 'module', 'previous', 'current', 'delta'],
      growth.rows.map((g) => [
        g.table,
        g.module,
        g.isNew ? 'new' : formatBytes(g.previousBytes),
        formatBytes(g.totalBytes),
        `${g.deltaBytes >= 0 ? '+' : '-'}${formatBytes(Math.abs(g.deltaBytes))}`,
      ]),
    ));
    if (growth.removedTables.length > 0) {
      lines.push('');
      lines.push(`Tables present in the previous baseline but not now: ${growth.removedTables.join(', ')}`);
    }
  } else {
    lines.push('');
    lines.push('## Growth since previous baseline');
    lines.push('');
    lines.push('No previous baseline found - this run is the first data point.');
  }
  if (storage) {
    lines.push('');
    lines.push('## Storage volume');
    lines.push('');
    lines.push(`Root: \`${storage.root}\``);
    lines.push('');
    lines.push(table(
      ['prefix', 'files', 'bytes'],
      storage.prefixes.slice(0, report.top).map((p) => [p.prefix, p.files, formatBytes(p.bytes)]),
    ));
  }
  lines.push('');
  lines.push('## Attention');
  lines.push('');
  if (flags.length === 0) lines.push('No default threshold crossed.');
  else for (const flag of flags) lines.push(`- ${flag}`);
  lines.push('');
  return lines.join('\n');
}

/* ------------------------------------------------------------------ */
/* Self-test: fixtures only, no DB, no filesystem.                     */
/* ------------------------------------------------------------------ */

const FIXTURE_TABLES = [
  { table: 'platform_jobs', rows: 10, dataBytes: 2048, indexBytes: 1024 },
  { table: 'platform_job_checklists', rows: 5, dataBytes: 8192, indexBytes: 512 },
  { table: 'platform_evidence_assets', rows: 7, dataBytes: 1024, indexBytes: 256 },
  { table: 'platform_report_versions', rows: 3, dataBytes: 512, indexBytes: 128 },
  { table: 'platform_audit_events', rows: 100, dataBytes: 16384, indexBytes: 4096 },
  { table: 'content_translation', rows: 50, dataBytes: 4096, indexBytes: 2048 },
  { table: 'subscriptions', rows: 4, dataBytes: 1024, indexBytes: 512 },
  { table: 'org_sso_identities', rows: 1, dataBytes: 64, indexBytes: 64 },
  { table: 'webhook_deliveries', rows: 2, dataBytes: 128, indexBytes: 64 },
  { table: 'rate_limit_buckets', rows: 0, dataBytes: 0, indexBytes: 0 },
  { table: 'platform_idempotency_keys', rows: 6, dataBytes: 512, indexBytes: 256 },
  { table: 'platform_notifications', rows: 9, dataBytes: 1024, indexBytes: 512 },
  { table: 'org_data_export_jobs', rows: 1, dataBytes: 64, indexBytes: 32 },
  { table: 'device_tokens', rows: 2, dataBytes: 64, indexBytes: 32 },
  { table: 'worker_leases', rows: 6, dataBytes: 128, indexBytes: 64 },
  { table: 'mystery_table', rows: 1, dataBytes: 16, indexBytes: 0 },
];

export function selfTest() {
  const checks = [];
  const check = (name, condition) => checks.push({ name, ok: Boolean(condition) });

  // --- DB_URL parsing never leaks credentials ---------------------------
  const jdbc = parseDbUrl('jdbc:mysql://db.internal:3307/truereport?useSSL=false&user=admin');
  check('jdbc URL host/port/schema', jdbc.host === 'db.internal' && jdbc.port === 3307 && jdbc.schema === 'truereport');
  const withCreds = parseDbUrl('mysql://alice:s3cret@10.0.0.5:3306/truereport_staging');
  check('mysql URL keeps host/port/schema', withCreds.host === '10.0.0.5' && withCreds.schema === 'truereport_staging');
  check('mysql URL never returns userinfo', !JSON.stringify(withCreds).includes('s3cret') && !JSON.stringify(withCreds).includes('alice'));
  check('missing DB_URL uses dev defaults', JSON.stringify(parseDbUrl('')) === JSON.stringify({ host: '127.0.0.1', port: 3306, schema: 'truereport' }));
  let rejected = false;
  try { parseDbUrl('jdbc:mysql://host:3306/truereport; DROP TABLE x'); } catch { rejected = true; }
  check('schema with SQL is rejected', rejected);

  // --- module mapping ---------------------------------------------------
  const expected = {
    platform_jobs: 'jobs',
    platform_job_checklists: 'jobs',
    platform_evidence_assets: 'evidence',
    platform_report_versions: 'reports',
    platform_audit_events: 'audit',
    content_translation: 'content-translation',
    subscriptions: 'billing',
    org_sso_identities: 'sso',
    webhook_deliveries: 'webhooks',
    rate_limit_buckets: 'rate-limits',
    platform_idempotency_keys: 'idempotency',
    platform_notifications: 'notifications',
    org_data_export_jobs: 'exports',
    device_tokens: 'device-tokens',
    worker_leases: 'leases',
    mystery_table: 'other',
  };
  for (const [name, module] of Object.entries(expected)) {
    check(`module ${name} -> ${module}`, moduleForTable(name) === module);
  }
  check('every module id is in MODULES', [...Object.values(expected)].every((m) => MODULES.includes(m)));

  // --- grouping math ----------------------------------------------------
  const classified = classifyTables(FIXTURE_TABLES);
  const groups = groupTables(classified);
  const sum = (module) => groups.find((g) => g.module === module);
  check('grouping keeps every module distinct', new Set(groups.map((g) => g.module)).size === groups.length);
  check('grouping table count sums', groups.reduce((n, g) => n + g.tables, 0) === FIXTURE_TABLES.length);
  check('grouping rows sum to the fixture rows',
    groups.reduce((n, g) => n + g.rows, 0) === FIXTURE_TABLES.reduce((n, t) => n + t.rows, 0));
  check('grouping bytes sum to the fixture bytes', (() => {
    const fixture = FIXTURE_TABLES.reduce((n, t) => n + t.dataBytes + t.indexBytes, 0);
    return groups.reduce((n, g) => n + g.totalBytes, 0) === fixture;
  })());
  check('grouping share sums to 1', Math.abs(groups.reduce((n, g) => n + g.share, 0) - 1) < 1e-9);
  check('grouping sorted by total desc', groups.every((g, i) => i === 0 || groups[i - 1].totalBytes >= g.totalBytes));
  check('audit group totals data+index', sum('audit')?.totalBytes === 16384 + 4096);
  check('jobs group merges exact + prefix tables', sum('jobs')?.tables === 2 && sum('jobs')?.totalBytes === 2048 + 1024 + 8192 + 512);
  check('leases group is the single lease table', sum('leases')?.tables === 1);
  check('unknown table lands in other', sum('other')?.tables === 1 && sum('other')?.module === 'other');

  const totals = summariseTables(classified);
  check('totals table count', totals.tables === FIXTURE_TABLES.length);
  check('totals bytes = data + index', totals.totalBytes === totals.dataBytes + totals.indexBytes);
  check('totals rows', totals.rows === FIXTURE_TABLES.reduce((n, t) => n + t.rows, 0));

  // --- growth vs previous baseline --------------------------------------
  const previous = {
    tables: FIXTURE_TABLES.map((t) => ({ ...t })).filter((t) => t.table !== 'mystery_table'),
  };
  previous.tables.find((t) => t.table === 'platform_jobs').dataBytes = 1024; // grew by 1024
  previous.tables.find((t) => t.table === 'worker_leases').dataBytes = 4096; // shrank
  const growth = growthRows(previous, classified, 100);
  const jobGrowth = growth.rows.find((g) => g.table === 'platform_jobs');
  check('growth delta = current - previous', jobGrowth?.deltaBytes === (2048 + 1024) - (1024 + 1024));
  check('new table flagged with full size', growth.rows.find((g) => g.table === 'mystery_table')?.isNew === true);
  check('shrunk table keeps a negative delta', growth.rows.find((g) => g.table === 'worker_leases')?.deltaBytes < 0);
  check('growth sorted by delta desc', growth.rows.every((g, i) => i === 0 || growth.rows[i - 1].deltaBytes >= g.deltaBytes));

  // --- previous-baseline discovery --------------------------------------
  const files = [
    'storage-baseline-2026-09-18.json',
    'storage-baseline-2026-06-18.json',
    'storage-baseline-2026-12-18.json',
    'notes.md',
  ];
  check('picks the newest baseline before today', findPreviousBaseline(files, '2026-12-18') === 'storage-baseline-2026-09-18.json');
  check('no baseline when every file is future', findPreviousBaseline(['storage-baseline-2026-12-18.json'], '2026-12-18') === null);
  check('ignores non-baseline files', findPreviousBaseline(['notes.md'], '2026-12-18') === null);

  // --- storage prefix math ---------------------------------------------
  const storage = summariseStorage([
    { path: 'orgs/org-a/evidence/1.jpg', bytes: 100 },
    { path: 'orgs/org-a/evidence/2.jpg', bytes: 50 },
    { path: 'orgs/org-b/reports/1.pdf', bytes: 400 },
    { path: 'platform-evidence/x/y.bin', bytes: 25 },
    { path: 'test/fixture.bin', bytes: 7 },
    { path: 'orgs/org-a/evidence/1.jpg.sha256', bytes: 999 }, // sidecar excluded
  ]);
  check('storage excludes .sha256 sidecars', storage.bytes === 100 + 50 + 400 + 25 + 7 && storage.files === 5);
  check('storage groups orgs per org', storage.prefixes.find((p) => p.prefix === 'orgs/org-a')?.bytes === 150);
  check('storage groups non-org roots by first segment', storage.prefixes.find((p) => p.prefix === 'platform-evidence')?.bytes === 25);
  check('storage prefixes sorted by bytes', storage.prefixes[0].prefix === 'orgs/org-b');

  // --- flags ------------------------------------------------------------
  const flagged = reviewFlags({
    modules: groupTables(classifyTables([{ table: 'big', rows: 1, dataBytes: 600, indexBytes: 0 }])),
    tables: [{ table: 'big', dataBytes: 600, indexBytes: 0 }],
    storage: { freeBytes: 10, capacityBytes: 100 },
    growth: { rows: [{ table: 'grew', isNew: false, previousBytes: 100 * 1024 * 1024, deltaBytes: 60 * 1024 * 1024 }] },
  });
  check('flags: dominant module', flagged.some((f) => f.includes('holds 100%')));
  check('flags: below 20% free', flagged.some((f) => f.includes('below 20% free')));
  check('flags: fast growth', flagged.some((f) => f.includes('grew 60%')));
  check('flags: quiet fixture has none', (() => {
    const quietTables = classifyTables([
      { table: 'rate_limit_buckets', rows: 1, dataBytes: 100, indexBytes: 0 },
      { table: 'device_tokens', rows: 1, dataBytes: 100, indexBytes: 0 },
      { table: 'worker_leases', rows: 1, dataBytes: 100, indexBytes: 0 },
      { table: 'webhook_deliveries', rows: 1, dataBytes: 100, indexBytes: 0 },
    ]);
    return reviewFlags({
      modules: groupTables(quietTables),
      tables: quietTables,
      storage: { freeBytes: 80, capacityBytes: 100 },
      growth: { rows: [{ table: 'x', isNew: true, previousBytes: 0, deltaBytes: 999 }] },
    }).length === 0;
  })());

  // --- parsing ----------------------------------------------------------
  const parsed = parseTableRows('platform_jobs\t10\t2048\t1024\nempty_table\tNULL\tNULL\tNULL\n');
  check('parse rows/bytes', parsed[0].rows === 10 && parsed[0].dataBytes === 2048 && parsed[0].indexBytes === 1024);
  check('parse NULL as zero', parsed[1].rows === 0 && parsed[1].dataBytes === 0 && parsed[1].indexBytes === 0);

  // --- formatting -------------------------------------------------------
  check('formatBytes MiB', formatBytes(1024 * 1024) === '1.00 MiB');
  check('formatBytes GiB', formatBytes(3 * 1024 ** 3) === '3.00 GiB');
  check('formatBytes zero', formatBytes(0) === '0 B');
  check('toMb rounds to one decimal', toMb(1536 * 1024) === 1.5);

  return checks;
}

/* ------------------------------------------------------------------ */
/* CLI.                                                               */
/* ------------------------------------------------------------------ */

const USAGE = `usage: node tools/ops/storage-review.mjs [options]

Read-only storage sizing report for the TrueReport MySQL schema.

Connection (environment):
  DB_URL       jdbc:mysql://host:port/schema (default 127.0.0.1:3306/truereport)
  DB_USER      database user (required)
  DB_PASSWORD  database password (required; never printed)
  MYSQL_BIN    mysql client binary (default: mysql on PATH)

Options:
  --schema NAME       schema to inspect (default: from DB_URL)
  --out FILE          baseline JSON path (default docs/qa/m6-12/storage-baseline-<date>.json)
  --previous FILE     previous baseline JSON (default: newest before <date> in docs/qa/m6-12)
  --storage-dir DIR   storage root to size (default STORAGE_DIR; skipped when unset)
  --date YYYY-MM-DD    report date (default today, UTC)
  --top N             rows in the top/growth/storage tables (default 15)
  --dry-run           print the markdown only, write no baseline JSON
  --json              print the combined report as JSON instead of markdown
  --self-test         run fixture checks only (no DB)
  --help              this text`;

function parseArgs(argv, env = process.env) {
  const opts = {
    schema: '',
    out: '',
    previous: '',
    storageDir: env.STORAGE_DIR || '',
    date: new Date().toISOString().slice(0, 10),
    top: 15,
    dryRun: false,
    json: false,
    selfTest: false,
    help: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--schema') opts.schema = argv[++i] || '';
    else if (arg === '--out') opts.out = argv[++i] || '';
    else if (arg === '--previous') opts.previous = argv[++i] || '';
    else if (arg === '--storage-dir') opts.storageDir = argv[++i] || '';
    else if (arg === '--date') opts.date = argv[++i] || '';
    else if (arg === '--top') opts.top = Number(argv[++i]);
    else if (arg === '--dry-run') opts.dryRun = true;
    else if (arg === '--json') opts.json = true;
    else if (arg === '--self-test') opts.selfTest = true;
    else if (arg === '--help' || arg === '-h') opts.help = true;
    else throw new Error(`unknown argument: ${arg}`);
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(opts.date)) throw new Error('--date must be YYYY-MM-DD');
  if (!Number.isInteger(opts.top) || opts.top <= 0) throw new Error('--top must be a positive integer');
  if (opts.schema && !/^[A-Za-z0-9_]+$/.test(opts.schema)) throw new Error('--schema must be a plain identifier');
  return opts;
}

function readPrevious(file) {
  try {
    return JSON.parse(readFileSync(file, 'utf8'));
  } catch (error) {
    throw new Error(`cannot read previous baseline ${file}: ${error.message}`);
  }
}

async function runReport(opts) {
  const connection = connectionFromEnv();
  const schema = opts.schema || connection.schema;
  const raw = runQuery(connection, sizingQuery(schema));
  const tables = classifyTables(parseTableRows(raw)).sort(
    (a, b) => (b.dataBytes + b.indexBytes) - (a.dataBytes + a.indexBytes) || a.table.localeCompare(b.table),
  );
  const modules = groupTables(tables);
  const totals = summariseTables(tables);

  let storage = null;
  if (opts.storageDir) {
    if (!existsSync(opts.storageDir) || !statSync(opts.storageDir).isDirectory()) {
      throw new Error(`--storage-dir is not a directory: ${opts.storageDir}`);
    }
    const walked = summariseStorage(walkStorage(opts.storageDir));
    storage = { root: path.resolve(opts.storageDir), ...walked, ...volumeSpace(opts.storageDir) };
  }

  const previousFile = opts.previous
    || (() => {
      if (!existsSync(REPORT_DIR)) return null;
      const candidate = findPreviousBaseline(readdirSync(REPORT_DIR), opts.date);
      return candidate ? path.join(REPORT_DIR, candidate) : null;
    })();
  const previous = previousFile ? readPrevious(previousFile) : null;
  const growth = previous
    ? { previousFile: path.basename(previousFile), ...growthRows(previous, tables, opts.top) }
    : null;

  const flags = reviewFlags({ modules, tables, storage, growth });
  const markdown = renderMarkdown({
    date: opts.date, schema, host: `${connection.host}:${connection.port}`,
    tables, modules, totals, storage, growth, flags, top: opts.top,
  });
  const baseline = {
    generatedAt: new Date().toISOString(),
    date: opts.date,
    schema,
    host: `${connection.host}:${connection.port}`,
    source: 'information_schema.TABLES (InnoDB estimates; rows are approximate)',
    totals,
    modules,
    tables,
    storage,
    growth: growth
      ? { previousFile: growth.previousFile, rows: growth.rows, removedTables: growth.removedTables }
      : null,
    flags,
  };

  if (opts.json) {
    console.log(JSON.stringify(baseline, null, 2));
  } else {
    console.log(markdown);
  }

  if (!opts.dryRun) {
    const out = opts.out || path.join(REPORT_DIR, `storage-baseline-${opts.date}.json`);
    mkdirSync(path.dirname(out), { recursive: true });
    writeFileSync(out, `${JSON.stringify(baseline, null, 2)}\n`, 'utf8');
    if (!opts.json) console.log(`\nbaseline written: ${path.relative(REPO_ROOT, out)}`);
  }
  if (flags.length > 0 && !opts.json) {
    console.log('\nATTENTION: default threshold(s) crossed - run the off-cycle review (README.md).');
  }
  return 0;
}

function runSelfTest() {
  const checks = selfTest();
  for (const check of checks) console.log(`${check.ok ? 'PASS' : 'FAIL'}  ${check.name}`);
  const failed = checks.filter((c) => !c.ok).length;
  console.log(failed === 0
    ? `\nself-test: PASS (${checks.length}/${checks.length} fixture checks)`
    : `\nself-test: FAIL (${failed}/${checks.length} fixture checks failed)`);
  return failed === 0 ? 0 : 1;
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
    return await runReport(opts);
  } catch (error) {
    console.error(`error: ${error.message}`);
    return 2;
  }
}

const isMain = process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;
if (isMain) {
  main().then((code) => process.exit(code));
}
