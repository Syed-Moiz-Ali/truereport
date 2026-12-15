#!/usr/bin/env node
// L1-01: convert frozen backend JSON UI catalogs to Flutter ARB files.
//
// Reads server/src/main/resources/i18n/{ns}/{locale}.json through the L0
// oracle (docs/qa/loc-simplification/keys-frozen.json): every present key's
// value hash must match the freeze, or conversion fails loudly (drift).
// Writes packages/l10n/arb/<ns>/<ns>_<locale>.arb + arb/key-map.json and,
// unless --no-gen, drives `flutter gen-l10n` once per namespace (typed class
// per namespace, committed under lib/src/generated/).
//
// Usage:
//   node tools/loc/convert_json_to_arb.mjs            write ARB + key-map + report + gen-l10n
//   node tools/loc/convert_json_to_arb.mjs --no-gen   write ARB + key-map + report only
//   node tools/loc/convert_json_to_arb.mjs --check    fail if ARB/key-map differ from fresh conversion
//
// Values are preserved byte-for-byte EXCEPT documented ICU-validity
// normalizations (see WAIVERS in the report / key-map.json): translated ICU
// selector tokens that are not valid ICU (fr compte/pluriel, es contra/cuenta,
// es case label otros) are normalized to the en selector tokens. Source JSON
// catalogs are never modified.

import { createHash } from "node:crypto";
import { spawnSync } from "node:child_process";
import {
  existsSync,
  mkdirSync,
  readFileSync,
  renameSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const L10N_PKG = path.join(ROOT, "client/packages/l10n");
const ARB_ROOT = path.join(L10N_PKG, "arb");
const FROZEN_PATH = path.join(ROOT, "docs/qa/loc-simplification/keys-frozen.json");
const REPORT_PATH = path.join(ROOT, "docs/qa/loc-simplification/L1-CONVERSION-REPORT.md");
const NAMESPACES = ["common", "platform_admin", "technician", "workshop_admin"];
const LOCALES = ["en", "ar", "es", "fr"];
const OUTPUT_CLASS = {
  common: "CommonLocalizations",
  platform_admin: "PlatformAdminLocalizations",
  technician: "TechnicianLocalizations",
  workshop_admin: "WorkshopAdminLocalizations",
};
const CHECK = process.argv.includes("--check");
const NO_GEN = CHECK || process.argv.includes("--no-gen");

const sha256 = (buf) => createHash("sha256").update(buf).digest("hex");

// --- Dart identifier mapping: exact port of client/packages/l10n/tool/generate_ui_keys.dart
const DART_KEYWORDS = new Set([
  "abstract", "as", "assert", "async", "await", "base", "break", "case",
  "catch", "class", "const", "continue", "covariant", "default", "deferred",
  "do", "dynamic", "else", "enum", "export", "extends", "extension",
  "external", "factory", "false", "final", "finally", "for", "Function",
  "get", "hide", "if", "implements", "import", "in", "interface", "is",
  "late", "library", "mixin", "new", "null", "on", "operator", "part",
  "required", "rethrow", "return", "sealed", "set", "show", "static",
  "super", "switch", "sync", "this", "throw", "true", "try", "type",
  "typedef", "var", "void", "when", "while", "with", "yield",
]);
const lowerFirst = (s) => (s ? s[0].toLowerCase() + s.slice(1) : s);
const upperFirst = (s) => (s ? s[0].toUpperCase() + s.slice(1) : s);
function toCamel(key) {
  const parts = key.split(/[^A-Za-z0-9]+/).filter(Boolean);
  if (!parts.length) return "kEmpty";
  let name = lowerFirst(parts[0]);
  for (let i = 1; i < parts.length; i++) name += upperFirst(parts[i]);
  if (!name) name = "kEmpty";
  const first = name.charCodeAt(0);
  if ((first >= 0x30 && first <= 0x39) || DART_KEYWORDS.has(name)) {
    name = "k" + upperFirst(name);
  }
  return name;
}
function snake(key) {
  let name = key.replace(/[^A-Za-z0-9]+/g, "_").replace(/^_+|_+$/g, "");
  if (!name) name = "kEmpty";
  const first = name.charCodeAt(0);
  if ((first >= 0x30 && first <= 0x39) || DART_KEYWORDS.has(name)) {
    name = "k" + upperFirst(name);
  }
  return name;
}
function uniqueKeyConstant(key, seen) {
  const base = toCamel(key);
  if (!seen.has(base) || seen.get(base) === key) return base;
  const sn = snake(key);
  if (!seen.has(sn) || seen.get(sn) === key) return sn;
  let suffix = 2;
  for (;;) {
    const candidate = `${sn}_${suffix}`;
    if (!seen.has(candidate) || seen.get(candidate) === key) return candidate;
    suffix++;
  }
}

// --- ICU helpers
const SELECTOR_RE = /\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*,\s*([A-Za-z]+)\s*,/g;
const SIMPLE_RE = /\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*\}/g;
const VALID_KEYWORDS = new Set(["plural", "select", "selectordinal", "number", "date", "time"]);
const PLURAL_LABELS = new Set(["zero", "one", "two", "few", "many", "other"]);

function selectorsOf(value) {
  return [...value.matchAll(SELECTOR_RE)].map((m) => `${m[1]}:${m[2]}`).sort();
}
function argsOf(value) {
  const selArgs = [...value.matchAll(SELECTOR_RE)].map((m) => m[1]);
  const simpleArgs = [...value.matchAll(SIMPLE_RE)].map((m) => m[1]);
  const ordered = [];
  for (const a of [...selArgs, ...simpleArgs]) if (!ordered.includes(a)) ordered.push(a);
  // Preserve first-appearance order in the raw string for stable metadata.
  return ordered.sort((x, y) => value.indexOf(x) - value.indexOf(y));
}
function icuSelectorArgs(value) {
  return new Set([...value.matchAll(SELECTOR_RE)].map((m) => m[1]));
}
function matchingBrace(text, openIdx) {
  let depth = 0;
  for (let i = openIdx; i < text.length; i++) {
    if (text[i] === "{") depth++;
    else if (text[i] === "}") { depth--; if (!depth) return i; }
  }
  return -1;
}
function validateIcu(value, ctx, errors) {
  let depth = 0;
  for (const ch of value) {
    if (ch === "{") depth++;
    else if (ch === "}") { depth--; if (depth < 0) { errors.push(`${ctx}: unbalanced braces`); return; } }
  }
  if (depth !== 0) errors.push(`${ctx}: unbalanced braces`);
  for (const m of value.matchAll(SELECTOR_RE)) {
    const [, arg, keyword] = m;
    if (!VALID_KEYWORDS.has(keyword)) {
      errors.push(`${ctx}: invalid ICU keyword "${keyword}" for arg "${arg}"`);
      continue;
    }
    if (keyword !== "plural") continue;
    const open = value.indexOf("{", m.index + m[0].length - 1) === m.index + m[0].length - 1 || true
      ? value.indexOf(",", m.index) : -1;
    // Body is after the second comma that follows the keyword.
    const kwEnd = value.indexOf(keyword, m.index) + keyword.length;
    const bodyStart = value.indexOf(",", kwEnd);
    const selOpen = value.lastIndexOf("{", m.index + 1) >= 0 ? m.index : -1;
    const openBrace = value.indexOf("{", m.index);
    if (openBrace < 0 || bodyStart < 0) continue;
    const closeBrace = matchingBrace(value, openBrace);
    if (closeBrace < 0) continue;
    let i = bodyStart + 1;
    while (i < closeBrace) {
      while (i < closeBrace && /\s/.test(value[i])) i++;
      if (i >= closeBrace) break;
      const labelStart = i;
      while (i < closeBrace && value[i] !== "{") i++;
      const label = value.slice(labelStart, i).trim();
      if (!/^=\d+$/.test(label) && !PLURAL_LABELS.has(label)) {
        errors.push(`${ctx}: invalid plural case label "${label}"`);
      }
      if (i < closeBrace && value[i] === "{") {
        const end = matchingBrace(value, i);
        if (end < 0) break;
        i = end + 1;
      }
      void selOpen; void open;
    }
  }
}

// Documented ICU-validity normalizations (waivers). Applied to ARB output only.
function normalizeTokens(value) {
  let out = value;
  out = out.replace(/\{\s*compte\s*,\s*pluriel\s*,/g, "{count, plural,");
  out = out.replace(/\{\s*contra\s*,\s*plural\s*,/g, "{count, plural,");
  out = out.replace(/\{\s*cuenta\s*,\s*plural\s*,/g, "{count, plural,");
  out = out.replace(/([\},]\s*)otros\s*\{/g, "$1other {");
  out = out.replace(/([\},]\s*)autres?\s*\{/g, "$1other {");
  return out;
}
function braceScan(value) {
  let depth = 0, min = 0;
  for (const ch of value) {
    if (ch === "{") depth++;
    else if (ch === "}") { depth--; if (depth < min) min = depth; }
  }
  return { end: depth, min };
}
function firstHeaderLatinValid(value) {
  const open = value.indexOf("{");
  if (open < 0) return true;
  const head = value.slice(open, open + 80);
  return /^\{\s*[A-Za-z_][A-Za-z0-9_]*\s*([,}])/.test(head);
}
// Every top-level (depth-0) "{" must open a Latin simple placeholder or ICU
// selector. Values whose selector header was itself machine-translated (e.g.
// Arabic ICU keywords) are unparseable by gen-l10n even when braces balance.
// Clause bodies (depth >= 1, e.g. `{1 item}`) are literal text and exempt.
function hasInvalidBraceHeader(value) {
  let depth = 0;
  for (let i = 0; i < value.length; i++) {
    const ch = value[i];
    if (ch === "{" ) {
      if (depth === 0 && !/^\{\s*[A-Za-z_][A-Za-z0-9_]*\s*([,}])/.test(value.slice(i, i + 80))) return true;
      depth++;
    } else if (ch === "}") depth--;
  }
  return false;
}
// Full per-value pipeline: token fixes -> brace-balance append (when safe) ->
// validate; unparseable values return {omit:true} (en template fallback applies).
function processValue(raw, ctx) {
  const notes = [];
  let v = normalizeTokens(raw);
  if (v !== raw) notes.push("ICU selector tokens normalized to en tokens (count/plural/other)");
  if (hasInvalidBraceHeader(v)) {
    return { omit: true, notes, errors: ["non-Latin placeholder/selector header (machine-translated ICU syntax)"] };
  }
  const errs = [];
  validateIcu(v, ctx, errs);
  if (errs.length) {
    const scan = braceScan(v);
    const onlyUnbalanced = errs.every((e) => e.includes("unbalanced braces"));
    if (onlyUnbalanced && scan.end > 0 && scan.min >= 0 && firstHeaderLatinValid(v)) {
      v = v + "}".repeat(scan.end);
      notes.push(`appended ${scan.end} missing closing brace(s)`);
      errs.length = 0;
      validateIcu(v, ctx, errs);
    }
  }
  if (errs.length) return { omit: true, notes, errors: errs };
  return { value: v, notes };
}

// --- Load oracle + sources
const frozenBytes = readFileSync(FROZEN_PATH);
const frozenSha = sha256(frozenBytes);
const frozen = JSON.parse(frozenBytes.toString("utf-8"));
const errors = [];
const waivers = [];
const keyMap = {
  generatedBy: "tools/loc/convert_json_to_arb.mjs (L1-01)",
  frozenSha256: frozenSha,
  namespaces: {},
  waivers,
  missingPerLocale: {},
  omittedInvalidIcu: {},
};
const report = {
  counts: {}, missing: {}, pluralKeys: {}, remainingDrift: [], reverseDrift: [],
};
let totalKeys = 0;

const arbFiles = new Map(); // relPath -> content
for (const ns of NAMESPACES) {
  const sources = {};
  for (const loc of LOCALES) {
    const p = path.join(ROOT, "server/src/main/resources/i18n", ns, `${loc}.json`);
    sources[loc] = JSON.parse(readFileSync(p, "utf-8"));
  }
  const frozenNs = frozen.bundles[ns];
  const enKeys = Object.keys(frozenNs.keys).sort();
  totalKeys += enKeys.length;
  const seen = new Map();
  const arbKeyOf = new Map();
  for (const jk of enKeys) {
    const ak = uniqueKeyConstant(jk, seen);
    seen.set(ak, jk);
    arbKeyOf.set(jk, ak);
    if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(ak)) errors.push(`${ns}:${jk} -> invalid ARB identifier "${ak}"`);
  }
  keyMap.namespaces[ns] = {};
  keyMap.missingPerLocale[ns] = {};
  report.counts[ns] = {};
  report.missing[ns] = {};
  report.pluralKeys[ns] = [];

  // Oracle verification + per-locale ARB values
  const arbValues = {}; // locale -> Map arbKey -> normalized value
  for (const loc of LOCALES) {
    arbValues[loc] = new Map();
    const missing = [];
    for (const jk of enKeys) {
      const entry = frozenNs.keys[jk].locales[loc];
      const inSource = Object.prototype.hasOwnProperty.call(sources[loc], jk);
      if (entry.present) {
        if (!inSource) { errors.push(`${ns}/${loc}:${jk} frozen-present but absent in source`); continue; }
        const v = sources[loc][jk];
        if (sha256(Buffer.from(v, "utf-8")) !== entry.value_sha256) {
          errors.push(`${ns}/${loc}:${jk} value hash differs from frozen oracle (source drifted since L0)`);
        }
        const processed = processValue(v, `${ns}/${loc}:${jk}`);
        if (processed.omit) {
          waivers.push({
            namespace: ns, locale: loc, jsonKey: jk, arbKey: arbKeyOf.get(jk),
            before: v, after: null,
            reason: `Invalid ICU in source (${processed.errors.join("; ")}); omitted from ${loc} ARB - en template fallback applies`,
          });
          (keyMap.omittedInvalidIcu[ns] ??= {})[loc] ??= [];
          keyMap.omittedInvalidIcu[ns][loc].push(jk);
          continue;
        }
        if (processed.value !== v) {
          waivers.push({
            namespace: ns, locale: loc, jsonKey: jk, arbKey: arbKeyOf.get(jk),
            before: v, after: processed.value,
            reason: "ICU validity fix: " + processed.notes.join("; "),
          });
        }
        arbValues[loc].set(arbKeyOf.get(jk), processed.value);
      } else {
        if (inSource) errors.push(`${ns}/${loc}:${jk} frozen-absent but present in source (drift)`);
        missing.push(jk);
      }
    }
    if (loc !== "en") {
      keyMap.missingPerLocale[ns][loc] = missing;
      report.missing[ns][loc] = missing;
    }
    report.counts[ns][loc] = arbValues[loc].size;
  }

  // En key-map entries
  for (const jk of enKeys) {
    const present = LOCALES.filter((l) => arbValues[l].has(arbKeyOf.get(jk)));
    keyMap.namespaces[ns][jk] = { arbKey: arbKeyOf.get(jk), localesPresent: present };
  }

  // Plural keys (en ICU plural) + ICU validation of every ARB value
  for (const jk of enKeys) {
    const ak = arbKeyOf.get(jk);
    const enVal = arbValues.en.get(ak);
    if (enVal && selectorsOf(enVal).some((s) => s.endsWith(":plural"))) report.pluralKeys[ns].push(jk);
    for (const loc of LOCALES) {
      const v = arbValues[loc].get(ak);
      if (v !== undefined) validateIcu(v, `${ns}/${loc}:${jk}`, errors);
    }
  }

  // Remaining selector drift in ARB output (en vs non-en, scoped to en-ICU keys)
  const enIcuKeys = new Set(report.pluralKeys[ns]);
  for (const jk of enKeys) {
    const ak = arbKeyOf.get(jk);
    const enSel = selectorsOf(arbValues.en.get(ak) ?? "");
    for (const loc of LOCALES.slice(1)) {
      const lv = arbValues[loc].get(ak);
      if (lv === undefined) continue;
      const lsel = selectorsOf(lv);
      const same = JSON.stringify(enSel) === JSON.stringify(lsel);
      if (!same) {
        const rec = { namespace: ns, jsonKey: jk, locale: loc, enSelectors: enSel, localeSelectors: lsel };
        if (enIcuKeys.has(jk)) report.remainingDrift.push(rec);
        else report.reverseDrift.push(rec);
      }
    }
  }

  // Build ARB file contents
  for (const loc of LOCALES) {
    const obj = { "@@locale": loc };
    const aks = [...arbValues[loc].keys()].sort();
    for (const ak of aks) {
      obj[ak] = arbValues[loc].get(ak);
      if (loc === "en") {
        const jk = seen.get(ak);
        const args = argsOf(arbValues.en.get(ak));
        if (args.length) {
          // num if the arg is a plural/selector arg in ANY locale (gen-l10n
          // requirement; covers reverse cases like en simple / ar ICU).
          const selArgs = new Set();
          for (const l of LOCALES) {
            const v = arbValues[l].get(ak);
            if (v) for (const a of icuSelectorArgs(v)) selArgs.add(a);
          }
          const placeholders = {};
          for (const a of args) placeholders[a] = { type: selArgs.has(a) ? "num" : "String" };
          obj[`@${ak}`] = {
            description: `Source JSON key "${jk}" (${ns} bundle).`,
            placeholders,
          };
        }
      }
    }
    const rel = `arb/${ns}/${ns}_${loc}.arb`;
    arbFiles.set(rel, JSON.stringify(obj, null, 2) + "\n");
  }
}
keyMapPathContent();
function keyMapPathContent() {
  arbFiles.set("arb/key-map.json", JSON.stringify(keyMap, null, 2) + "\n");
}

if (errors.length) {
  console.error("CONVERSION ERRORS:");
  for (const e of errors) console.error(" - " + e);
  process.exit(1);
}
if (totalKeys !== 4777) {
  console.error(`Frozen key universe changed: ${totalKeys} keys (expected 4777). Re-freeze in L0 before converting.`);
  process.exit(1);
}

// --- Write or check
function writeFile(relBase, content) {
  const p = path.join(relBase);
  mkdirSync(path.dirname(p), { recursive: true });
  writeFileSync(p, content, "utf-8");
}
if (CHECK) {
  let failed = false;
  for (const [rel, content] of arbFiles) {
    const p = path.join(L10N_PKG, rel);
    const cur = existsSync(p) ? readFileSync(p, "utf-8") : null;
    if (cur !== content) {
      console.error(`CHECK FAIL: ${rel} differs from fresh conversion`);
      failed = true;
    }
  }
  if (failed) process.exit(1);
  console.log(`CHECK PASS: ${arbFiles.size} ARB/key-map files match fresh conversion (frozen sha256 ${frozenSha})`);
} else {
  for (const [rel, content] of arbFiles) writeFile(path.join(L10N_PKG, rel), content);
  writeReport();
  console.log(`Wrote ${arbFiles.size} ARB/key-map files. Frozen sha256 ${frozenSha}`);
  console.log(`Waivers: ${waivers.length}; plural keys: ${Object.values(report.pluralKeys).flat().length}; remaining ICU drift: ${report.remainingDrift.length} scoped + ${report.reverseDrift.length} reverse`);
  if (!NO_GEN) runGenL10n();
}

function defaultL10nYaml() {
  return [
    "arb-dir: arb/common",
    "template-arb-file: common_en.arb",
    "output-dir: lib/src/generated",
    "output-localization-file: common_localizations.dart",
    "output-class: CommonLocalizations",
    "",
  ].join("\n");
}

function runGenL10n() {
  const yamlPath = path.join(L10N_PKG, "l10n.yaml");
  const bakPath = path.join(L10N_PKG, "l10n.yaml.l1bak");
  // Self-heal a hard-killed previous run: bak without yaml -> restore;
  // both present -> bak is stale, delete it.
  if (existsSync(bakPath)) {
    if (!existsSync(yamlPath)) renameSync(bakPath, yamlPath);
    else unlinkSync(bakPath);
  }
  const hadYaml = existsSync(yamlPath);
  if (hadYaml) renameSync(yamlPath, bakPath);
  try {
    for (const ns of NAMESPACES) {
      const args = [
        "gen-l10n",
        `--arb-dir=arb/${ns}`,
        `--template-arb-file=${ns}_en.arb`,
        "--output-dir=lib/src/generated",
        `--output-localization-file=${ns}_localizations.dart`,
        `--output-class=${OUTPUT_CLASS[ns]}`,
      ];
      console.log(`> flutter ${args.join(" ")}`);
      const r = spawnSync("flutter", args, { cwd: L10N_PKG, shell: true, stdio: "inherit" });
      if (r.status !== 0) throw new Error(`flutter gen-l10n failed for ${ns} (exit ${r.status})`);
    }
  } finally {
    if (hadYaml) renameSync(bakPath, yamlPath);
    else writeFileSync(yamlPath, defaultL10nYaml());
  }
  // Ensure committed default yaml matches the common configuration.
  const cur = readFileSync(yamlPath, "utf-8");
  if (cur !== defaultL10nYaml()) writeFileSync(yamlPath, defaultL10nYaml());
  // Regenerate common via the default yaml to prove the committed config works.
  const r = spawnSync("flutter", ["gen-l10n"], { cwd: L10N_PKG, shell: true, stdio: "inherit" });
  if (r.status !== 0) throw new Error(`flutter gen-l10n (default yaml) failed (exit ${r.status})`);
}

function writeReport() {
  const lines = [];
  lines.push("# L1-01 conversion report — JSON catalogs to ARB (2026-12-16)");
  lines.push("");
  lines.push("Generated by `node tools/loc/convert_json_to_arb.mjs`. Deterministic (no timestamps):");
  lines.push("re-running the converter + `flutter gen-l10n` must produce an empty git diff.");
  lines.push("");
  lines.push(`- Frozen oracle: \`docs/qa/loc-simplification/keys-frozen.json\` sha256 \`${frozenSha}\` (4,777 keys, oracle-checked per value).`);
  lines.push(`- Source duplicates: \`technicianBayJobsCountMany\`/\`technicianBayJobsCountOne\` duplicated identically in technician en/ar (L0 B1.1) — emitted once.`);
  lines.push("");
  lines.push("## Counts per namespace × locale (ARB entries; en = template incl. metadata keys excluded)");
  lines.push("");
  lines.push("| Namespace | en | ar | es | fr |");
  lines.push("|---|---:|---:|---:|---:|");
  for (const ns of NAMESPACES) {
    lines.push(`| ${ns} | ${report.counts[ns].en} | ${report.counts[ns].ar} | ${report.counts[ns].es} | ${report.counts[ns].fr} |`);
  }
  lines.push("");
  lines.push("## Missing per locale (absent from ARB; gen-l10n template fallback supplies en)");
  lines.push("");
  for (const ns of NAMESPACES) {
    for (const loc of ["ar", "es", "fr"]) {
      const m = report.missing[ns][loc];
      lines.push(`- \`${ns}/${loc}\` (${m.length}): ${m.length ? m.map((k) => `\`${k}\``).join(", ") : "—"}`);
    }
  }
  lines.push("");
  lines.push(`## Plural keys round-tripped as ICU plural (${Object.values(report.pluralKeys).flat().length} en keys)`);
  lines.push("");
  for (const ns of NAMESPACES) {
    lines.push(`- \`${ns}\` (${report.pluralKeys[ns].length}): ${report.pluralKeys[ns].map((k) => `\`${k}\``).join(", ") || "—"}`);
  }
  lines.push("");
  lines.push(`## Waivers — ICU-validity fixes/omissions (${waivers.length} values, source JSON untouched)`);
  lines.push("");
  lines.push("Translated ICU selector tokens that are invalid ICU were normalized to the en tokens");
  lines.push("(`count`/`plural`/`other`); missing closing braces appended where the selector header was");
  lines.push("valid; unparseable values (machine-translated selector syntax) omitted with en fallback.");
  lines.push("Translated clause text is otherwise preserved byte-for-byte.");
  lines.push("");
  if (!waivers.length) lines.push("- none");
  for (const w of waivers) {
    lines.push(w.after === null
      ? `- \`${w.namespace}/${w.locale}\`: \`${w.jsonKey}\` (\`${w.arbKey}\`): OMITTED from ARB ( invalid ICU in source; en fallback) — \`${w.before}\``
      : `- \`${w.namespace}/${w.locale}\`: \`${w.jsonKey}\` (\`${w.arbKey}\`): \`${w.before}\` → \`${w.after}\``);
  }
  lines.push("");
  lines.push(`## Remaining ICU selector drift in ARB output (${report.remainingDrift.length} scoped + ${report.reverseDrift.length} reverse)`);
  lines.push("");
  lines.push("Values kept byte-for-byte from source (valid ICU or simple placeholders); documented here so");
  lines.push("the L1-02 parity gate compares `icu` selector lists explicitly instead of expecting zero diff.");
  lines.push("");
  for (const d of [...report.remainingDrift, ...report.reverseDrift]) {
    lines.push(`- \`${d.namespace}/${d.locale}\`: \`${d.jsonKey}\`: en [${d.enSelectors.join(", ")}] vs locale [${d.localeSelectors.join(", ")}]`);
  }
  lines.push("");
  // L1-02 shrink-only waivers file (static seed; converter does not write it).
  const waiversPath = path.join(ARB_ROOT, "l10n-waivers.json");
  lines.push("## Shrink-only waivers (L1-02)");
  lines.push("");
  if (existsSync(waiversPath)) {
    const wdoc = JSON.parse(readFileSync(waiversPath, "utf-8"));
    const counts = {};
    for (const w of wdoc.waivers ?? []) counts[w.kind] = (counts[w.kind] ?? 0) + 1;
    lines.push(`- File: \`client/packages/l10n/arb/l10n-waivers.json\` (${(wdoc.waivers ?? []).length} entries: ${Object.entries(counts).map(([k, v]) => `${k} ${v}`).join(", ")}).`);
  } else {
    lines.push("- File: `client/packages/l10n/arb/l10n-waivers.json` (not seeded yet).");
  }
  lines.push("- Enforced bidirectionally by `test/l10n_gates_test.dart` in CI: every finding");
  lines.push("  needs a waiver, every waiver must still be needed (shrink-only).");
  lines.push("");
  lines.push("## Generation");
  lines.push("");
  lines.push("- Topology: 4 namespace subdirs `arb/<ns>/<ns>_<locale>.arb`; `flutter gen-l10n` run per namespace");
  lines.push("  (root `l10n.yaml` configures the default/common run; the converter moves it aside for the");
  lines.push("  explicit-flag runs — the workflow the gen-l10n tool itself prescribes when a yaml is present).");
  lines.push("- Output committed: `client/packages/l10n/lib/src/generated/<ns>_localizations*.dart`");
  lines.push("  (Common/PlatformAdmin/Technician/WorkshopAdminLocalizations). Re-running must be diff-empty.");
  lines.push("- Rollback: delete `client/packages/l10n/arb/`, `l10n.yaml`, `lib/src/generated/` and the");
  lines.push("  pubspec `generate: true` wiring — apps are not migrated in L1 and remain untouched.");
  lines.push("");
  writeFileSync(REPORT_PATH, lines.join("\n") + "\n", "utf-8");
}
