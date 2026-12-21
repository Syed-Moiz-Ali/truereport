// Renders the card-level requirement inventory into Markdown.
// Reads inventory/requirement-inventory.json + inventory/classifications.json.
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const ROOT = process.cwd();
const DIR = join(ROOT, 'docs', 'enterprise-implementation-audit');
const cards = JSON.parse(readFileSync(join(DIR, 'inventory', 'requirement-inventory.json'), 'utf8'));
const classifications = JSON.parse(readFileSync(join(DIR, 'inventory', 'classifications.json'), 'utf8'));

const byInitiative = new Map();
for (const card of cards) {
  const key = card.milestone;
  if (!byInitiative.has(key)) byInitiative.set(key, []);
  byInitiative.get(key).push(card);
}

const counts = {};
for (const card of cards) {
  const c = classifications[card.cardId]?.classification ?? 'PENDING';
  counts[c] = (counts[c] ?? 0) + 1;
}

const lines = [];
lines.push('# 01 - Complete Requirement Inventory (card level)');
lines.push('');
lines.push(`Source: every document under \`docs/enterprise-plan/\` (${cards.length} requirement cards).`);
lines.push('Machine-readable: `inventory/requirement-inventory.json` / `.csv`.');
lines.push('');
lines.push('Each card is a requirement unit; the module audits break cards into their');
lines.push('acceptance criteria. Classification vocabulary is the one in the audit brief.');
lines.push('');
lines.push('## Classification summary');
lines.push('');
lines.push('| Classification | Cards |');
lines.push('|---|---|');
for (const [k, v] of Object.entries(counts).sort((a, b) => b[1] - a[1])) lines.push(`| ${k} | ${v} |`);
lines.push('');
for (const [initiative, list] of [...byInitiative.entries()].sort((a, b) => a[0].localeCompare(b[0]))) {
  lines.push(`## ${initiative} (${list.length})`);
  lines.push('');
  lines.push('| Card | Title | PROGRESS status | Classification | Source documents |');
  lines.push('|---|---|---|---|---|');
  for (const card of list.sort((a, b) => a.cardId.localeCompare(b.cardId))) {
    const title = (card.titles[0] ?? '').replaceAll('|', '/').slice(0, 90);
    const status = (card.statusInProgress ?? '-').replaceAll('|', '/');
    const klass = classifications[card.cardId]?.classification ?? 'PENDING';
    const docs = [...new Set(card.sources.map((s) => s.replace(/:\d+$/, '')))].join('<br>');
    lines.push(`| ${card.cardId} | ${title} | ${status} | ${klass} | ${docs} |`);
  }
  lines.push('');
}
writeFileSync(join(DIR, '01-COMPLETE-REQUIREMENT-INVENTORY.md'), lines.join('\n'));
console.log(`01-COMPLETE-REQUIREMENT-INVENTORY.md written (${cards.length} cards)`);
