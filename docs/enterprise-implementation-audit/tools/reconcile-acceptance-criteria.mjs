// Reconciles every extracted acceptance criterion with the card classifications.
// This is a roll-up: an AC inherits the aggregate evidence state of the cards that
// own it, not an individual hand-read proof (see the caveat in the output document).
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const ROOT = process.cwd();
const DIR = join(ROOT, 'docs', 'enterprise-implementation-audit');
const acs = JSON.parse(readFileSync(join(DIR, 'inventory', 'acceptance-criteria.json'), 'utf8'));
const cards = JSON.parse(readFileSync(join(DIR, 'inventory', 'requirement-inventory.json'), 'utf8'));
const classifications = JSON.parse(readFileSync(join(DIR, 'inventory', 'classifications.json'), 'utf8'));

const WORST = ['CONTRADICTS_APPROVED_DECISION', 'IMPLEMENTED_BUT_BROKEN', 'NOT_IMPLEMENTED',
  'PARTIALLY_IMPLEMENTED', 'BLOCKED_BY_EXTERNAL_DEPENDENCY', 'BLOCKED_BY_TEST_INFRASTRUCTURE',
  'IMPLEMENTED_BUT_RUNTIME_UNVERIFIED', 'REQUIRES_FOUNDER_DECISION', 'DEFERRED_BY_APPROVED_DECISION',
  'SUPERSEDED', 'VERIFIED_COMPLETE'];
const rank = (c) => (WORST.includes(c) ? WORST.indexOf(c) : WORST.length);
const prefixOf = (cardId) => cardId.match(/^([A-Z]+)/)?.[1] ?? '';

const CARD_RE = /(?:M[0-7]|JC|L[0-6]|O[0-7]|C[0-8]|R[0-5]|TPL[0-7]|T(?:[0-9])?)-\d{2}[AB]?/g;

const GATE_STATUS = {};
for (const id of ['S2','S3','T1','T2','T3','T4','B2','W2','LC1','LC2','LC3','LC4','LC5','LC6','LC7','LC8']) GATE_STATUS[id] = 'GATE_DONE';
for (const id of ['S5','W1','O2','O4','P2','L3','B4']) GATE_STATUS[id] = 'GATE_PARTIAL';

const rows = [];
for (const ac of acs) {
  if (ac.source.includes('GO-LIVE-GATE')) {
    const gateId = ac.criterion.match(/^(LC[0-9]|[SOTBWLRP][0-9])/)?.[1];
    rows.push({ ...ac, kind: 'GATE', disposition: GATE_STATUS[gateId] ?? 'GATE_PENDING', cards: [] });
    continue;
  }
  const explicitlyNamed = [...new Set(ac.criterion.match(CARD_RE) ?? [])]
    .filter((id) => cards.some((c) => c.cardId === id));
  const moduleMatch = ac.source.match(/\/(M[0-7])-/);
  let owned = [];
  if (moduleMatch) {
    owned = cards.filter((c) => c.cardId.startsWith(moduleMatch[1] + '-')).map((c) => c.cardId);
  } else {
    const docKey = ac.source.includes('localization') ? 'L'
      : ac.source.includes('option-sets') ? 'O'
      : ac.source.includes('categories-items') ? 'C'
      : ac.source.includes('templates-redesign') ? 'TPL'
      : ac.source.includes('reports-documents') ? 'R'
      : ac.source.includes('technician-redesign') ? 'T'
      : ac.source.includes('technician-job-creation') ? 'JC'
      : null;
    if (docKey) owned = cards.filter((c) => prefixOf(c.cardId) === docKey).map((c) => c.cardId);
  }
  const ids = explicitlyNamed.length ? explicitlyNamed : owned;
  if (!ids.length) {
    rows.push({ ...ac, kind: 'PLAN', disposition: ac.source.includes('START-HERE') ? 'FOUNDER_ACTION' : 'UNMAPPED', cards: [] });
    continue;
  }
  const classes = ids.map((id) => classifications[id]?.classification ?? 'PENDING');
  const worst = [...classes].sort((a, b) => rank(a) - rank(b))[0] ?? 'PENDING';
  rows.push({ ...ac, kind: 'PLAN', disposition: worst, cards: ids, classes });
}

writeFileSync(join(DIR, 'inventory', 'acceptance-criteria-reconciliation.json'), JSON.stringify(rows, null, 2));
const counts = {};
for (const r of rows) counts[r.disposition] = (counts[r.disposition] ?? 0) + 1;
console.log(JSON.stringify(counts, null, 2));

const lines = ['# Acceptance Criteria Reconciliation (roll-up)', '',
  `All ${rows.length} explicit acceptance criteria extracted from the plan, mapped to the`,
  'classified requirement cards that own them. This is an aggregate disposition per AC',
  '(worst state among its owning cards), not an individual hand-read proof; the module',
  'audits carry the criterion-level detail. `GATE_DONE`/`GATE_PENDING` are the GO-LIVE',
  'gate rows by their recorded evidence; `FOUNDER_ACTION` items are founder-only tasks,',
  'not software requirements.', '',
  '| AC | Section | Disposition | Cards | Criterion |', '|---|---|---|---|---|'];
for (const r of rows) {
  const criterion = r.criterion.replaceAll('|', '/').slice(0, 160);
  lines.push(`| ${r.id} | ${(r.section || r.kind).replaceAll('|', '/')} | ${r.disposition} | ${r.cards.join(', ') || '-'} | ${criterion} |`);
}
writeFileSync(join(DIR, 'inventory', 'acceptance-criteria-reconciliation.md'), lines.join('\n'));
