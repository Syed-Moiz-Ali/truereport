// Extracts the enterprise requirement inventory (card-level) from the plan docs
// and the live PROGRESS tracker. Read-only; writes only into the audit folder.
import { readdirSync, readFileSync, writeFileSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';
import { execSync } from 'node:child_process';

const ROOT = process.cwd();
const PLAN_DIR = join(ROOT, 'docs', 'enterprise-plan');
const OUT_DIR = join(ROOT, 'docs', 'enterprise-implementation-audit', 'inventory');

const CARD = '(?:M[0-7]|JC|L[0-6]|O[0-7]|C[0-8]|R[0-5]|TPL[0-7]|T(?:[0-9])?)-[0-9]{2}[AB]?';
const CARD_RE = new RegExp(`\\b(${CARD})\\b`, 'g');
const CARD_EXACT = new RegExp(`^${CARD}$`);

function listMd(dir) {
  const out = [];
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    const st = statSync(p);
    if (st.isDirectory()) out.push(...listMd(p));
    else if (name.endsWith('.md')) out.push(p);
  }
  return out;
}

// 1) Every card mention in every plan doc, plus table-row context.
const cards = new Map();
function add(id, patch) {
  const cur = cards.get(id) ?? {
    cardId: id,
    sources: [],
    titles: [],
    dependencies: [],
    notes: [],
    statusInProgress: null,
    milestone: null,
  };
  Object.assign(cur, patch.merge ? mergeObj(cur, patch) : patch);
  cards.set(id, cur);
  return cur;
}
function mergeObj(cur, patch) {
  const out = {};
  for (const k of ['sources', 'titles', 'dependencies', 'notes']) {
    const merged = [...(cur[k] ?? []), ...(patch[k] ?? [])];
    out[k] = [...new Set(merged)];
  }
  return out;
}

const files = listMd(PLAN_DIR).filter((f) => !f.endsWith('PROGRESS.md'));
for (const file of files) {
  const rel = relative(ROOT, file).replaceAll('\\', '/');
  const lines = readFileSync(file, 'utf8').split(/\r?\n/);
  lines.forEach((line, i) => {
    const ids = [...new Set([...line.matchAll(CARD_RE)].map((m) => m[1]))];
    if (!ids.length) return;
    const isTableRow = line.trim().startsWith('|');
    const cells = isTableRow ? line.split('|').map((c) => c.trim()) : [];
    for (const id of ids) {
      const entry = cards.get(id) ?? add(id, {});
      entry.sources = [...new Set([...entry.sources, `${rel}:${i + 1}`])];
      if (cells.length > 2 && cells[1] === id) {
        // card table row: | ID | Module/Phase | Title | Depends | Notes |
        if (cells[3] && cells[3] !== '—' && cells[3] !== '-' && cells[3] !== '') entry.dependencies.push(cells[3]);
        if (cells[2]) entry.titles.push(cells[2]);
        if (cells[5]) entry.notes.push(cells[5]);
      } else if (cells.length > 2 && cells.some((c) => c === id) === false) {
        // mentioned inside another row's text
      }
    }
  });
}

// 2) PROGRESS.md card table rows: status, branch, notes.
const progress = readFileSync(join(PLAN_DIR, 'PROGRESS.md'), 'utf8').split(/\r?\n/);
progress.forEach((line, i) => {
  if (!line.trim().startsWith('|')) return;
  const cells = line.split('|').map((c) => c.trim());
  const id = cells[1];
  if (!id || !CARD_EXACT.test(id)) return;
  const entry = cards.get(id) ?? add(id, {});
  entry.statusInProgress = cells[5] ?? '';
  entry.branch = cells[6] ?? '';
  entry.notes = [...new Set([...entry.notes, (cells[10] ?? '').slice(0, 2000)])];
  entry.sources = [...new Set([...entry.sources, `docs/enterprise-plan/PROGRESS.md:${i + 1}`])];
});

// 3) Milestone derived from the id prefix.
for (const entry of cards.values()) {
  const m = entry.cardId.match(/^([A-Z]+[0-9]?)/);
  entry.milestone = m ? m[1].replace(/-$/, '') : 'UNKNOWN';
}

// 4) Git branch + merged-into-main state.
const branches = execSync('git branch --no-color', { cwd: ROOT, encoding: 'utf8' })
  .split(/\r?\n/)
  .map((b) => b.replace(/^\*?\s+/, '').trim())
  .filter(Boolean);
const merged = new Set(
  execSync('git branch --merged main --no-color', { cwd: ROOT, encoding: 'utf8' })
    .split(/\r?\n/)
    .map((b) => b.replace(/^\*?\s+/, '').trim())
    .filter(Boolean),
);
for (const entry of cards.values()) {
  const slug = entry.cardId.toLowerCase().replace(/[^a-z0-9]+/g, '-');
  const branch = branches.find((b) => b.startsWith(`feat/${slug}-`) || b === `feat/${slug}`);
  if (branch) {
    entry.branchOnDisk = branch;
    entry.mergedIntoMain = merged.has(branch);
  } else {
    entry.branchOnDisk = null;
    entry.mergedIntoMain = null;
  }
}

const list = [...cards.values()].sort((a, b) => a.cardId.localeCompare(b.cardId));
writeFileSync(join(OUT_DIR, 'requirement-inventory.json'), JSON.stringify(list, null, 2));
const header = 'cardId,initiative,titles,dependencies,progressStatus,branch,mergedIntoMain,sourceCount';
const rows = list.map((c) =>
  [c.cardId, c.milestone, (c.titles[0] ?? '').replaceAll(',', ';'), c.dependencies.join('; ').replaceAll(',', ';'),
    (c.statusInProgress ?? '').replaceAll(',', ';'), c.branchOnDisk ?? '', String(c.mergedIntoMain ?? ''), c.sources.length].join(','),
);
writeFileSync(join(OUT_DIR, 'requirement-inventory.csv'), [header, ...rows].join('\n'));
console.log(`cards=${list.length} written to ${relative(ROOT, OUT_DIR)}`);
console.log(list.map((c) => `${c.cardId}\t${c.statusInProgress ?? '-'}\t${c.branchOnDisk ?? '-'}\t${c.mergedIntoMain ?? '-'}`).join('\n'));
