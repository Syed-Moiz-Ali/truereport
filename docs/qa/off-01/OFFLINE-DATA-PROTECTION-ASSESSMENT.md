# OFF-01 - Offline Data Protection Assessment (Technician app)

Status: ASSESSMENT - the mitigation choice is a founder decision (no security
policy is changed by this document).

Requirement: `docs/enterprise-plan/reconciliation-audit.md` §6 (approved
2026-12-16) - a written assessment of SQLCipher vs platform file protection vs
founder-signed residual risk, plus a rooted-device acceptance test, before pilot
devices hold customer evidence. The audit (`20-CONSOLIDATED-DEFECT-REGISTER.md`
OFF-01) confirmed no artifact exists.

## 1. What is stored locally today

The technician offline store is one SQLite database, `truereport_offline`
(`client/apps/technician_app/lib/src/offline/offline_database.dart`), opened
plaintext with no key (`driftDatabase(name: ...)`, `:73-81`).

| Data class | Table / source | Examples | PII |
|---|---|---|---|
| Customer information | `offline_jobs.payload_json`, cached job JSON, `sync_operations.payload` | name, phone, email | yes |
| Vehicle information | same | VIN, plate, make/model/year, odometer | yes |
| Inspection answers | `dynamic_assessments`, sync op payloads | result codes, scores, notes, issue values, measurements | some free text |
| Photos / videos | `evidence_blobs` (raw BLOB + sha256) | vehicle and item evidence | yes (plates, documents, people) |
| Documents / signatures | `evidence_blobs` (DOCUMENT mime), signature payloads if queued | battery-tester PDFs, OBD reports, signature image | yes |
| Guide content | `guide_blobs` | non-sensitive guide images | no |
| Pending sync records | `sync_operations`, `sync_conflicts` | payloads above plus server/client conflict copies | yes |
| Template/checklist caches | `local_store` | frozen checklist JSON (labels, options) | no |

Authentication material is **not** in this database: the session JSON is in
platform secure storage under `truereport.session` (`session_store.dart:13-17`).
That protects the tokens, not the evidence.

Account separation exists (organisation/workshop/user columns on every offline
table, wipe on account change, rebind on branch switch, unsynced queue kept -
`offline_store.dart:248-286`), but separation is not protection: anyone who can
read the file reads every account's rows.

## 2. Threat model

| Threat | Today |
|---|---|
| Lost/stolen device, screen lock defeated | DB readable if the attacker can reach app storage (root, backup, forensic image) |
| Rooted/jailbroken device or malware with app-data access | DB readable |
| Shared device, second user | account-scoped reads, but raw file still holds the first user's unsynced queue (kept deliberately for recovery) |
| Web build | Drift WASM storage in the browser profile - same plaintext property |
| Disk-level encryption (OS) | helps against powered-off theft but does not stop a rooted/unlocked device - explicitly not accepted as sufficient by the approved audit |

## 3. Options

### A. SQLCipher for the Drift database (recommended for mobile)

- Open the DB with a key held in platform secure storage (Keystore/Keychain via the
  existing secure-storage dependency), `sqlcipher_flutter_libs` + `PRAGMA key`.
- Pros: full at-rest encryption of every table/blobs; transparent to the store's SQL;
  the key never lives in the file; industry-standard.
- Cons: new dependency and binary size; key lifecycle (create once, rotate on
  account change), migration of the existing plaintext DB (`sqlcipher_export` into a
  new file, then delete the old one - secure deletion is best-effort), a small
  performance cost on large evidence BLOBs, and **no SQLCipher for the web build**
  (Drift WASM) - web needs a documented residual.
- Migration and crash recovery: migrate on first launch behind the existing
  schema-version machinery; if the process dies mid-migration, keep the plaintext
  original until the encrypted copy is verified (read-back counts), then delete.

### B. Platform file protection only

- iOS Data Protection classes on the app container; Android file-based encryption.
- Pros: no app code, no key management.
- Cons: does not stop a rooted/unlocked device; the approved audit says OS-level
  encryption is *additional*, not a substitute. Alone it would leave the pilot gate
  effectively open and require the founder's signed risk.

### C. Selective app-layer encryption of evidence/PII fields

- Encrypt `evidence_blobs` bytes and PII columns with a secure-storage key using the
  existing crypto patterns.
- Pros: no new native dependency; leaves template caches readable.
- Cons: partial (metadata, notes, structure stay readable), more code paths to get
  wrong, harder queries over encrypted payloads, and the key handling is the same
  work as A without A's completeness.

### D. Signed residual-risk acceptance

- Founder accepts the risk in writing with the mitigation list (short retention,
  post-sync cleanup, OS encryption, device management). Legitimate but should be
  chosen knowingly; the approved audit requires it only when encryption is rejected.

## 4. Recommendation

**A for mobile (SQLCipher, key in secure storage) plus OS file protection, with a
signed residual-risk note for the web build and for secure-deletion limits.**
Fallback if the founder rejects the dependency: **D signed explicitly**, with C as
an optional partial mitigation. B alone is not sufficient.

## 5. Rooted-device acceptance test (required either way)

1. Build a release-profile app, sign in on a device/emulator, capture one photo,
   save one assessment, leave one op unsynced.
2. On a rooted/jailbroken image (or via an adb backup/forensic pull with root),
   try to open the DB file without the key: must fail (encrypted) or be the signed
   residual (D).
3. With the key from platform secure storage, the app must read the queue back
   intact; the plaintext file must not exist after migration.
4. Confirm the key and evidence never appear in logs.
5. Record device/OS/build, commands and output in `docs/qa/off-01/`.

## 6. Decision needed

Founder chooses A (recommended), B, C or D; then the implementation card lands with
the migration and the rooted-device test. Until then OFF-01 stays OPEN.

## 7. Implementation note (REC-03, 2026-12-23)

Founder decision 2026-12-23: **option A approved** (SQLCipher + secure-storage
key; web residual documented). Landed in
`client/apps/technician_app/lib/src/offline/` (`offline_database_key.dart`,
`offline_database_migrator.dart`, `offline_database_security*.dart`, wired in
`offline_database.dart`).

- **Compatibility finding (package names):** the assessment's
  `sqlcipher_flutter_libs` is obsolete with `package:sqlite3` 3.x (0.7.0+eol
  does nothing; Drift 2.35.3, Flutter 3.47.9 here). SQLCipher is selected
  through the sqlite3 build hook user define `source: sqlcipher` in the
  workspace root `client/pubspec.yaml` (hooks read the workspace pubspec only,
  so the app-level pubspec cannot scope it). Verified on the Windows test host:
  `PRAGMA cipher_version` = `4.19.0 community`.
- **Key:** 32 bytes from `Random.secure()`, lower-case hex, created once and
  stored in `flutter_secure_storage` under `truereport.offline_key`; issued as
  a SQLCipher raw key (`PRAGMA key = "x'…'"`) before any read. Never in
  SharedPreferences, the database, or logs.
- **Migration:** plaintext -> `ATTACH … KEY` + `sqlcipher_export`, verified
  (per-table row counts including `sync_operations`, `user_version` and
  `PRAGMA integrity_check`) before a two-rename swap; WAL frames are
  checkpointed first. The plaintext original is kept as `<db>.bak` (rotated to
  `.bak.<timestamp>` if a second migration runs) and removed only after the
  on-device acceptance.
- **Web build:** drift WASM has no SQLCipher, so web keeps browser storage and
  logs a warning; `offlineDataProtectionFor(isWeb: true)` is
  `OfflineDataProtection.webResidual` and no secure-storage key is created
  there. (sqlite3 3.x publishes a `sqlite3mc.wasm` asset - encrypting the web
  build is possible in a later card, not claimed here.)
- **Rooted-device acceptance:** OUTSTANDING - the plan/checklist is
  `ROOTED-DEVICE-TEST-PLAN.md`; it cannot run without a rooted device.
