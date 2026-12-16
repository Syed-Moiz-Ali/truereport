Status: DRAFT, last updated 2026-12-16

# Reconciliation Audit — Enterprise Master Plan (founder conditional approval 2026-12-16 applied)

## 1. Verified implementation status (from git, 2026-12-16)

| Stream | State | Evidence |
|---|---|---|
| M0 | **DONE** (10/10; M0-02 rotation done, history purge deferred by exception) | PROGRESS rows; merged PR #1 |
| M1 | M1-01 ✓ M1-02 ✓ M1-03 ✓ (PR #4) M1-04 ✓ incl. enforce V164 (PR #2/#3); M1-05..M1-11 + JC-01..06 TODO | git log `77cf8278`, `d649a9a2` |
| M2 | M2-01 ✓ (`26aea960`, on feat branch, unmerged at audit time); M2-02..05 TODO | git log |
| L (localization) | L0-01, L1-01, L1-02, L2-01, L2-02, L2-03 DONE (branches exist; static-UI objective complete per PROGRESS head); L3-01 blocked on M2-03; L4-01 unblocked post M1-04; L5/L6 post-pilot | PROGRESS head 2026-12-16 |
| Flyway | Repo max **V165** (this pass). All spec numbers V159+ are proposals — renumber max+1 at implementation (AGENT-PLAYBOOK §c stands) | `git ls-files` max=165 |

## 2. Contradiction register (fixed in this pass)

| # | Contradiction | Fix applied |
|---|---|---|
| C-01 | PROGRESS head: “M0-09 PARTIAL / M1 gated” vs rows showing DONE | Head rewritten (see PROGRESS.md Current focus) |
| C-02 | Q131/Q132 used twice (signature/stage in technician-redesign.md:151-152 vs sharing/storage-key in reports-documents-redesign.md:118-119) | Reports-doc IDs renumbered **Q135/Q136** in that file |
| C-03 | Additive-only policy vs planned 410 removals | Policy clarified: additive = no breaking change *without deprecation window*; 410 after evidence window is the sanctioned path (AGENT-PLAYBOOK §d note appended) |
| C-04 | M2-03 single mega-card load-bearing for L3/C2/O1/R2 | **Split into M2-03A (master data) + M2-03B (reporting)** — see §4 |
| C-05 | Templates initiative missing while T-10/Q128/stages depend on it | Placeholder only: TPL-00 audit card registered (PROPOSED); no architecture assumed |
| C-06 | START-HERE preconditions present-tense though M0 done | Status appendix added; historical text preserved |

## 3. Pilot scope — CORRECTED (product-complete pilot)

 supersedes the infrastructure-only pilot in readiness Part 5 §4. **Pilot-essential:**
 M0 ✓ · M1-03…M1-11 core + JC-01..06 · M2-01 ✓, M2-02, M2-03A/B · M3-01..05 (manual invoicing) ·
 L3-01 · O1-01/O1-02/O2-01 · C0-01/C1-01/C2-01/C4-01(measurement correctness) ·
 R0-01/R1-01/R2-01/R2-02 · T-01/T-02/T-04/T-06/T-07 · M6-01 proxy/TLS · M6-02 backups+drill ·
 M7-04 demo · GAP-09 sweep. **Platform-created orgs suffice for pilot**; public signup
 (M7-01) is launch-tier. Disciplines in pilot offering: Battery, Electrical, Tyre/Alignment,
 Pre-Drive, Road Test, Post-Drive — as configured content on the one engine (C4 starter sets).
 **Launch tier:** M4 remainder, M5 (keys/webhooks/providers), M3-06/07 consoles, M7-01/02/03/05/06,
 GAP-01/06/10/12/14-18. **Deferred:** SSO build (M5-09), gateway live (M5-08), L5 removal,
 GAP-03 build, hardware integrations, per-branch branding.

## 4. M2-03 split (verified boundaries)

- **M2-03A Master data:** `MasterContentService` split (categories/items/config/
  equipment/reasons/guide-images), V169 clean tables for reasons/equipment/dropdowns,
  LocalizedContent writer consolidation. Consumers: C1/C2, O1, L3.
- **M2-03B Reporting:** `ReportService`/`PublicReportService` clean-first dispatch,
  `LegacyReportService` extraction, `PlatformJobDocumentService` single-primary path
  (with R1-01), snapshot-compat fixtures. Consumers: R0/R1, M4-05.
Each card independently verifiable; M2-03 original row marked SUPERSEDED in PROGRESS.

## 5. Immutability across the lifecycle (strengthened requirement)

Verified today: checklist pins **lazily** — `loadChecklist(job, true)` at checklist
fetch/complete (`TechnicianInspectionService.java:204,658`, insert at `:1059`), while
assessment saves use `loadChecklist(job, false)` (`:248`) which can build from *live*
config if no snapshot exists yet. **Requirement (new, owned by M1-03 follow-up card
M1-12):** pin the snapshot **at job creation** (admin- and technician-created alike,
including offline replay: server pins from the templateVersionId captured at local
creation, even if template later retired/edited); thereafter all execution derivation
(bands, evidence rules, options) reads **only** the pinned snapshot; sync mutations
carry snapshot hash and server rejects mismatches with a conflict (never silent
re-pin). Offline-created jobs: local payload freezes templateVersionId + item codes;
replay pins server-side from that version — version retired between → pin still succeeds
from frozen version rows (versions are immutable, so this is safe). This closes the
first-fetch race and the offline-replay drift simultaneously.

## 6. Offline data protection (reassessed — not dismissed)

Verified: Drift DB is **plaintext** (no SQLCipher; evidence bytes raw BLOBs,
`offline_database.dart:51,69`); session tokens sit in secure storage.
Requirements adopted: (1) tenant/user columns + wipe-on-account-change (M1-11, already carded);
(2) **evaluate SQLCipher (or platform file-based encryption) in M1-11** with acceptance =
DB file unreadable without key on a rooted-device test image, key in platform secure
storage, migration preserving queue; if rejected, documented residual-risk acceptance by
founder required before pilot (evidence photos contain plates/documents);
(3) blob cleanup only post-server-confirm + hash verify (T-05 stands);
(4) lost-device runbook: revokeSessions exists server-side (`HierarchyService.java:524`)
+ GAP-04 session list UI. Disk encryption at OS level is *additional*, not a substitute
for app-layer decision — recorded here so it isn't waved away.

## 7. Offline replay abuse prevention (JC hardening)

Server cannot trust "offline-created" claims: online creates enforce meter at create
time; replayed creates are accepted-but-flagged (decision #9/D-J4) **but** bounded:
per-user replay-create rate (reuse JC-02 limiter applied at replay too), replay must
carry client-generated UUIDv7 + idempotency key (server dedupes), jobs created_at
server-stamped at replay (client timestamps informational only), suspended orgs'
replays retained-not-inserted. Online bypass attempt (claiming offline while online):
indistinguishable technically — mitigated by meter flagging + invoice true-up (M3),
accepted residual documented.

## 8. Card inventory & estimates (recalculated)

Registered cards: M0 10 (done) · M1 11 · JC 8 · M2 6 (3A/3B split) · M3 8 · M4 7 ·
M5 9 · M6 12 · M7 11 (incl. 09–11) · GAP 18 · L 11 · O 11 · C 11 · R 7 · T 12 ≈ **162 cards**.
Complexity classes (drivers: migrations ×2, apps touched ×1.5, offline ×1.5, security ×1.5):
pilot-essential ≈ 58 cards weighted ≈ **85 dev-days** → 2 devs ≈ **9–11 weeks elapsed** incl. QA/review;
public launch remainder ≈ 104 cards weighted ≈ **170 dev-days** → +4–5 months elapsed.
Assumptions: no new initiatives mid-flight; Templates audit (TPL-00) adds 1 card (S→M unknown until reviewed).

## 9. Templates placeholder (not specified)

TPL-00 (PROPOSED): read-only templates architecture review (platform+workshop builders,
versioning, ownership, stage requirements) → founder-reviewed design doc.
T-10/R-stage work stays blocked on it. Existing builders verified present:
platform `template_builder_page.dart`, workshop `template_builder_page.dart` +
`WorkshopTemplateService.java:44`, `PlatformTemplateService.java:28`.

## 10. Founder decisions consolidated (still open)

D1 sub-roles (decided b) · D4 pricing (a, competitor check owed) · backup target name ·
DNS-01 result · apex domain · restore deputy name · vendor names (SMS/WhatsApp/gateway) ·
accountant VAT sign-off · legal DPA/Terms drafts · Q110 German · Q111 queue · Q114–116 option sets ·
Q117–120 categories · Q121–122 starter packs/paid tiers · Q125 outdated-marking verify ·
Q126 per-field evidence deferral · Q127 hardware deferral · Q128 stage depth · Q129 aggregation ·
Q131 signature policy · Q132 stage gates · Q134 Drift schema · Q135/Q136 reports sharing/storage-key.
All tracked in open-questions.md; none blocks M2-02 start except Q105/Q97-class infra items for their own cards.

## 11. Next card

**M2-02** (unchanged). GAP-09 sweep folds into its pre-reads. M2-03A/B replace M2-03 in sequence after M2-02.

## APPENDIX 2026-12-16 (founder final corrections — applied)

- **Pilot closure expanded:** T-03 (score consistency), T-05 (storage lifecycle), T-06 (field-role metadata), T-07 (dynamic measurements), essential O3 (picker + field-specific), C5-01, R2-02, R5-01, JC-07, JC-08 are **pilot-essential** and included explicit in §3's pilot set via their host cards (T-03/T-06/T-07 execute through T-track cards verified inside C4-01/C5-01; JC-08 through M3-02/M3-04). No duplicate cards created.
- **Immutability strengthened:** pinning must cover the *entire executed configuration* (options, bands, units, evidence rules, translations), not templateVersionId alone. New requirement **M1-12**: snapshot pinned **at job creation** (offline: at replay from captured templateVersionId + frozen payload) with hash-checked sync mutations; mismatch = conflict, never silent re-pin. Verified gap: today pinning is lazy at first fetch (`loadChecklist(job,true)` :204,658) while saves use `loadChecklist(job,false)` (:248) on possibly-live config.
- **Offline device protection is a mandatory pilot gate:** M1-11 must produce a written assessment (SQLCipher vs platform file protection vs founder-signed residual risk) with a rooted-device acceptance test *before* pilot devices hold customer evidence. OS disk encryption alone does not close this.
- **Replay abuse:** offline-claimed creates are indistinguishable from online — bounded by JC-02 rate limit applied at replay + server-stamped timestamps + meter flagging (M3); raw client timestamps never trusted.
- **TPL-00** remains a read-only placeholder. **M2-03 split ratified** (A master-data / B reporting). Estimates in §8 superseded by card-weighted count in PROGRESS approvals session (pilot ≈85 dev-days).

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
