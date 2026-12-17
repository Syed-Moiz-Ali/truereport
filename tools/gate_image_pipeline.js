#!/usr/bin/env node
/*
 * Gate: the container image pipeline (M6-04) stays pinned, credential-free
 * and digest-promoted.
 *
 * Docker is not available in this repo's dev environment, so the image cannot
 * be built here. This gate asserts the pieces that matter by reading the
 * files: the workflow pins every action to a major version, reads the
 * registry from variables and credentials from secrets (never literals),
 * pushes only on real pushes; both promotion scripts insist on a sha256
 * digest (never `latest`), confirm, record the previous reference and wait
 * for the Docker healthcheck; and the runbook documents build -> registry ->
 * staging -> verify -> production -> rollback with the approval owner.
 *
 * Run from the repo root:
 *   node tools/gate_image_pipeline.js          # human output
 *   node tools/gate_image_pipeline.js --json   # findings for gate_all
 */
const fs = require('fs');
const path = require('path');

const repoRoot = path.resolve(__dirname, '..');
const jsonMode = process.argv.includes('--json');
const findings = [];
const GATE = 'image-pipeline';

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

// A secret-ish name may appear only as an env/secret reference or an empty
// value - never as a literal secret in a committed file.
function assertNoSecretValues(file, text) {
  if (text == null) return;
  text.split(/\r?\n/).forEach((line, index) => {
    const match = /^\s*([A-Z0-9_]*(?:PASSWORD|SECRET|KEY)[A-Z0-9_]*)\s*[:=]?\s*(.*)$/.exec(line);
    if (!match) return;
    const value = match[2].trim();
    if (value === '' || value === '""' || value.startsWith('${') || value.startsWith('${{')) return;
    fail(file, index + 1, `${match[1]} must reference an env/secret name, never a literal value`);
  });
}

// --- .github/workflows/image.yml -------------------------------------------
const WORKFLOW = '.github/workflows/image.yml';
const workflow = read(WORKFLOW);
const wf = wholeFile(WORKFLOW, workflow);

expectMatch(WORKFLOW, wf, /^name:\s*Image$/m, 'workflow is named');
expectMatch(WORKFLOW, wf, /push:\s*\r?\n\s*branches:\s*\[main\]/, 'publishes on main pushes');
expectMatch(WORKFLOW, wf, /tags:\s*\['v\*'\]/, 'publishes on version tags');
expectMatch(WORKFLOW, wf, /^  pull_request:$/m, 'pull requests run a build-only validation');
expectMatch(WORKFLOW, wf, /REGISTRY:\s*\$\{\{\s*vars\.REGISTRY\s*\}\}/, 'registry comes from a repository variable');
expectMatch(WORKFLOW, wf, /IMAGE_NAME:\s*\$\{\{\s*vars\.IMAGE_NAME\s*\}\}/, 'image name comes from a repository variable');
expectMatch(WORKFLOW, wf, /username:\s*\$\{\{\s*secrets\.REGISTRY_USERNAME\s*\}\}/, 'registry user is a secret name');
expectMatch(WORKFLOW, wf, /password:\s*\$\{\{\s*secrets\.REGISTRY_PASSWORD\s*\}\}/, 'registry password is a secret name');
expectMatch(WORKFLOW, wf, /context:\s*\.\/server/, 'builds the server context');
expectMatch(WORKFLOW, wf, /file:\s*\.\/server\/Dockerfile/, 'uses the existing server Dockerfile');
expectMatch(WORKFLOW, wf, /push:\s*\$\{\{\s*github\.event_name == 'push'\s*\}\}/, 'nothing is pushed on PRs or manual runs');
expectMatch(WORKFLOW, wf, /org\.opencontainers\.image\.revision=\$\{\{\s*github\.sha\s*\}\}/, 'provenance label carries the git sha');
expectMatch(WORKFLOW, wf, /packages:\s*write/, 'push job can publish packages');
expectMatch(WORKFLOW, wf, /provenance:\s*true/, 'provenance attestation is on');
expectMatch(WORKFLOW, wf, /docker\/build-push-action@v\d+/, 'the docker build action is pinned to a major');
expectMatch(WORKFLOW, wf, /docker\/login-action@v\d+/, 'the docker login action is pinned to a major');
expectMatch(WORKFLOW, wf, /docker\/metadata-action@v\d+/, 'the docker metadata action is pinned to a major');

for (const [index, line] of (workflow || '').split(/\r?\n/).entries()) {
  const uses = /^\s*-?\s*uses:\s*(\S+)\s*$/.exec(line);
  if (uses) {
    if (!/@v\d+$/.test(uses[1])) {
      fail(WORKFLOW, index + 1, `action must be pinned to a major version (got ${uses[1]})`);
    }
    if (/@(latest|main|master)$/.test(uses[1])) {
      fail(WORKFLOW, index + 1, 'action must never follow a floating branch');
    }
  }
  if (/\t/.test(line)) {
    fail(WORKFLOW, index + 1, 'tabs are not allowed in the workflow YAML');
  }
  const indent = line.match(/^ */)[0].length;
  if (line.trim() !== '' && indent % 2 !== 0) {
    fail(WORKFLOW, index + 1, 'workflow indentation must be a multiple of 2 spaces');
  }
}
expectAbsent(WORKFLOW, workflow, /(ghcr\.io|docker\.io|quay\.io|gcr\.io|azurecr\.io)/, 'registry host is configuration, never a literal');
expectAbsent(WORKFLOW, workflow, /docker\s+login[^\n]*(-p|--password)\s+\S+/, 'never log in with a literal password');
assertNoSecretValues(WORKFLOW, workflow);

// --- deploy/promote.ps1 and deploy/promote.sh ------------------------------
const PROMOTE_PS1 = 'deploy/promote.ps1';
const PROMOTE_SH = 'deploy/promote.sh';
for (const [file, confirmRe, rollbackRe] of [
  [PROMOTE_PS1, /Read-Host/, /\$Rollback|\-Rollback/],
  [PROMOTE_SH, /read -r/, /--rollback/],
]) {
  const script = read(file);
  const scoped = wholeFile(file, script);
  expectMatch(file, scoped, /@sha256:/, 'promotion insists on a sha256 digest');
  expectMatch(file, scoped, /latest/, 'a latest reference is explicitly handled');
  expectMatch(file, scoped, /TRUEREPORT_API_IMAGE/, 'promotion writes the staging/production image contract');
  expectMatch(file, scoped, confirmRe, 'promotion asks for confirmation');
  expectMatch(file, scoped, rollbackRe, 'rollback path exists');
  expectMatch(file, scoped, /Current\s+:/, 'prints the current reference');
  expectMatch(file, scoped, /New\s+:/, 'prints the new reference');
  expectMatch(file, scoped, /\.previous/, 'records the previous reference for rollback');
  expectMatch(file, scoped, /State\.Health\.Status/, 'promotion is healthcheck-gated');
  expectMatch(file, scoped, /--no-build/, 'deploys the pulled image instead of rebuilding');
  expectMatch(file, scoped, /docker-compose\.yml/, 'targets the production stack file');
  expectMatch(file, scoped, /docker-compose\.staging\.yml/, 'staging layers its overlay');
  expectAbsent(file, script, /docker\s+(pull|compose)[^\n]*:latest/, 'never pulls a floating latest');
  assertNoSecretValues(file, script);
}

// --- deploy/IMAGE-PIPELINE.md ----------------------------------------------
const DOC = 'deploy/IMAGE-PIPELINE.md';
const doc = read(DOC);
const docAll = wholeFile(DOC, doc);
for (const [re, message] of [
  [/^## 2\. Registry configuration$/m, 'registry configuration section'],
  [/^## 3\. Build$/m, 'build section'],
  [/^## 4\. Staging promotion$/m, 'staging promotion section'],
  [/^## 5\. Verify$/m, 'verify section'],
  [/^## 6\. Production promotion$/m, 'production promotion section'],
  [/^## 7\. Rollback$/m, 'rollback section'],
  [/^## 8\. Approvals and responsibilities$/m, 'approval section'],
]) {
  expectMatch(DOC, docAll, re, message);
}
for (const name of ['REGISTRY', 'IMAGE_NAME', 'REGISTRY_USERNAME', 'REGISTRY_PASSWORD']) {
  expectMatch(DOC, docAll, new RegExp('`' + name + '`'), `${name} is documented as a name`);
}
expectMatch(DOC, docAll, /@sha256:/, 'digest-pinned references are documented');
expectMatch(DOC, docAll, /latest/, 'the latest ban is documented');
expectMatch(DOC, docAll, /approves[\s\S]{0,40}production promotion/i, 'production promotion has an approval owner');
expectMatch(DOC, docAll, /founder/i, 'the approver is named');
expectMatch(DOC, docAll, /promote\.ps1/, 'the PowerShell promotion script is documented');
expectMatch(DOC, docAll, /promote\.sh/, 'the shell promotion script is documented');
expectMatch(DOC, docAll, /image\.yml/, 'the workflow is documented');
expectMatch(DOC, docAll, /forward-only/i, 'the migration caveat of an image rollback is documented');
assertNoSecretValues(DOC, doc);

// --- wiring ----------------------------------------------------------------
expectMatch('tools/gate_all.js', wholeFile('tools/gate_all.js', read('tools/gate_all.js')), /gate_image_pipeline\.js/, 'gate is wired into gate_all');
expectMatch('package.json', wholeFile('package.json', read('package.json')), /gate:image/, 'gate has an npm script');
expectMatch('deploy/README.md', wholeFile('deploy/README.md', read('deploy/README.md')), /IMAGE-PIPELINE\.md/, 'deploy README links the runbook');
expectMatch('.gitignore', wholeFile('.gitignore', read('.gitignore')), /^deploy\/\.promotion\/$/m, 'rollback records are gitignored');

// --- output ----------------------------------------------------------------
if (jsonMode) {
  process.stdout.write(JSON.stringify(findings, null, 2) + '\n');
} else if (findings.length === 0) {
  console.log('image-pipeline gate: PASS (pinned actions, secret names only, digest-pinned promotion, runbook)');
} else {
  console.log(`image-pipeline gate: ${findings.length} finding(s)`);
  for (const finding of findings) {
    console.log(`  ${finding.file}:${finding.line}  ${finding.text}`);
  }
}
process.exit(findings.length === 0 ? 0 : 1);
