# OFF-01 / REC-03 - Rooted-device acceptance test plan

Status: **OUTSTANDING** - written, not executed. It needs a rooted Android
device/emulator or a jailbroken iOS device, which this workstation does not
have. It is never marked passed from a desktop run: the automated suite proves
the encryption and migration logic on the Dart VM, this plan proves the
at-rest property on a device where the attacker has app-data access.

Requirement: `docs/enterprise-plan/reconciliation-audit.md` §6 (rooted-device
test image, key in platform secure storage, migration preserving the queue) and
the assessment `OFFLINE-DATA-PROTECTION-ASSESSMENT.md` §5.
Implementation: SQLCipher via the `sqlite3` build hook, key in
`flutter_secure_storage` (`truereport.offline_key`), plaintext migration kept as
`<db>.bak`.

## Environment to record

| Field | Value (fill when run) |
|---|---|
| Device / image | |
| OS version / build | |
| App version (`pubspec` version + git sha) | |
| Flutter version | |
| Root method (adb root, Magisk, jailbreak) | |
| Tester / date | |

## Prerequisites

- A release-profile build of the technician app (`flutter build apk --release`
  or the iOS equivalent) signed in on the device.
- Root access (Android: `adb root` on an eng/userdebug image, or Magisk; iOS:
  a jailbroken device or a decrypted backup tool).
- `sqlite3` CLI (plain) and a SQLCipher-enabled CLI for the positive control.
- Test data: one captured photo, one saved assessment, one operation left
  unsynced (airplane mode before capturing).

## Steps

1. Sign in, capture a photo, save one assessment, leave the sync queue with at
   least one PENDING operation (verify in the app's sync screen). Close the app.
2. Locate the database. The path is `getApplicationDocumentsDirectory()` +
   `truereport_offline.sqlite`:
   - Android: `/data/data/<applicationId>/app_flutter/truereport_offline.sqlite`
   - iOS: `<app container>/Documents/truereport_offline.sqlite`
   - Windows/macOS/Linux desktop: the platform documents directory.
   ```
   adb shell su -c "ls -l /data/data/<applicationId>/app_flutter/"
   adb shell su -c "cat /data/data/<applicationId>/app_flutter/truereport_offline.sqlite" > pulled.sqlite
   ```
3. Header check - must NOT be the plaintext SQLite header:
   ```
   xxd -l 16 pulled.sqlite        # expect random bytes, not "SQLite format 3"
   ```
4. Open without the key - must fail:
   ```
   sqlite3 pulled.sqlite ".tables"        # expect: file is not a database
   sqlite3 pulled.sqlite "select count(*) from sync_operations"
   ```
5. Wrong key - must fail (negative control):
   ```
   sqlcipher pulled.sqlite
   sqlite> PRAGMA key = "x'<64 hex chars, NOT the device key>'";
   sqlite> .tables                       # expect: file is not a database
   ```
6. Queue intact through the app: relaunch the app (key read from platform
   secure storage), confirm the unsynced operation and the evidence are still
   listed and can sync once online. Record the counts before/after.
7. Plaintext residue: the only plaintext copy allowed is the documented backup
   `<db>.bak` from the one-time migration (plus rotated `.bak.<timestamp>` if a
   migration ran twice):
   ```
   adb shell su -c "ls -l /data/data/<applicationId>/app_flutter/"
   ```
   A `.bak` with the plaintext header is expected immediately after the first
   encrypted launch; it must be removed once this acceptance passes (see
   Cleanup).
8. Logs: no key material in logcat:
   ```
   adb logcat -d | findstr /i "offline_key pragma key x'"
   ```
   Expect no hex key. The only offline log lines are the migration summary
   (table count + queued operations, no key) and, on web, the residual warning.
9. Account isolation unchanged: sign out (queue kept), sign in as another
   account (account-change wipe), confirm the queue is retained but not
   visible to the new account, and the first technician recovers it on
   re-login (existing M1-11 behaviour on the encrypted DB).

## Pass criteria

- [ ] Step 3: encrypted header (not `SQLite format 3`).
- [ ] Step 4: unreadable without the key.
- [ ] Step 5: unreadable with a wrong key.
- [ ] Step 6: queue and evidence intact after restart; sync completes online.
- [ ] Step 7: no plaintext database beyond the documented backup.
- [ ] Step 8: no key in logs.
- [ ] Step 9: sign-out keeps, account change wipes, no cross-account reads.
- [ ] Backup deleted after acceptance and the app still opens the database.

## Cleanup (documented migration step)

The plaintext `<db>.bak` exists only to make the one-time migration
recoverable. After this acceptance passes:

```
adb shell su -c "rm /data/data/<applicationId>/app_flutter/truereport_offline.sqlite.bak*"
```

then relaunch and confirm the app still reads its queue. Until that is done
the backup is a known plaintext copy of the pilot data - do not leave it on a
pilot device.

## Web build (out of scope for this test)

The web build cannot run SQLCipher against drift's WASM executor. It keeps the
browser-storage path and logs a warning; `offlineDataProtectionFor(isWeb: true)`
returns `OfflineDataProtection.webResidual`, and the app never claims
encryption there. A browser-profile forensic test is the web residual accepted
by the founder decision, not part of this device test.
