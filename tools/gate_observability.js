#!/usr/bin/env node
/*
 * Gate: observability-as-code (M6-07) stays honest.
 *
 * The point of this gate is ANTI-ROT: every metric referenced by a Prometheus
 * alert rule or a Grafana dashboard must exist somewhere real -
 *   - a Micrometer meter registered in server/src/main/java
 *     (truereport.* counters/gauges, legacy.endpoint),
 *   - a standard Spring Boot Actuator/Prometheus family we actually rely on
 *     (http_server_requests_*, hikaricp_*, jvm_*, process_*, system_*, up),
 *   - or an ops-emitted metric whose emitter is committed
 *     (truereport_backup_last_success_timestamp_seconds, written by
 *     deploy/observability/backup-freshness-textfile.sh).
 * A renamed meter, a typo, or an invented metric fails the build instead of
 * producing a silently dead panel or alert.
 *
 * It also pins the shipped configuration: pinned image tags (never latest),
 * loopback binds, Prometheus scraping api:8080/actuator/prometheus with a
 * credentials FILE (never a token literal), Alertmanager reading its receiver
 * URL from a secret file, Grafana provisioning paths, the runbook, and the
 * wiring into gate_all/package.json.
 *
 * Run from the repo root:
 *   node tools/gate_observability.js          # human output
 *   node tools/gate_observability.js --json   # findings for gate_all
 */
const fs = require('fs');
const path = require('path');

const repoRoot = path.resolve(__dirname, '..');
const jsonMode = process.argv.includes('--json');
const findings = [];
const GATE = 'observability';

const OBS = 'deploy/observability';
const PROM_CONFIG = `${OBS}/prometheus/prometheus.yml`;
const ALERTS = `${OBS}/prometheus/alerts.yml`;
const ALERTMANAGER = `${OBS}/alertmanager/alertmanager.yml`;
const DATASOURCES = `${OBS}/grafana/provisioning/datasources/datasources.yml`;
const DASHBOARD_PROVISIONING = `${OBS}/grafana/provisioning/dashboards/dashboards.yml`;
const DASHBOARDS = [
  `${OBS}/grafana/dashboards/api-overview.json`,
  `${OBS}/grafana/dashboards/business.json`,
];
const TEXTFILE_SCRIPT = `${OBS}/backup-freshness-textfile.sh`;
const COMPOSE = 'deploy/docker-compose.yml';
const DOC = 'deploy/OBSERVABILITY.md';

function read(rel) {
  const full = path.join(repoRoot, rel);
  return fs.existsSync(full) ? fs.readFileSync(full, 'utf8') : null;
}

function lineOf(text, index) {
  return text.slice(0, Math.max(0, index)).split('\n').length;
}

function fail(file, line, message) {
  findings.push({ gate: GATE, file, line, text: message });
}

function walk(dir, accept) {
  const out = [];
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      out.push(...walk(full, accept));
    } else if (accept(full)) {
      out.push(full);
    }
  }
  return out;
}

function rel(full) {
  return path.relative(repoRoot, full).split(path.sep).join('/');
}

function wholeFile(file, text) {
  return text == null ? null : { text, startLine: 1 };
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

// A secret-ish name may appear only as an env reference, a secret-file path or
// an empty value - never as a literal secret in a committed file.
function assertNoSecretValues(file, text) {
  if (text == null) return;
  text.split(/\r?\n/).forEach((line, index) => {
    const match = /^\s*([A-Z0-9_]*(?:PASSWORD|SECRET|TOKEN|KEY)[A-Z0-9_]*)\s*[:=]?\s*(.*)$/.exec(line);
    if (!match) return;
    const value = match[2].trim();
    if (value === '' || value === '""' || value.startsWith('${') || value.startsWith('${{')) return;
    fail(file, index + 1, `${match[1]} must reference an env name or a secret file, never a literal value`);
  });
}

// A service block of the compose file (same helper shape as the staging gate).
function composeBlock(text, header) {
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

// Minimal YAML well-formedness check for the simple, hand-written files in
// deploy/observability (no YAML package is available in this repo): no tabs,
// 2-space indentation, every line a mapping key or a list item, and no
// duplicate keys inside one block (list items open a fresh block).
function checkSimpleYaml(file, text) {
  if (text == null) return;
  const stack = [{ indent: -1, keys: new Set() }];
  text.split(/\r?\n/).forEach((line, index) => {
    const n = index + 1;
    if (line.includes('\t')) {
      fail(file, n, 'tabs are not allowed in YAML');
      return;
    }
    const trimmed = line.trim();
    if (trimmed === '' || trimmed.startsWith('#')) return;
    const indent = line.match(/^ */)[0].length;
    if (indent % 2 !== 0) {
      fail(file, n, 'YAML indentation must be a multiple of 2 spaces');
      return;
    }
    if (!/^(?:- |[A-Za-z0-9_.\/-]+:(?:\s|$))/.test(trimmed)) {
      fail(file, n, `line is not a mapping key or list item: ${trimmed.slice(0, 60)}`);
      return;
    }
    while (stack.length > 1 && stack[stack.length - 1].indent > indent) stack.pop();
    if (trimmed.startsWith('- ')) {
      while (stack.length > 1 && stack[stack.length - 1].indent >= indent) stack.pop();
      stack.push({ indent, keys: new Set() });
      return;
    }
    if (stack[stack.length - 1].indent < indent) {
      stack.push({ indent, keys: new Set() });
    }
    const block = stack[stack.length - 1];
    const keyMatch = /^([A-Za-z0-9_.\/-]+):/.exec(trimmed);
    if (!keyMatch) return;
    const key = keyMatch[1];
    if (block.keys.has(key)) {
      fail(file, n, `duplicate YAML key "${key}"`);
      return;
    }
    block.keys.add(key);
  });
}

// --- real metric inventory --------------------------------------------------

const SERVER_SRC = path.join(repoRoot, 'server/src/main/java');
const METRIC_LITERAL = /"((?:truereport|legacy)\.[a-z0-9_.]+)"/g;

function collectServerMetrics() {
  const metrics = new Map();
  for (const full of walk(SERVER_SRC, (f) => f.endsWith('.java'))) {
    const text = fs.readFileSync(full, 'utf8');
    text.split(/\r?\n/).forEach((line, index) => {
      if (!/counter\(|Counter\.builder\(|Gauge\.builder\(|COUNTER\s*=/.test(line)) return;
      const kind = /Gauge\.builder\(/.test(line) ? 'gauge' : 'counter';
      const re = new RegExp(METRIC_LITERAL.source, 'g');
      let match;
      while ((match = re.exec(line)) !== null) {
        metrics.set(match[1], { kind, file: rel(full), line: index + 1 });
      }
    });
  }
  return metrics;
}

// Standard Actuator/Prometheus families this stack relies on. Exact names:
// a typo in a dashboard is a finding, not a fuzzy prefix match.
const STANDARD_METRICS = new Set([
  'up',
  'http_server_requests_seconds_count',
  'http_server_requests_seconds_sum',
  'http_server_requests_seconds_bucket',
  'http_server_requests_seconds_max',
  'hikaricp_connections_active',
  'hikaricp_connections_idle',
  'hikaricp_connections_pending',
  'hikaricp_connections_max',
  'hikaricp_connections_min',
  'hikaricp_connections_total',
  'hikaricp_connections_timeout_total',
  'hikaricp_connections_acquire_seconds_count',
  'hikaricp_connections_acquire_seconds_sum',
  'hikaricp_connections_acquire_seconds_bucket',
  'hikaricp_connections_acquire_seconds_max',
  'hikaricp_connections_usage_seconds_count',
  'hikaricp_connections_usage_seconds_sum',
  'hikaricp_connections_usage_seconds_bucket',
  'hikaricp_connections_usage_seconds_max',
  'hikaricp_connections_creation_seconds_count',
  'hikaricp_connections_creation_seconds_sum',
  'hikaricp_connections_creation_seconds_bucket',
  'hikaricp_connections_creation_seconds_max',
  'jvm_memory_used_bytes',
  'jvm_memory_max_bytes',
  'jvm_memory_committed_bytes',
  'jvm_gc_pause_seconds_count',
  'jvm_gc_pause_seconds_sum',
  'jvm_gc_pause_seconds_max',
  'jvm_gc_memory_allocated_bytes_total',
  'jvm_gc_live_data_size_bytes',
  'jvm_gc_max_data_size_bytes',
  'jvm_threads_live_threads',
  'jvm_threads_daemon_threads',
  'jvm_threads_peak_threads',
  'jvm_classes_loaded_classes',
  'jvm_classes_unloaded_classes_total',
  'jvm_buffer_memory_used_bytes',
  'jvm_buffer_total_capacity_bytes',
  'process_cpu_usage',
  'process_uptime_seconds',
  'process_start_time_seconds',
  'process_resident_memory_bytes',
  'process_virtual_memory_bytes',
  'process_files_open_files',
  'process_files_max_files',
  'system_cpu_usage',
  'system_cpu_count',
  'system_load_average_1m',
]);

function collectOpsMetrics() {
  const names = new Set();
  const text = read(TEXTFILE_SCRIPT);
  if (text == null) return names;
  // The emitter declares its metric explicitly; the gate trusts only that.
  const match = /^METRIC="([a-z0-9_]+)"$/m.exec(text);
  if (match) names.add(match[1]);
  return names;
}

function prometheusSeries(metrics) {
  const names = new Set();
  for (const [name, meta] of metrics) {
    const base = name.replace(/\./g, '_');
    if (meta.kind === 'counter') {
      names.add(`${base}_total`);
      names.add(`${base}_created`);
    } else {
      names.add(base);
    }
  }
  return names;
}

// --- PromQL metric extraction ----------------------------------------------

// Grammar words and function names - everything that is not a metric.
const PROMQL_WORDS = new Set([
  'sum', 'avg', 'min', 'max', 'count', 'count_values', 'stddev', 'stdvar',
  'topk', 'bottomk', 'quantile', 'group',
  'rate', 'irate', 'increase', 'delta', 'idelta', 'deriv', 'predict_linear',
  'holt_winters', 'resets', 'changes', 'mad_over_time',
  'histogram_quantile', 'histogram_count', 'histogram_sum', 'histogram_avg',
  'histogram_stddev', 'histogram_stdvar', 'histogram_fraction',
  'absent', 'absent_over_time', 'avg_over_time', 'max_over_time',
  'min_over_time', 'sum_over_time', 'count_over_time', 'last_over_time',
  'present_over_time', 'quantile_over_time', 'stddev_over_time',
  'stdvar_over_time', 'first_over_time',
  'clamp', 'clamp_min', 'clamp_max', 'label_replace', 'label_join',
  'vector', 'scalar', 'time', 'timestamp', 'sort', 'sort_desc',
  'sort_by_label', 'sort_by_label_desc', 'round', 'ceil', 'floor', 'exp',
  'ln', 'log2', 'log10', 'sqrt', 'abs', 'sgn', 'pi', 'rad', 'deg',
  'day_of_month', 'day_of_week', 'day_of_year', 'days_in_month', 'hour',
  'minute', 'month', 'year',
  'and', 'or', 'unless', 'bool', 'offset', 'by', 'without', 'on',
  'ignoring', 'group_left', 'group_right',
  'le', 'inf', 'nan', 'start', 'end',
]);

function metricTokens(expr) {
  let s = String(expr);
  s = s.replace(/"[^"]*"/g, ' ');                            // label values
  s = s.replace(/\$\{[^}]*\}/g, ' ').replace(/\$[A-Za-z_][A-Za-z0-9_]*/g, ' ');
  s = s.replace(/\[\[[^\]]*\]\]/g, ' ');                       // Grafana template vars
  s = s.replace(/\{[^}]*\}/g, ' ');                           // label matchers
  s = s.replace(/\b(by|without|on|ignoring|group_left|group_right|offset)\s*\([^)]*\)/g, ' ');
  s = s.replace(/\[[^\]]*\]/g, ' ');                          // range selectors
  s = s.replace(/\b[A-Za-z_][A-Za-z0-9_]*\s*\(/g, ' (');      // function names
  const tokens = [];
  const re = /\b[A-Za-z_:][A-Za-z0-9_:]*\b/g;
  let match;
  while ((match = re.exec(s)) !== null) tokens.push(match[0]);
  return tokens;
}

function checkExpression(file, line, expr, known) {
  for (const token of metricTokens(expr)) {
    if (PROMQL_WORDS.has(token)) continue;
    if (known.has(token)) continue;
    fail(file, line, `unknown metric "${token}" (not in server code, the actuator allowlist or a committed emitter)`);
  }
}

// Collects `expr:` lines from the rule YAML (single-line by convention).
function ruleExpressions(file, text) {
  const out = [];
  if (text == null) return out;
  text.split(/\r?\n/).forEach((line, index) => {
    const match = /^\s*expr:\s*(.+)$/.exec(line);
    if (!match) return;
    let expr = match[1].trim();
    if (/^'.*'$/.test(expr) || /^".*"$/.test(expr)) expr = expr.slice(1, -1);
    out.push({ expr, line: index + 1 });
  });
  return out;
}

// Collects every target `expr` from a Grafana dashboard JSON, requiring each
// to sit on one line so the gate can never silently skip one.
function dashboardExpressions(file, text) {
  const out = [];
  if (text == null) return out;
  let parsed;
  try {
    parsed = JSON.parse(text);
  } catch (error) {
    fail(file, 0, `dashboard is not valid JSON: ${error.message}`);
    return out;
  }
  let exprCount = 0;
  (function walkJson(node) {
    if (Array.isArray(node)) {
      node.forEach(walkJson);
    } else if (node && typeof node === 'object') {
      for (const [key, value] of Object.entries(node)) {
        if (key === 'expr') exprCount++;
        walkJson(value);
      }
    }
  })(parsed);
  const rawCount = (text.match(/"expr"\s*:/g) || []).length;
  if (rawCount !== exprCount) {
    fail(file, 0, 'every "expr" must be a single-line string so the gate can see it');
  }
  text.split(/\r?\n/).forEach((line, index) => {
    const match = /"expr":\s*("(?:[^"\\]|\\.)*")/.exec(line);
    if (!match) return;
    try {
      out.push({ expr: JSON.parse(match[1]), line: index + 1 });
    } catch (error) {
      fail(file, index + 1, `cannot parse expr JSON string: ${error.message}`);
    }
  });
  return out;
}

// --- 1. metric anti-rot ------------------------------------------------------

const serverMetrics = collectServerMetrics();
const opsMetrics = collectOpsMetrics();
const knownMetrics = new Set([
  ...STANDARD_METRICS,
  ...prometheusSeries(serverMetrics),
  ...opsMetrics,
]);
if (serverMetrics.size === 0) {
  fail('server/src/main/java', 0, 'no Micrometer metric literals found - the inventory parser broke');
}

const alertsText = read(ALERTS);
for (const { expr, line } of ruleExpressions(ALERTS, alertsText)) {
  checkExpression(ALERTS, line, expr, knownMetrics);
}
for (const dashboard of DASHBOARDS) {
  const text = read(dashboard);
  if (text == null) {
    fail(dashboard, 0, 'missing dashboard');
    continue;
  }
  for (const { expr, line } of dashboardExpressions(dashboard, text)) {
    checkExpression(dashboard, line, expr, knownMetrics);
  }
}

// --- 2. Prometheus config ---------------------------------------------------

const promText = read(PROM_CONFIG);
const prom = wholeFile(PROM_CONFIG, promText);
checkSimpleYaml(PROM_CONFIG, promText);
expectMatch(PROM_CONFIG, prom, /^rule_files:$/m, 'rule_files section');
expectMatch(PROM_CONFIG, prom, /- \/etc\/prometheus\/rules\/\*\.yml/, 'rule files are mounted from the rules dir');
expectMatch(PROM_CONFIG, prom, /job_name: truereport-api/, 'API scrape job');
expectMatch(PROM_CONFIG, prom, /metrics_path: \/actuator\/prometheus/, 'scrapes the actuator endpoint');
expectMatch(PROM_CONFIG, prom, /targets: \["api:8080"\]/, 'scrapes the API over the private network');
expectMatch(PROM_CONFIG, prom, /credentials_file: \/etc\/prometheus\/secrets\/api-token/, 'scrape token comes from a secret file');
expectMatch(PROM_CONFIG, prom, /targets: \["alertmanager:9093"\]/, 'rules notify Alertmanager');
expectAbsent(PROM_CONFIG, promText, /credentials:\s*(?!file:)\S+/, 'never inline a scrape token');
expectAbsent(PROM_CONFIG, promText, /basic_auth:/, 'the API authenticates with a bearer token, not basic auth');

// --- 3. Alert rules ---------------------------------------------------------

checkSimpleYaml(ALERTS, alertsText);
const alertNames = [...(alertsText || '').matchAll(/^\s*-\s*alert:\s*([A-Za-z0-9_]+)\s*$/gm)].map((m) => m[1]);
if (alertNames.length < 10) {
  fail(ALERTS, 0, `expected at least 10 alert rules, found ${alertNames.length}`);
}
for (const required of [
  'TrueReportApiDown',
  'TrueReportApiHigh5xxRate',
  'TrueReportAuthRateLimitedSpike',
  'TrueReportDeliveryDeadLetter',
  'TrueReportDbPoolSaturated',
  'TrueReportDbPoolTimeouts',
  'TrueReportStorageFreeLow',
  'TrueReportStorageFreeCritical',
  'TrueReportBackupStale',
  'TrueReportBackupMetricMissing',
]) {
  if (!alertNames.includes(required)) fail(ALERTS, 0, `missing alert rule ${required}`);
}
const alertBlocks = (alertsText || '').split(/^\s*-\s*alert:\s*/m).slice(1);
for (const blockText of alertBlocks) {
  const name = /^([A-Za-z0-9_]+)/.exec(blockText)[1];
  if (!/\bfor:\s*\S+/.test(blockText)) fail(ALERTS, 0, `${name} has no for:`);
  if (!/severity:\s*(critical|warning)/.test(blockText)) fail(ALERTS, 0, `${name} has no severity label`);
  if (!/summary:/.test(blockText) || !/description:/.test(blockText)) fail(ALERTS, 0, `${name} lacks summary/description`);
  if (!/runbook:/.test(blockText)) fail(ALERTS, 0, `${name} has no runbook annotation`);
}

// --- 4. Alertmanager --------------------------------------------------------

const amText = read(ALERTMANAGER);
const am = wholeFile(ALERTMANAGER, amText);
checkSimpleYaml(ALERTMANAGER, amText);
expectMatch(ALERTMANAGER, am, /^route:$/m, 'root route');
expectMatch(ALERTMANAGER, am, /group_by: \[alertname, job, severity\]/, 'grouping basics');
expectMatch(ALERTMANAGER, am, /repeat_interval: 4h/, 'repeat interval');
expectMatch(ALERTMANAGER, am, /receiver: critical[\s\S]*?repeat_interval: 1h/, 'critical route repeats sooner');
expectMatch(ALERTMANAGER, am, /url_file: \/etc\/alertmanager\/secrets\/webhook-url/, 'receiver URL comes from a secret file');
expectMatch(ALERTMANAGER, am, /^inhibit_rules:$/m, 'inhibition rules');
expectMatch(ALERTMANAGER, am, /source_matchers:/, 'inhibition source matchers');
expectMatch(ALERTMANAGER, am, /target_matchers:/, 'inhibition target matchers');
expectAbsent(ALERTMANAGER, amText, /url:\s*https?:/, 'never inline the receiver URL');
assertNoSecretValues(ALERTMANAGER, amText);

// --- 5. Grafana provisioning and dashboards ---------------------------------

const dsText = read(DATASOURCES);
checkSimpleYaml(DATASOURCES, dsText);
expectMatch(DATASOURCES, wholeFile(DATASOURCES, dsText), /uid: prometheus/, 'datasource uid used by the dashboards');
expectMatch(DATASOURCES, wholeFile(DATASOURCES, dsText), /url: http:\/\/prometheus:9090/, 'datasource points at the compose Prometheus');

const provText = read(DASHBOARD_PROVISIONING);
checkSimpleYaml(DASHBOARD_PROVISIONING, provText);
expectMatch(DASHBOARD_PROVISIONING, wholeFile(DASHBOARD_PROVISIONING, provText), /path: \/var\/lib\/grafana\/dashboards/, 'dashboard provider path matches the compose mount');
expectMatch(DASHBOARD_PROVISIONING, wholeFile(DASHBOARD_PROVISIONING, provText), /allowUiUpdates: false/, 'the repo is the single source of truth');

for (const dashboard of DASHBOARDS) {
  const text = read(dashboard);
  if (text == null) continue;
  let parsed;
  try {
    parsed = JSON.parse(text);
  } catch (error) {
    continue; // already reported by dashboardExpressions
  }
  if (!parsed.uid || !parsed.title) fail(dashboard, 0, 'dashboard needs a uid and a title');
  if (!Array.isArray(parsed.panels) || parsed.panels.length < 5) fail(dashboard, 0, 'dashboard needs at least 5 panels');
  if (parsed.schemaVersion == null) fail(dashboard, 0, 'dashboard needs a schemaVersion');
}

// --- 6. Compose profile -----------------------------------------------------

const composeText = read(COMPOSE);
for (const [service, imageRe] of [
  ['prometheus', /image:\s*prom\/prometheus:v\d+\.\d+\.\d+/],
  ['alertmanager', /image:\s*prom\/alertmanager:v\d+\.\d+\.\d+/],
  ['grafana', /image:\s*grafana\/grafana:\d+\.\d+\.\d+/],
]) {
  const block = composeBlock(composeText, service);
  if (block == null) {
    fail(COMPOSE, 0, `missing ${service} service`);
    continue;
  }
  expectMatch(COMPOSE, block, /profiles: \["observability"\]/, `${service} is behind the observability profile`);
  expectMatch(COMPOSE, block, imageRe, `${service} image is pinned to an exact version`);
  expectAbsent(COMPOSE, block.text, /:latest\b/, `${service} must never use latest`);
  expectMatch(COMPOSE, block, /\$\{OBS_BIND:-127\.0\.0\.1\}:/, `${service} UI binds loopback by default`);
}
expectMatch(COMPOSE, composeBlock(composeText, 'prometheus'), /\.\/observability\/prometheus\/prometheus\.yml:\/etc\/prometheus\/prometheus\.yml:ro/, 'Prometheus config is mounted read-only');
expectMatch(COMPOSE, composeBlock(composeText, 'prometheus'), /\.\/observability\/prometheus\/alerts\.yml:\/etc\/prometheus\/rules\/alerts\.yml:ro/, 'alert rules are mounted read-only');
expectMatch(COMPOSE, composeBlock(composeText, 'prometheus'), /\$\{OBS_SECRETS_DIR:-\.\/observability\/secrets\}:\/etc\/prometheus\/secrets:ro/, 'scrape token dir is mounted read-only');
expectMatch(COMPOSE, composeBlock(composeText, 'alertmanager'), /\$\{OBS_SECRETS_DIR:-\.\/observability\/secrets\}:\/etc\/alertmanager\/secrets:ro/, 'receiver URL dir is mounted read-only');
expectMatch(COMPOSE, composeBlock(composeText, 'grafana'), /\.\/observability\/grafana\/provisioning:\/etc\/grafana\/provisioning:ro/, 'Grafana provisioning is mounted');
expectMatch(COMPOSE, composeBlock(composeText, 'grafana'), /\.\/observability\/grafana\/dashboards:\/var\/lib\/grafana\/dashboards:ro/, 'Grafana dashboards are mounted');
expectMatch(COMPOSE, composeBlock(composeText, 'grafana'), /GF_SECURITY_ADMIN_PASSWORD: \$\{GRAFANA_ADMIN_PASSWORD:-\}/, 'Grafana password is an env name only');
for (const volume of ['prometheus-data', 'alertmanager-data', 'grafana-data']) {
  expectMatch(COMPOSE, wholeFile(COMPOSE, composeText), new RegExp(`^  ${volume}:$`, 'm'), `${volume} named volume is declared`);
}

// --- 7. No credentials in the observability tree ----------------------------

for (const full of walk(path.join(repoRoot, OBS), () => true)) {
  const file = rel(full);
  const text = fs.readFileSync(full, 'utf8');
  assertNoSecretValues(file, text);
  if (file.endsWith('.yml')) checkSimpleYaml(file, text);
}

// --- 8. Wiring and runbook --------------------------------------------------

const docText = read(DOC);
const doc = wholeFile(DOC, docText);
if (docText == null) {
  fail(DOC, 0, 'missing observability runbook');
} else {
  for (const [re, message] of [
    [/^## 1\. What ships$/m, 'scope section'],
    [/^## 2\. Bring-up$/m, 'bring-up section'],
    [/^## 3\. Scrape authentication/m, 'scrape auth section'],
    [/^## 4\. Metric inventory$/m, 'metric inventory section'],
    [/^## 5\. Alert routing$/m, 'alert routing section'],
    [/^## 6\. Alert inventory$/m, 'alert inventory section'],
    [/^## 7\. Backup freshness metric$/m, 'backup freshness section'],
    [/^## 8\. Dashboards$/m, 'dashboards section'],
    [/^## 9\. Ops checklist$/m, 'ops checklist section'],
    [/^## 10\. Known gaps and follow-ups$/m, 'known gaps section'],
    [/^## 11\. Rollback$/m, 'rollback section'],
  ]) {
    expectMatch(DOC, doc, re, message);
  }
  expectMatch(DOC, doc, /PLATFORM_ADMIN/, 'the actuator matcher is documented');
  expectMatch(DOC, doc, /M2-01/, 'the sub-role consequence is documented');
  expectMatch(DOC, doc, /api:8080/, 'the internal scrape target is documented');
  expectMatch(DOC, doc, /api-token/, 'the scrape token file is documented');
  expectMatch(DOC, doc, /ALERT_WEBHOOK_URL/, 'the receiver env name is documented');
  expectMatch(DOC, doc, /webhook-url/, 'the receiver secret file is documented');
  expectMatch(DOC, doc, /node_exporter/, 'the textfile collector integration is documented');
  // Docs never rot: every metric and every alert name must be listed.
  for (const name of serverMetrics.keys()) {
    if (!docText.includes(name)) fail(DOC, 0, `metric ${name} is not documented in the inventory`);
  }
  for (const name of alertNames) {
    if (!docText.includes(name)) fail(DOC, 0, `alert ${name} is not documented in the alert inventory`);
  }
}

expectMatch('tools/gate_all.js', wholeFile('tools/gate_all.js', read('tools/gate_all.js')), /gate_observability\.js/, 'gate is wired into gate_all');
expectMatch('package.json', wholeFile('package.json', read('package.json')), /gate:observability/, 'gate has an npm script');
expectMatch('deploy/README.md', wholeFile('deploy/README.md', read('deploy/README.md')), /OBSERVABILITY\.md/, 'deploy README links the runbook');
expectMatch('.gitignore', wholeFile('.gitignore', read('.gitignore')), /^deploy\/observability\/secrets\/$/m, 'the secrets dir is gitignored');

// --- output ----------------------------------------------------------------

if (jsonMode) {
  process.stdout.write(JSON.stringify(findings, null, 2) + '\n');
} else if (findings.length === 0) {
  console.log(
    `observability gate: PASS (${serverMetrics.size} server metrics, ${opsMetrics.size} ops metrics, ` +
      `${alertNames.length} alerts, metric references all real, images pinned, no credentials)`,
  );
} else {
  console.log(`observability gate: ${findings.length} finding(s)`);
  for (const finding of findings) {
    console.log(`  ${finding.file}:${finding.line}  ${finding.text}`);
  }
}
process.exit(findings.length === 0 ? 0 : 1);
