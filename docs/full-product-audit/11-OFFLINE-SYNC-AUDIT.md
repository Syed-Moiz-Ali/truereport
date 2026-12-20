# 11 — Offline & Synchronization Audit

*HEAD `d844a814` · architecture code-reviewed; stress scenarios BLOCKED (need a device/emulator and a running backend).*

## Architecture verified in code

- Drift/SQLite store with tables: `local_store`, `sync_operations`, `evidence_blobs`, `guide_blobs`, `dynamic_assessments`, `sync_conflicts` (`offline/offline_store.dart`).
- Clean payload caching: whole checklist / jobs page / evidence list JSON persisted; providers fall back to cache **only on network failure**.
- Sync queue is per-operation with states PENDING/SYNCING/FAILED/CONFLICT, drain order assessments-before-evidence, evidence resume by sha256 against server rows (never duplicates), idempotency keys on mutations.
- Conflicts persist both payloads and are resolvable in-app; server has resolve endpoints.
- Storage lifecycle/cleanup exists (`storage_cleanup.dart`, `storage_lifecycle.dart`) — an earlier finding (unbounded RECEIVED evidence) has been addressed; retention policy should still be read and confirmed.
- Server side: worker leases (M6-05), optimistic versions + unique constraints capture create races as conflicts.

## Stress scenarios required by the brief

| Scenario | Status | Notes |
|---|---|---|
| Network disappears during inspection | BLOCKED | Save queues offline (code path exists) |
| Network disappears during media upload | BLOCKED | Evidence queue keeps op; resume by sha |
| App crash / device restart mid-item | BLOCKED | Needs device test |
| Session expires while offline | CODE-REVIEWED | Restore keeps session on non-401 failure; refresh after reconnect may sign out mid-work → verify no queued data is lost |
| Same sync request retried multiple times | CODE-VERIFIED design | Idempotency keys + sha resume; runtime untested |
| Multiple queued jobs synchronized | BLOCKED | |
| Template changes while offline | CODE-REVIEWED | Job pinned version; checklist cache serves the pin |
| Technician suspended while offline | BLOCKED | Expect 403 after reconnect; queued work must not vanish |
| Branch assignment changes | BLOCKED | |
| Job reassigned/cancelled | BLOCKED | |
| Evidence upload incomplete | CODE-VERIFIED design | Resume path |
| Server temporarily unavailable | CODE-VERIFIED design | FAILED ops retried on next manual sync |
| Device storage nearly full | BLOCKED | No quota handling evidence found |

## Findings

| ID | Severity | Finding |
|---|---|---|
| OS-01 | P2 | No automatic retry/backoff: failed operations wait for a manual sync trigger. (Registered earlier as T-G4; re-check at HEAD in case it changed.) |
| OS-02 | P2 | No evidence of storage-full handling; evidence blobs can be 20 MB each. |
| OS-03 | P2 | Re-saving an item replaces the queued operation row (INSERT OR REPLACE resets to PENDING); a FAILED/CONFLICT op state can be masked. Server-side version checks still protect data, but the UI state may mislead. Re-verify at HEAD. |
| OS-04 | P3 | Session expiry offline: queued data should survive sign-out; verify. Historical T-G1 (offline DB not user-scoped) was planned for Drift v2 (M1-11); re-check current schema for user/org scoping. |

## Verdict

**Well-architected, not stress-verified.** The queue/conflict/idempotency design is among the strongest parts of the product. Silent-loss behaviour under crash, storage pressure, suspension and reassignment remains UNTESTED and must be exercised before pilot.
