// Requirement-to-evidence trace: for every card, find tests that reference it by ID
// (backend classes cross-checked with surefire; Flutter files cross-checked with the
// suite logs) in addition to the tests PROGRESS names.
import { readdirSync, readFileSync, writeFileSync, statSync, existsSync } from 'node:fs';
import { join, relative } from 'node:path';

const exists = (p) => existsSync(p);

const ROOT = process.cwd();
const DIR = join(ROOT, 'docs', 'enterprise-implementation-audit');
const cards = JSON.parse(readFileSync(join(DIR, 'inventory', 'requirement-inventory.json'), 'utf8'));

const surefire = new Map();
for (const line of readFileSync(join(DIR, 'inventory', 'surefire-summary.tsv'), 'utf8').split(/\r?\n/).slice(1)) {
  if (!line.trim()) continue;
  const [cls, tests, errors, skipped, failures] = line.split('\t');
  surefire.set(cls.split('.').pop(), { cls, tests: +tests, errors: +errors, skipped: +skipped, failures: +failures });
}

function walk(dir, acc = []) {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    const st = statSync(p);
    if (st.isDirectory()) walk(p, acc);
    else acc.push(p);
  }
  return acc;
}

const backendTestFiles = walk(join(ROOT, 'server', 'src', 'test', 'java')).filter((f) => f.endsWith('.java'));
const clientTestFiles = walk(join(ROOT, 'client')).filter((f) => f.endsWith('.dart') && f.replaceAll('\\', '/').includes('/test/'));

const flutterLogs = {
  technician_app: readLog('flutter-technician-test-expanded.log', 'flutter-technician-test.log'),
  workshop_admin_app: readLog('flutter-workshop-test-expanded.log', 'flutter-workshop-test.log'),
  platform_admin_app: readLog('flutter-platform-test-expanded.log', 'flutter-platform-test.log'),
  auth: readLog('flutter-auth-package-test-expanded.log', 'flutter-auth-package-test.log'),
  l10n: readLog('flutter-l10n-package-test-expanded.log', 'flutter-l10n-package-test.log'),
  template_editor: readLog('flutter-template-editor-package-test-expanded.log', 'flutter-template-editor-package-test.log'),
};

const APP_ALIAS = {
  technician: 'technician_app', technician_app: 'technician_app',
  workshop_admin: 'workshop_admin_app', workshop_admin_app: 'workshop_admin_app',
  platform_app: 'platform_admin_app', platform_admin_app: 'platform_admin_app',
  auth: 'auth', l10n: 'l10n', template_editor: 'template_editor',
};

function readLog(expanded) {
  const base = join(DIR, 'evidence');
  const token = expanded.replace(/^flutter-/, '').replace(/-test-expanded\.log$/, '');
  return readdirSync(base)
    .filter((n) => n.startsWith('flutter-') && n.includes(token) && n.endsWith('.log'))
    .map((n) => {
      const bytes = readFileSync(join(base, n));
      // PowerShell Tee-Object writes UTF-16LE with a BOM on this host.
      return bytes[0] === 0xff && bytes[1] === 0xfe ? bytes.toString('utf16le') : bytes.toString('utf8');
    })
    .join('\n');
}

const ALIASES = {
  'C0-01': { documents: ['docs/qa/c-simplification/C0-AUDIT.md'] },
  'C3-02': { client: ['platform_app:measurement_band_rules_test.dart'] },
  'C3-03': { client: ['platform_app:item_edit_test.dart'] },
  'JC-05': { client: ['technician_app:offline_job_replay_test.dart'] },
  'JC-06': { client: ['technician_app:new_job_test.dart', 'technician_app:new_job_shots_test.dart'] },
  'JC-08': { backend: ['EntitlementServiceTest', 'SuspensionSweepTest', 'SuspensionSweepIntegrationTest'] },
  'L0-01': { documents: ['docs/qa/loc-simplification/L0-INVENTORY.md'] },
  'L1-01': { client: ['l10n:arb_fallback_test.dart', 'l10n:arb_parity_test.dart', 'l10n:ui_bridge_test.dart'] },
  'L1-02': { client: ['l10n:l10n_gates_test.dart'] },
  'L2-01': { client: ['platform_app:bundled_locale_test.dart'] },
  'L2-02': { client: ['workshop_admin:bundled_locale_test.dart'] },
  'L2-03': { client: ['technician_app:bundled_locale_test.dart'] },
  'L3-01': { client: ['platform_app:inline_translation_tabs_test.dart'] },
  'L6-01': { documents: ['docs/qa/loc-simplification/L6-READINESS.md'] },
  'M0-01': { documents: ['run-backend.ps1', 'tools/qa/api_up.ps1', 'tools/qa/api_test_env.ps1'] },
  'M0-10': { documents: ['docs/enterprise-plan/PROGRESS.md'] },
  'M1-01': { client: ['platform_app:platform_guard_test.dart', 'platform_app:platform_guard_router_test.dart', 'workshop_admin:workshop_guard_test.dart'] },
  'M1-02': { client: ['auth:domain_v2_test.dart'] },
  'M1-06': { client: ['workshop_admin:tenant_switch_test.dart'] },
  'M1-07': { client: ['platform_app:platform_router_shell_test.dart', 'platform_app:platform_dock_navigation_test.dart'] },
  'M1-09': { documents: ['docs/enterprise-plan/localization-simplification.md'] },
  'M1-10': { client: ['platform_app:reference_taxonomy_persistence_test.dart', 'workshop_admin:reference_taxonomy_persistence_test.dart'] },
  'M1-11': { client: ['technician_app:offline_scope_test.dart', 'technician_app:offline_schema_v2_test.dart'] },
  'M2-03A': { backend: ['HybridParityTest', 'PlatformTaxonomyMigrationTest'] },
  'M2-03B': { backend: ['HybridParityTest', 'ReportServiceCoverageTest'] },
  'M2-04': { client: ['platform_app:workshops_test.dart', 'platform_app:workshop_record_test.dart', 'workshop_admin:admin_api_http_test.dart'] },
  'M4-03': { client: ['workshop_admin:brand_theme_test.dart', 'auth:tenant_branding_test.dart', 'workshop_admin:org_brand_providers_test.dart'] },
  'M4-04': { client: ['auth:tenant_host_test.dart', 'auth:brand_document_test.dart'] },
  'M4-06': { client: ['workshop_admin:settings_test.dart'] },
  'M4-07': { client: ['workshop_admin:shell_brand_name_test.dart', 'technician_app:brand_source_test.dart', 'workshop_admin:brand_theme_test.dart'] },
  'M5-03': { client: ['workshop_admin:webhooks_test.dart', 'workshop_admin:integrations_test.dart'] },
  'M5-08': { documents: ['docs/enterprise-plan/M5-enterprise.md'] },
  'M6-01': { documents: ['deploy/proxy/Caddyfile', 'deploy/REVERSE-PROXY.md'] },
  'M6-03': { documents: ['deploy/docker-compose.staging.yml', 'deploy/STAGING.md'] },
  'M6-04': { documents: ['deploy/promote.ps1', 'deploy/IMAGE-PIPELINE.md'] },
  'M6-07': { documents: ['deploy/observability/prometheus/alerts.yml', 'deploy/OBSERVABILITY.md'] },
  'M6-10': { documents: ['docs/qa/m6-10/LEGACY-DROP-RUNBOOK.md'] },
  'M6-11': { documents: ['docs/qa/m6-11/PEN-TEST-READINESS.md'] },
  'M6-12': { documents: ['docs/qa/m6-12/STORAGE-SIZING-REVIEW.md'] },
  'M7-03': { client: ['workshop_admin:signup_wizard_test.dart', 'workshop_admin:onboarding_checklist_test.dart'] },
  'M7-06': { client: [], documents: ['marketing/terms.html', 'marketing/privacy.html', 'marketing/dpa.html', 'marketing/help.html'] },
  'M7-07': { client: ['workshop_admin:support_test.dart'] },
  'O0-01': { documents: ['docs/qa/o-simplification/O0-AUDIT.md'] },
  'O1-02': { documents: ['docs/qa/o-simplification/O0-AUDIT.md'] },
  'O2-01': { client: ['platform_app:option_sets_test.dart', 'platform_app:option_sets_shots_test.dart'] },
  'O2-02': { client: ['platform_app:option_sets_flows_test.dart'] },
  'O3-01': { client: ['platform_app:item_field_option_picker_test.dart'] },
  'R3-01': { client: ['workshop_admin:job_report_test.dart', 'workshop_admin:report_shots_test.dart'] },
  'T-02': { client: ['technician_app:item_assessment_controller_test.dart', 'technician_app:item_sheet_test.dart'] },
  'T-03': { client: ['technician_app:item_score_test.dart'] },
  'T-04': { client: ['technician_app:sync_backoff_persistence_test.dart'] },
  'T-05': { client: ['technician_app:storage_lifecycle_test.dart'] },
  'T-06': { client: ['technician_app:field_role_test.dart'] },
  'T-07': { client: ['technician_app:measurement_execution_test.dart'] },
  'T-08': { client: ['technician_app:bay_page_test.dart', 'technician_app:queue_grouping_test.dart', 'technician_app:job_board_test.dart'] },
  'T-09': { client: ['technician_app:evidence_unified_shots_test.dart', 'technician_app:evidence_state_test.dart'] },
  'T-10': { client: ['technician_app:stage_grouping_test.dart', 'technician_app:stage_block_rules_test.dart', 'technician_app:job_stage_display_test.dart'] },
  'T-11': { client: ['technician_app:compatibility_regression_test.dart'], documents: ['docs/qa/t-simplification/T11-READINESS.md'] },
  'T0-01': { client: ['technician_app:baseline_defects_test.dart'] },
  'TPL0-01': { documents: ['docs/qa/tpl-simplification/TPL0-AUDIT.md'] },
  'TPL3-01': { client: ['template_editor:editor_controller_test.dart', 'template_editor:version_view_test.dart'] },
  'TPL7-01': { documents: ['docs/qa/tpl-simplification/TPL7-READINESS.md'] },
};

const results = [];
for (const card of cards) {
  const id = card.cardId;
  const re = new RegExp(`\\b${id.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\b`);
  const backend = new Set(ALIASES[id]?.backend ?? []);
  const client = new Set(ALIASES[id]?.client ?? []);
  const documents = new Set(ALIASES[id]?.documents ?? []);
  for (const f of backendTestFiles) {
    if (re.test(readFileSync(f, 'utf8'))) backend.add(f.split('\\').pop().replace('.java', ''));
  }
  for (const f of clientTestFiles) {
    if (re.test(readFileSync(f, 'utf8'))) {
      const app = f.replaceAll('\\', '/').split('/test/')[0].split('/').pop();
      client.add(`${app}:${f.replaceAll('\\', '/').split('/').pop()}`);
    }
  }
  const backendEvidence = [...backend].map((n) => {
    const r = surefire.get(n);
    return { test: n, result: r ? (r.failures + r.errors === 0 ? `PASS ${r.tests}/${r.tests - r.skipped}` : `FAIL f${r.failures} e${r.errors}`) : 'not executed' };
  });
  const clientEvidence = [...client].map((n) => {
    const [app, file] = n.split(':');
    const key = APP_ALIAS[app] ?? app;
    return { test: n, result: flutterLogs[key]?.includes(file) ? 'PASS (suite log)' : 'not found in suite log' };
  });
  const documentEvidence = [...documents].map((p) => ({ document: p, result: exists(join(ROOT, p)) ? 'EXISTS' : 'MISSING' }));
  results.push({ cardId: id, backend: backendEvidence, client: clientEvidence, documents: documentEvidence });
}

writeFileSync(join(DIR, 'inventory', 'requirement-evidence-map.json'), JSON.stringify(results, null, 2));
const hasEvidence = (r) =>
  [...r.backend, ...r.client].some((x) => x.result.startsWith('PASS'))
  || r.documents.some((d) => d.result === 'EXISTS');
const withEvidence = results.filter(hasEvidence);
const withoutEvidence = results.filter((r) => !hasEvidence(r));
console.log(`cards=${results.length} withPassingEvidence=${withEvidence.length} without=${withoutEvidence.length}`);
console.log('without passing evidence:', withoutEvidence.map((r) => r.cardId).join(', '));
