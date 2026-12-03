# Architecture decisions

## ADR-01 — State model and compatibility
The audit target says OPEN then describes ACCEPTED as an operational state. Acceptance belongs to assignment, not job status. Target operational model: DRAFT → OPEN → IN_PROGRESS → SUBMITTED → APPROVED → CLOSED; CANCELLED is terminal. Review: NOT_SUBMITTED/PENDING/APPROVED/CHANGES_REQUESTED; publication: UNPUBLISHED/ACTIVE/REVOKED; assignment: INVITED/ACCEPTED/DECLINED/REVOKED. Rework returns to IN_PROGRESS, preserves immutable submissions and opens a new revision. Publication never implies inspection approval. Historical public links must be revoked independently of inconsistent job metadata.

Compatibility implementation must keep existing names until all stored rows, APIs and clients can migrate together; do not rename isolated status checks. The initial security changes retain current operational/API names. Target model is planned, not implemented.

## ADR-02 — Publication authority
WorkshopJobAdminService.publish is the only clean-domain publication command. Report activation must delegate through it, including existing active links. Consent, approval and translation checks belong there. One ACTIVE database row per job; expired ACTIVE rows must be revoked before replacement. Unpublish/revoke close every active row and clear current publication time. Earlier report revisions remain immutable and revoked URLs deny content.

## ADR-03 — Evidence mutation serialization
Evidence mutation and submission must lock the same tenant-and-assignment-scoped job row for the transaction, then validate editable state. A status check alone leaves a submission/delete race. Only VERIFIED assets count toward submission. Deduplication is job scoped.

## ADR-04 — Roles
Platform admin manages master content and workshop identity, with no cross-tenant job access. Workshop admin manages only its workshop jobs/review/publication. Technician inspects only currently assigned jobs. Public readers require active, unexpired token and approved published job. Existing approval separation is retained; no new maker-checker business policy invented.

## ADR-05 — Search semantics and rotation
PII search is exact after normalization, never substring matching or plaintext indexing. HMAC keys are purpose-derived from configured encryption keys; tokens also bind workshop and field. New writes use active key; queries include retained ring keys. Removing an old key requires re-encryption/reindex operational migration first, just as decryption does. Startup backfill indexes previously unindexed rows in bounded batches with a version guard; existing jobs are not decrypted per list row for duplicate checks.

## ADR-06 — Historical assignments and scope
Historical assignments remain ACCEPTED to preserve valid ongoing/offline work. New create/reassign operations set INVITED. Acceptance is independent of operational status. Decline closes history and removes access; reassign/unassign/cancel clears the signature requirement so another technician cannot submit under a prior signature. Reopen changes-requested work requires a new signature while retaining prior signed submission metadata/storage references.

## ADR-07 — Template retirement and context
A retired master item blocks creation of new jobs from templates containing it. Existing pinned jobs remain usable. The template scope column describes ownership (PLATFORM/WORKSHOP), not inspection scope; job inspection scope derives from service_type. Existing historical null context cannot be reconstructed reliably and is not silently filled from current mutable template metadata.

## ADR-08 — Duration and closure
User explicitly selected per-job duration. Scheduled work requires a positive duration; no invented historical duration. Bookings use half-open intervals and serialize on technician membership before job locks. Unknown historical duration is visible as a warning. Closure follows a manually recorded customer receipt acknowledgement with actor/time/reason; it does not silently revoke a valid publication, which remains independently revocable.

## ADR-09 — Historical signature and unused outbox
New approved snapshots include captured signature bytes and metadata with verified SHA-256 integrity, preserving the displayed signature when the mutable capture row later changes. Historical report snapshots remain unchanged. The hash is content integrity, not a digital signature/certification claim. No repository consumer exists for platform_outbox_events: stop unused writes and remove the unused service, preserving historic rows/schema and operational audit/notification mechanisms.

## ADR-10 — Retention decision
User explicitly chose: keep records until an administrator configures retention. Permanent cleanup must remain disabled by default; no automatic evidence/report/PII purge period is inferred. Historical report/submission preservation continues until a separately configured retention policy explicitly authorizes deletion. Existing legacy retention is disabled unless enabled through configuration. Clean-domain retention configuration/implementation remains required before advertising cleanup support.

## ADR-11 — Translation review after inspection approval
Inspection approval remains independent of publication consent and translation readiness. An approved report version is never rewritten. If reviewed display copy changes before a later publication, append a render revision using the same frozen inspection score/findings/signature and source fields. Publish binds its link/documents to that revision. The configured translation review gate is preserved; no automatic human-review approval occurs in production.

## ADR-12 — Customer analytics identity
Dashboard customer groups are normalized customer names, not a claim of distinct people (the application has no customer entity identifier). Use tenant/field-scoped HMAC under the existing application root key for a stable grouping token across PII data-key rotations. No plaintext searchable/grouping name is stored. Root-key rotation already requires secret/token migration; it must also reset customer_identity_indexed and reindex this token. Counts aggregate in MySQL; decrypt only the top five display names. V156 backfill is indexed, bounded to 200 rows and guarded by job version.
