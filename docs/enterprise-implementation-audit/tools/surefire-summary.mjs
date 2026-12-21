// Summarises the surefire XML reports of the last mvn run into a compact TSV.
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const dir = join(process.cwd(), 'server', 'target', 'surefire-reports');
const rows = [];
for (const name of readdirSync(dir)) {
  if (!name.endsWith('.xml')) continue;
  const text = readFileSync(join(dir, name), 'utf8');
  const m = text.match(/<testsuite[^>]*name="([^"]+)"[^>]*tests="(\d+)"[^>]*errors="(\d+)"[^>]*skipped="(\d+)"[^>]*failures="(\d+)"/);
  if (m) rows.push([m[1], m[2], m[3], m[4], m[5]].join('\t'));
}
rows.sort();
const out = join(process.cwd(), 'docs', 'enterprise-implementation-audit', 'inventory', 'surefire-summary.tsv');
writeFileSync(out, ['class\ttests\terrors\tskipped\tfailures', ...rows].join('\n'));
console.log(`${rows.length} test classes written to ${out}`);
