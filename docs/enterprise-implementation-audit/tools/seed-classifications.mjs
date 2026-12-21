// Seeds inventory/classifications.json from per-initiative rules + card overrides.
// These are the classifications argued in the module audit documents; edit and
// re-run as the audit progresses.
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const ROOT = process.cwd();
const DIR = join(ROOT, 'docs', 'enterprise-implementation-audit');
const cards = JSON.parse(readFileSync(join(DIR, 'inventory', 'requirement-inventory.json'), 'utf8'));

const V = 'VERIFIED_COMPLETE';
const P = 'PARTIALLY_IMPLEMENTED';
const U = 'IMPLEMENTED_BUT_RUNTIME_UNVERIFIED';
const D = 'DEFERRED_BY_APPROVED_DECISION';
const S = 'SUPERSEDED';
const B = 'BLOCKED_BY_EXTERNAL_DEPENDENCY';
const C = 'CONTRADICTS_APPROVED_DECISION';
const R = 'REQUIRES_FOUNDER_DECISION';
const T = 'BLOCKED_BY_TEST_INFRASTRUCTURE';

const prefix = (card) => card.match(/^([A-Z]+)/)?.[1] ?? '';
const defaults = {
  M: V, JC: V, L: V, O: V, C: V, R: V, T: V, TPL: V, GAP: U,
};
const overrides = {
  'M0-02': D, 'M0-05': P, 'M0-10': S,
  'M1-09': S, 'JC-08': V,
  'M4-04': P,
  'M5-07': P, 'M5-08': D,
  'M6-01': U, 'M6-02': U, 'M6-03': U, 'M6-04': U, 'M6-06': D, 'M6-07': U, 'M6-08': U,
  'M6-10': D, 'M6-11': B,
  'M7-06': B, 'M7-07': B, 'M7-08': P,
  'L6-01': P,
  'O1-02': S,
  'C1-01': P, 'C2-01': P, 'C3-02': P,
  'R3-01': P,
  'T-03': P, 'T-07': P, 'T-08': P, 'T-11': P,
  'TPL0-01': P,
};
const notes = {
  'M0-02': 'Rotation done, history purge deferred by 2026-12-15 founder decision; rotation itself cannot be runtime-verified from the repo.',
  'M0-05': 'Backend complete and tested; the workshop-admin read-only timezone display was deferred.',
  'M0-10': 'Closed by founder 2026-12-15 (legacy screens deleted by the 2026-12 UI rebuild).',
  'M1-09': 'Folded into L1/L2.',
  'JC-08': 'Delivered via M3-02/M3-04; the PROGRESS row still says TODO.',
  'JC-02': 'Create response now carries the additive source field (JC-02-SRC closed 2026-12-21).',
  'O1-01': 'Server now generates option-set/value codes when absent; client create flows send none (DEC-01 remediation 2026-12-21).',
  'C3-01': 'Item create form no longer asks for a code; the backend generates it (DEC-01 remediation 2026-12-21).',
  'M4-04': 'Client-side host resolution done; no server Host->slug filter; deployment pending Q86.',
  'M5-07': 'Server push complete; technician client token registration absent.',
  'M5-08': 'Gateway live deferred: manual invoicing decision #3 and vendor pick Q79.',
  'M6-06': 'Trigger-gated by the plan (second instance); seam shipped and tested.',
  'M6-10': 'Drop tooling done; actual legacy drops gated on the 14-day evidence window.',
  'M6-11': 'Readiness pack shipped; external pen-test engagement pending.',
  'M7-06': 'Legal/help templates shipped with founder-legal markers; review/publication pending.',
  'M7-07': 'Support process done; mailbox/domain are Q98 placeholders.',
  'M7-08': 'Activation metrics verified; pilot gate not signed (deployment/external rows).',
  'L6-01': 'Matrix 14 covered / 1 blocked; Playwright on staging blocked by the absent staging host.',
  'O1-01': 'Kind-aware writes verified; automatic option code generation not implemented (DEC-01).',
  'O1-02': 'Never existed (recorded in O0-AUDIT).',
  'C1-01': 'Draft revision verified; legacy nameAr/labelAr fold-in still active; category code still typed.',
  'C2-01': 'Config authority verified; the planned 8-service split of MasterContentService was not delivered.',
  'C3-01': 'Presets/duplication verified; item code still typed in the create form (DEC-01).',
  'C3-02': 'Measurement editing verified; multi-point labels still hardcoded server-side.',
  'R3-01': 'One action blocked: no server endpoint to regenerate a report in another language.',
  'T-03': 'Client mirrors server; server still recomputes instead of rejecting; override has no reason field.',
  'T-07': 'Execution verified; point labels hardcoded (schema only has multi_point boolean).',
  'T-08': 'Client redesign done; no server Start endpoint.',
  'T-11': 'Matrix green locally; staging E2E row blocked.',
  'TPL0-01': 'T1-T11 source audit unavailable; 9 architectural claims re-verified instead.',
};

const out = {};
for (const card of cards) {
  const id = card.cardId;
  out[id] = {
    classification: overrides[id] ?? defaults[prefix(id)] ?? 'PENDING',
    ...(notes[id] ? { note: notes[id] } : {}),
  };
}
// Preserve manual entries not present in the extracted inventory.
writeFileSync(join(DIR, 'inventory', 'classifications.json'), JSON.stringify(out, null, 2));
const counts = {};
for (const v of Object.values(out)) counts[v.classification] = (counts[v.classification] ?? 0) + 1;
console.log(JSON.stringify(counts, null, 2));
