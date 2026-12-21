// Extracts explicit acceptance criteria (checklist boxes and GO-LIVE gate rows)
// from every enterprise-plan document into JSON + CSV.
import { readdirSync, readFileSync, writeFileSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const ROOT = process.cwd();
const PLAN = join(ROOT, 'docs', 'enterprise-plan');
const OUT = join(ROOT, 'docs', 'enterprise-implementation-audit', 'inventory');

function listMd(dir) {
  const out = [];
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) out.push(...listMd(p));
    else if (name.endsWith('.md')) out.push(p);
  }
  return out;
}

const rows = [];
let n = 0;
for (const file of listMd(PLAN)) {
  const rel = relative(ROOT, file).replaceAll('\\', '/');
  const lines = readFileSync(file, 'utf8').split(/\r?\n/);
  let heading = '';
  lines.forEach((line, i) => {
    if (/^#{1,4}\s/.test(line)) heading = line.replace(/^#+\s*/, '').trim();
    // Checklist boxes: split a line into individual criteria.
    if (line.includes('\u2610')) {
      for (const part of line.split('\u2610').map((p) => p.trim()).filter(Boolean)) {
        n += 1;
        rows.push({ id: `AC-${String(n).padStart(4, '0')}`, source: `${rel}:${i + 1}`, section: heading, criterion: part });
      }
    }
  });
}

// GO-LIVE gate rows are acceptance criteria too.
const gate = readFileSync(join(PLAN, 'GO-LIVE-GATE.md'), 'utf8').split(/\r?\n/);
gate.forEach((line, i) => {
  if (!line.trim().startsWith('|')) return;
  const cells = line.split('|').map((c) => c.trim());
  if (!/^(?:LC|[SOTBWLRP])[0-9]$/.test(cells[1] ?? '')) return;
  n += 1;
  rows.push({
    id: `AC-${String(n).padStart(4, '0')}`,
    source: `docs/enterprise-plan/GO-LIVE-GATE.md:${i + 1}`,
    section: 'GO-LIVE gate',
    criterion: `${cells[1]} ${cells[2]} - owner ${cells[3]} - evidence: ${cells[4]}`,
  });
});

writeFileSync(join(OUT, 'acceptance-criteria.json'), JSON.stringify(rows, null, 2));
const header = 'id,section,criterion,source';
const csv = rows.map((r) => [r.id, r.section, r.criterion, r.source].map((v) => `"${String(v).replaceAll('"', '""')}"`).join(','));
writeFileSync(join(OUT, 'acceptance-criteria.csv'), [header, ...csv].join('\n'));
console.log(`${rows.length} acceptance criteria extracted`);
