#!/usr/bin/env node
// L2-01: code-generate the synchronous bridge from the hand-rolled
// `UiStrings(key, args)` API onto the gen-l10n typed getters.
//
// Reads arb/key-map.json (flat JSON key per namespace -> ARB identifier) and
// the generated abstract classes under lib/src/generated/<ns>_localizations.dart
// (getter/method signatures incl. parameter names + types — the authoritative
// typed surface), and emits lib/src/generated/platform_bridge.dart:
// a `switch (qualifiedKey)` per namespace mapping `ns.flatKey` to the typed
// getter, converting the args map (String params via toString, num/int via
// parse). No hand-written switch: regenerate whenever ARB/key-map or the
// generated classes change.
//
// Usage:
//   node tools/loc/generate_ui_bridge.mjs            write the bridge
//   node tools/loc/generate_ui_bridge.mjs --check    fail if committed bridge differs
//
// L2-01 covers common + platform_admin; L2-02 adds workshop_admin as a
// second app section in the same file (platform functions unchanged).
// L2-03 adds technician as a third app section the same way (platform +
// workshop functions unchanged); the args conversion helpers already
// handle the num params those namespaces use.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const L10N_PKG = path.join(ROOT, "client/packages/l10n");
const KEY_MAP_PATH = path.join(L10N_PKG, "arb/key-map.json");
const OUT_PATH = path.join(L10N_PKG, "lib/src/generated/platform_bridge.dart");
const CHECK = process.argv.includes("--check");

// namespace -> {generated file stem, class, local var in bridge fns, import}
const NAMESPACES = {
  common: {
    stem: "common",
    klass: "CommonLocalizations",
    variable: "common",
    paramName: "common",
  },
  platform_admin: {
    stem: "platform_admin",
    klass: "PlatformAdminLocalizations",
    variable: "platform",
    paramName: "platform",
  },
  workshop_admin: {
    stem: "workshop_admin",
    klass: "WorkshopAdminLocalizations",
    variable: "workshop",
    paramName: "workshop",
  },
  technician: {
    stem: "technician",
    klass: "TechnicianLocalizations",
    variable: "technician",
    paramName: "technician",
  },
};
// By-name merged resolution (mirrors the remote mergedMessages(): common
// applied first, client namespace wins on collision) is explicit per app
// section below — platform_admin wins over common in the platform
// section, workshop_admin wins over common in the workshop section.

const keyMap = JSON.parse(readFileSync(KEY_MAP_PATH, "utf-8"));

function parseMembers(ns) {
  const stem = NAMESPACES[ns].stem;
  const file = path.join(L10N_PKG, `lib/src/generated/${stem}_localizations.dart`);
  const src = readFileSync(file, "utf-8");
  const members = new Map(); // arbKey -> {params: [{type,name}]} (empty = getter)
  for (const m of src.matchAll(/String\s+get\s+(\w+)\s*;/g)) {
    members.set(m[1], { params: [] });
  }
  for (const m of src.matchAll(/^ {2}String\s+(\w+)\(([^)]*)\)\s*;/gm)) {
    const raw = m[2].trim();
    const params = raw
      ? raw.split(",").map((part) => {
          const bits = part.trim().split(/\s+/);
          if (bits.length !== 2) throw new Error(`${ns}: unparsed param "${part}" in ${m[1]}`);
          return { type: bits[0], name: bits[1] };
        })
      : [];
    members.set(m[1], { params });
  }
  return members;
}

function convertCall(type, paramName, who) {
  usedTypes.add(type);
  switch (type) {
    case "String":
    case "Object":
      return `_s(args, '${paramName}')`;
    case "num":
      return `_n(args, '${paramName}')`;
    case "int":
      return `_ni(args, '${paramName}')`;
    default:
      throw new Error(`${who}: unsupported generated param type "${type}"`);
  }
}

const errors = [];
const usedTypes = new Set();
const cases = []; // {qualified, ns, flat, arbKey, member}
const noArgCases = [];
for (const ns of Object.keys(NAMESPACES)) {
  const members = parseMembers(ns);
  const entries = Object.entries(keyMap.namespaces[ns] ?? {});
  if (!entries.length) errors.push(`${ns}: no key-map entries`);
  const seen = new Set();
  for (const [flat, info] of entries) {
    const arbKey = info.arbKey;
    seen.add(arbKey);
    const member = members.get(arbKey);
    if (!member) {
      errors.push(`${ns}:${flat} -> ${arbKey} missing from generated class`);
      continue;
    }
    const qualified = `${ns}.${flat}`;
    const variable = NAMESPACES[ns].variable;
    let expr;
    if (!member.params.length) {
      expr = `${variable}.${arbKey}`;
      noArgCases.push({ qualified, expr, ns });
    } else {
      const callArgs = member.params
        .map((p) => convertCall(p.type, p.name, `${ns}:${flat}`))
        .join(", ");
      expr = `${variable}.${arbKey}(${callArgs})`;
    }
    cases.push({ qualified, expr, ns });
  }
  for (const arbKey of members.keys()) {
    if (!seen.has(arbKey)) errors.push(`${ns}: generated ${arbKey} has no key-map entry`);
  }
}
// Code-unit ordering only: localeCompare is ICU-version-dependent and made
// CI (Node 20) regenerate a differently ordered bridge than local (Node 24).
const byQualified = (a, b) => (a.qualified < b.qualified ? -1 : a.qualified > b.qualified ? 1 : 0);
cases.sort(byQualified);
noArgCases.sort(byQualified);

// Per-app sections: common + the app's own namespace. The platform lists
// are exactly the L2-01 output (common + platform_admin, same order).
const platformCases = cases.filter((c) => c.ns === "common" || c.ns === "platform_admin");
const platformNoArgCases = noArgCases.filter((c) => c.ns === "common" || c.ns === "platform_admin");
const workshopCases = cases.filter((c) => c.ns === "common" || c.ns === "workshop_admin");
const workshopNoArgCases = noArgCases.filter((c) => c.ns === "common" || c.ns === "workshop_admin");
const technicianCases = cases.filter((c) => c.ns === "common" || c.ns === "technician");
const technicianNoArgCases = noArgCases.filter((c) => c.ns === "common" || c.ns === "technician");

if (errors.length) {
  console.error("BRIDGE GENERATION ERRORS:");
  for (const e of errors) console.error(" - " + e);
  process.exit(1);
}

function switchFn(name, signature, caseList, localVar) {
  const lines = [
    `${signature} {`,
    `  switch (${localVar}) {`,
  ];
  for (const c of caseList) {
    lines.push(`    case '${c.qualified}':`);
    lines.push(`      return ${c.expr};`);
  }
  lines.push("    default:");
  lines.push("      return null;");
  lines.push("  }");
  lines.push("}");
  return lines.join("\n");
}

// --- Emit (flat helpers written explicitly per app section below) ---
const out = [];
out.push("// GENERATED by tools/loc/generate_ui_bridge.mjs — do not edit by hand.");
out.push("// Regenerate: node tools/loc/generate_ui_bridge.mjs");
out.push("// Covers common + platform_admin (L2-01) + workshop_admin (L2-02) + technician (L2-03).");
out.push("");
out.push("import '../ui_messages/ui_message_key.dart';");
out.push("import '../ui_strings.dart';");
out.push("import 'common_localizations.dart';");
out.push("import 'platform_admin_localizations.dart';");
out.push("import 'workshop_admin_localizations.dart';");
out.push("import 'technician_localizations.dart';");
out.push("");
out.push("// ignore_for_file: type=lint");
out.push("");
out.push("String _s(Map<String, Object?>? args, String name) =>");
out.push("    args?[name]?.toString() ?? '';");
out.push("");
if (usedTypes.has("num") || usedTypes.has("int")) {
  out.push("num _n(Map<String, Object?>? args, String name) {");
  out.push("  final value = args?[name];");
  out.push("  if (value is num) return value;");
  out.push("  if (value is String) return num.tryParse(value) ?? 0;");
  out.push("  return 0;");
  out.push("}");
  out.push("");
}
if (usedTypes.has("int")) {
  out.push("int _ni(Map<String, Object?>? args, String name) => _n(args, name).toInt();");
  out.push("");
}
out.push("/// Resolves `ns.flatKey` against the typed getters for the active");
out.push("/// locale, or returns null when the qualified key is unknown here.");
out.push(switchFn(
  "platformBridgeResolve",
  "String? platformBridgeResolve(CommonLocalizations common, PlatformAdminLocalizations platform, UiMessageKey key, Map<String, Object?>? args)",
  platformCases,
  "key.qualified",
));
out.push("");
out.push("/// By-name merged resolution (platform_admin wins over common, mirroring");
out.push("/// the remote bundle's mergedMessages order).");
out.push("String? platformBridgeResolveFlat(CommonLocalizations common, PlatformAdminLocalizations platform, String flat, Map<String, Object?>? args) {");
out.push("  return platformBridgeResolve(common, platform, UiMessageKey.platformAdmin(flat), args) ??");
out.push("      platformBridgeResolve(common, platform, UiMessageKey.common(flat), args);");
out.push("}");
out.push("");
out.push("/// Parameterless-only resolution for `resolveFlatKey` callers: returns");
out.push("/// null for parameterized getters (see UiStrings.fromBundled).");
out.push(switchFn(
  "platformBridgeResolveNoArgs",
  "String? platformBridgeResolveNoArgs(CommonLocalizations common, PlatformAdminLocalizations platform, String qualified)",
  platformNoArgCases,
  "qualified",
));
out.push("");
out.push("String? platformBridgeResolveNoArgsFlat(CommonLocalizations common, PlatformAdminLocalizations platform, String flat) {");
out.push("  return platformBridgeResolveNoArgs(common, platform, 'platform_admin.$flat') ??");
out.push("      platformBridgeResolveNoArgs(common, platform, 'common.$flat');");
out.push("}");
out.push("");
out.push("/// Builds the synchronous [UiStrings] the platform app serves from");
out.push("/// bundled ARB: qualified lookup, then by-name merged lookup, then the");
out.push("/// English instances (gen-l10n also falls back per-locale, so this is");
out.push("/// belt-and-braces for keys the active locale class lacks).");
out.push("UiStrings platformBundledUiStrings(");
out.push("  CommonLocalizations common,");
out.push("  PlatformAdminLocalizations platform, {");
out.push("  CommonLocalizations? englishCommon,");
out.push("  PlatformAdminLocalizations? englishPlatform,");
out.push("}) {");
out.push("  String? resolve(UiMessageKey key, Map<String, Object?>? args) {");
out.push("    return platformBridgeResolve(common, platform, key, args) ??");
out.push("        platformBridgeResolveFlat(common, platform, key.key, args) ??");
out.push("        (englishPlatform == null");
out.push("            ? null");
out.push("            : platformBridgeResolve(englishCommon!, englishPlatform, key, args) ??");
out.push("                  platformBridgeResolveFlat(englishCommon, englishPlatform, key.key, args));");
out.push("  }");
out.push("");
out.push("  String? resolveFlat(String flat, Map<String, Object?>? args) {");
out.push("    return platformBridgeResolveFlat(common, platform, flat, args) ??");
out.push("        (englishPlatform == null");
out.push("            ? null");
out.push("            : platformBridgeResolveFlat(englishCommon!, englishPlatform, flat, args));");
out.push("  }");
out.push("");
out.push("  String? resolveNoArgs(String flat) {");
out.push("    return platformBridgeResolveNoArgsFlat(common, platform, flat) ??");
out.push("        (englishPlatform == null");
out.push("            ? null");
out.push("            : platformBridgeResolveNoArgsFlat(englishCommon!, englishPlatform, flat));");
out.push("  }");
out.push("");
out.push("  return UiStrings.fromBundled(");
out.push("    resolve: resolve,");
out.push("    resolveFlat: resolveFlat,");
out.push("    resolveNoArgs: resolveNoArgs,");
out.push("  );");
out.push("}");
out.push("");

// --- Workshop section (L2-02): common + workshop_admin, same shape ---
out.push("/// Resolves `ns.flatKey` against the typed getters for the active");
out.push("/// locale, or returns null when the qualified key is unknown here.");
out.push(switchFn(
  "workshopBridgeResolve",
  "String? workshopBridgeResolve(CommonLocalizations common, WorkshopAdminLocalizations workshop, UiMessageKey key, Map<String, Object?>? args)",
  workshopCases,
  "key.qualified",
));
out.push("");
out.push("/// By-name merged resolution (workshop_admin wins over common, mirroring");
out.push("/// the remote bundle's mergedMessages order).");
out.push("String? workshopBridgeResolveFlat(CommonLocalizations common, WorkshopAdminLocalizations workshop, String flat, Map<String, Object?>? args) {");
out.push("  return workshopBridgeResolve(common, workshop, UiMessageKey.workshopAdmin(flat), args) ??");
out.push("      workshopBridgeResolve(common, workshop, UiMessageKey.common(flat), args);");
out.push("}");
out.push("");
out.push("/// Parameterless-only resolution for `resolveFlatKey` callers: returns");
out.push("/// null for parameterized getters (see UiStrings.fromBundled).");
out.push(switchFn(
  "workshopBridgeResolveNoArgs",
  "String? workshopBridgeResolveNoArgs(CommonLocalizations common, WorkshopAdminLocalizations workshop, String qualified)",
  workshopNoArgCases,
  "qualified",
));
out.push("");
out.push("String? workshopBridgeResolveNoArgsFlat(CommonLocalizations common, WorkshopAdminLocalizations workshop, String flat) {");
out.push("  return workshopBridgeResolveNoArgs(common, workshop, 'workshop_admin.$flat') ??");
out.push("      workshopBridgeResolveNoArgs(common, workshop, 'common.$flat');");
out.push("}");
out.push("");
out.push("/// Builds the synchronous [UiStrings] the workshop app serves from");
out.push("/// bundled ARB: qualified lookup, then by-name merged lookup, then the");
out.push("/// English instances (gen-l10n also falls back per-locale, so this is");
out.push("/// belt-and-braces for keys the active locale class lacks).");
out.push("UiStrings workshopBundledUiStrings(");
out.push("  CommonLocalizations common,");
out.push("  WorkshopAdminLocalizations workshop, {");
out.push("  CommonLocalizations? englishCommon,");
out.push("  WorkshopAdminLocalizations? englishWorkshop,");
out.push("}) {");
out.push("  String? resolve(UiMessageKey key, Map<String, Object?>? args) {");
out.push("    return workshopBridgeResolve(common, workshop, key, args) ??");
out.push("        workshopBridgeResolveFlat(common, workshop, key.key, args) ??");
out.push("        (englishWorkshop == null");
out.push("            ? null");
out.push("            : workshopBridgeResolve(englishCommon!, englishWorkshop, key, args) ??");
out.push("                  workshopBridgeResolveFlat(englishCommon, englishWorkshop, key.key, args));");
out.push("  }");
out.push("");
out.push("  String? resolveFlat(String flat, Map<String, Object?>? args) {");
out.push("    return workshopBridgeResolveFlat(common, workshop, flat, args) ??");
out.push("        (englishWorkshop == null");
out.push("            ? null");
out.push("            : workshopBridgeResolveFlat(englishCommon!, englishWorkshop, flat, args));");
out.push("  }");
out.push("");
out.push("  String? resolveNoArgs(String flat) {");
out.push("    return workshopBridgeResolveNoArgsFlat(common, workshop, flat) ??");
out.push("        (englishWorkshop == null");
out.push("            ? null");
out.push("            : workshopBridgeResolveNoArgsFlat(englishCommon!, englishWorkshop, flat));");
out.push("  }");
out.push("");
out.push("  return UiStrings.fromBundled(");
out.push("    resolve: resolve,");
out.push("    resolveFlat: resolveFlat,");
out.push("    resolveNoArgs: resolveNoArgs,");
out.push("  );");
out.push("}");
out.push("");

// --- Technician section (L2-03): common + technician, same shape ---
out.push("/// Resolves `ns.flatKey` against the typed getters for the active");
out.push("/// locale, or returns null when the qualified key is unknown here.");
out.push(switchFn(
  "technicianBridgeResolve",
  "String? technicianBridgeResolve(CommonLocalizations common, TechnicianLocalizations technician, UiMessageKey key, Map<String, Object?>? args)",
  technicianCases,
  "key.qualified",
));
out.push("");
out.push("/// By-name merged resolution (technician wins over common, mirroring");
out.push("/// the remote bundle's mergedMessages order).");
out.push("String? technicianBridgeResolveFlat(CommonLocalizations common, TechnicianLocalizations technician, String flat, Map<String, Object?>? args) {");
out.push("  return technicianBridgeResolve(common, technician, UiMessageKey.technician(flat), args) ??");
out.push("      technicianBridgeResolve(common, technician, UiMessageKey.common(flat), args);");
out.push("}");
out.push("");
out.push("/// Parameterless-only resolution for `resolveFlatKey` callers: returns");
out.push("/// null for parameterized getters (see UiStrings.fromBundled).");
out.push(switchFn(
  "technicianBridgeResolveNoArgs",
  "String? technicianBridgeResolveNoArgs(CommonLocalizations common, TechnicianLocalizations technician, String qualified)",
  technicianNoArgCases,
  "qualified",
));
out.push("");
out.push("String? technicianBridgeResolveNoArgsFlat(CommonLocalizations common, TechnicianLocalizations technician, String flat) {");
out.push("  return technicianBridgeResolveNoArgs(common, technician, 'technician.$flat') ??");
out.push("      technicianBridgeResolveNoArgs(common, technician, 'common.$flat');");
out.push("}");
out.push("");
out.push("/// Builds the synchronous [UiStrings] the technician app serves from");
out.push("/// bundled ARB: qualified lookup, then by-name merged lookup, then the");
out.push("/// English instances (gen-l10n also falls back per-locale, so this is");
out.push("/// belt-and-braces for keys the active locale class lacks).");
out.push("UiStrings technicianBundledUiStrings(");
out.push("  CommonLocalizations common,");
out.push("  TechnicianLocalizations technician, {");
out.push("  CommonLocalizations? englishCommon,");
out.push("  TechnicianLocalizations? englishTechnician,");
out.push("}) {");
out.push("  String? resolve(UiMessageKey key, Map<String, Object?>? args) {");
out.push("    return technicianBridgeResolve(common, technician, key, args) ??");
out.push("        technicianBridgeResolveFlat(common, technician, key.key, args) ??");
out.push("        (englishTechnician == null");
out.push("            ? null");
out.push("            : technicianBridgeResolve(englishCommon!, englishTechnician, key, args) ??");
out.push("                  technicianBridgeResolveFlat(englishCommon, englishTechnician, key.key, args));");
out.push("  }");
out.push("");
out.push("  String? resolveFlat(String flat, Map<String, Object?>? args) {");
out.push("    return technicianBridgeResolveFlat(common, technician, flat, args) ??");
out.push("        (englishTechnician == null");
out.push("            ? null");
out.push("            : technicianBridgeResolveFlat(englishCommon!, englishTechnician, flat, args));");
out.push("  }");
out.push("");
out.push("  String? resolveNoArgs(String flat) {");
out.push("    return technicianBridgeResolveNoArgsFlat(common, technician, flat) ??");
out.push("        (englishTechnician == null");
out.push("            ? null");
out.push("            : technicianBridgeResolveNoArgsFlat(englishCommon!, englishTechnician, flat));");
out.push("  }");
out.push("");
out.push("  return UiStrings.fromBundled(");
out.push("    resolve: resolve,");
out.push("    resolveFlat: resolveFlat,");
out.push("    resolveNoArgs: resolveNoArgs,");
out.push("  );");
out.push("}");
out.push("");
const content = out.join("\n");

if (CHECK) {
  const cur = existsSync(OUT_PATH) ? readFileSync(OUT_PATH, "utf-8") : null;
  if (cur !== content) {
    console.error("CHECK FAIL: lib/src/generated/platform_bridge.dart differs from fresh generation");
    console.error("Run: node tools/loc/generate_ui_bridge.mjs");
    process.exit(1);
  }
  console.log(`CHECK PASS: platform_bridge.dart matches fresh generation (${cases.length} cases, ${noArgCases.length} paramless; platform ${platformCases.length}, workshop ${workshopCases.length}, technician ${technicianCases.length})`);
} else {
  mkdirSync(path.dirname(OUT_PATH), { recursive: true });
  writeFileSync(OUT_PATH, content, "utf-8");
  console.log(`Wrote lib/src/generated/platform_bridge.dart (${cases.length} cases, ${noArgCases.length} paramless; platform ${platformCases.length}, workshop ${workshopCases.length}, technician ${technicianCases.length})`);
}
