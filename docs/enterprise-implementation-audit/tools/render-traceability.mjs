// Builds the card traceability matrix: card -> named tests in PROGRESS -> surefire result at HEAD.
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const ROOT = process.cwd();
const DIR = join(ROOT, 'docs', 'enterprise-implementation-audit');
const progress = readFileSync(join(ROOT, 'docs', 'enterprise-plan', 'PROGRESS.md'), 'utf8').split(/\r?\n/);
const surefire = new Map();
for (const line of readFileSync(join(DIR, 'inventory', 'surefire-summary.tsv'), 'utf8').split(/\r?\n/).slice(1)) {
  if (!line.trim()) continue;
  const [cls, tests, errors, skipped, failures] = line.split('\t');
  surefire.set(cls.split('.').pop(), { cls, tests: +tests, errors: +errors, skipped: +skipped, failures: +failures });
}

const CARD = /^(?:M[0-7]|JC|L[0-6]|O[0-7]|C[0-8]|R[0-5]|TPL[0-7]|T(?:[0-9])?|GAP)-\d{2}[AB]?$/;
const cards = [];
for (const line of progress) {
  if (!line.trim().startsWith('|')) continue;
  const cells = line.split('|').map((c) => c.trim());
  const id = cells[1];
  if (!id || !CARD.test(id)) continue;
  const status = cells[5] ?? '';
  const verifiedBy = cells[9] ?? '';
  const named = [...new Set([...verifiedBy.matchAll(/\b([A-Z][A-Za-z0-9]+Test)\b/g)].map((m) => m[1]))];
  const matched = named.map((n) => ({ name: n, result: surefire.get(n) ?? null }));
  cards.push({ id, status, named: matched });
}

const lines = [];
lines.push('# 02 - Enterprise Card Traceability Matrix');
lines.push('');
lines.push('Card -> the tests the tracker itself names -> the result of those tests at HEAD');
lines.push('(`mvn -B verify` on 2026-12-21, 277 backend test classes; Flutter suite counts in 22).');
lines.push('`not run` means the named test is a Flutter/widget test or does not exist under that name.');
lines.push('');
lines.push('| Card | Tracker status | Named test | Backend result at HEAD |');
lines.push('|---|---|---|---|');
for (const card of cards) {
  if (!card.named.length) {
    lines.push(`| ${card.id} | ${card.status.replaceAll('|', '/')} | - | - |`);
    continue;
  }
  for (const { name, result } of card.named) {
    const verdict = result
      ? `${result.tests} run / ${result.failures} fail / ${result.errors} err / ${result.skipped} skip`
      : 'not a backend test (Flutter or unexecuted)';
    lines.push(`| ${card.id} | ${card.status.replaceAll('|', '/')} | ${name} | ${verdict} |`);
  }
}
writeFileSync(join(DIR, '02-ENTERPRISE-CARD-TRACEABILITY-MATRIX.md'), lines.join('\n'));
console.log(`02-ENTERPRISE-CARD-TRACEABILITY-MATRIX.md written: ${cards.length} cards`);
