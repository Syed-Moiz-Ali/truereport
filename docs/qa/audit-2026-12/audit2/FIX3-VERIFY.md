# FIX.3 verification — re-run evidence (2026-12-13)

Stack relaunched on FIX.3 code (`run-backend.ps1` + apps 8143/8144/8145); `/actuator/health` UP; all apps HTTP 200. Evidence: `evidence/fix3/FIX3-verify.json` (driver `tools/qa/audit/fix3_verify.py`).

| Fix | Commit | Pinned tests | Live re-run |
|---|---|---|---|
| D-C2/D-FF-11 offline drain | `ac89da76` | `sync_service_drain_test` (3): clean drain order + octet-stream asserted; forced conflict (both payloads, evidence waits, use-server drains); interrupted complete (500) resumes without duplicate/re-PUT | V-DRAIN-01 PASS (2 VERIFIED evidence rows via octet-stream PUTs, DEFECT save accepted) |
| D-FF-03 evidence minimums | `c70dbc26` | `EvidenceRuleMinimumsTest` (snapshot-rule surgery over HTTP); client fixture/test updates | V-DRAIN-01 (2,0 rule accepted), V-MINVID-01 (0,0 accepted with nothing), V-MINVID-02 (2,1 without video → 422 `videos` field), V-MINVID-03 (video added → 200) |
| A-FF-04 multipart envelope | `b48e24cd` | `MultipartErrorContractTest` (4) | V-MULTI-01…04 PASS (malformed/`{}`/missing-part → 400 `BAD_MULTIPART`; oversized → 413 `UPLOAD_TOO_LARGE`; no default shape/stack trace) |
| D-FF-04/D-FF-05 translation authoring | `4834862e` | `TranslationPublishAggregationTest`; dialog widget test (3 blockers, 3 per-row links, deep-link params) | V-TRANS-01…03 PASS (PENDING_REVIEW rows + desk queue), V-AGG-01 PASS (one 409, 12 issues, ITEM+ISSUE_FIELD, `state` per issue) |
| A-FF-01 follow-up 410 | `20087e51` | `PublicLinkGoneTest`; `OpenApiContractTest` (410 assertions) | V-LINK-01…05 PASS (active 200 page+pdf; unknown 404; revoked 410 branded page + bodyless 410 pdf; rotated token 200; expired 410) |

## Root causes

- **415 (D-C2):** the evidence content endpoint consumes only `application/octet-stream`. The interactive upload queue already sent that; the offline drain (`SyncService._syncCleanEvidence`) sent the evidence mime (`image/jpeg`) → 415 on every drained photo. One-line fix at the drain call site. Compounding bug: the drain’s dedupe treated any server row with the same sha as done — including the `PENDING` row the failed PUT left behind — so retry marked undelivered evidence received. Drain now: assessments before evidence per item (evidence for a failed/conflicted assessment is not attempted, so no orphan rows), resume `PENDING`/`UPLOADED` rows by sha on the same server id (PUT skipped when `UPLOADED`), complete, then mark applied; thrown 409s record a conflict (client payload) and stay `CONFLICT`-visible.
- **minVideos (D-FF-03):** server `requirements()` floored videos at 1 (photos at 1/2) via `Math.max` over published rules, so `minVideos=0` still demanded a video. Now an explicit per-result rule is enforced exactly (zeroes included); the default (DEFECT 2 photos, else 1 photo, never a video) applies only with no published rule. Client `EvidenceRequirement.forResult` mirrors it.
- **Multipart 500 (A-FF-04):** no handler existed, so multipart resolution failures fell to Spring’s default error shape. Added `BAD_MULTIPART` (400) / `UPLOAD_TOO_LARGE` (413) handlers; advice ordered highest-precedence so they win over `spring.mvc.problemdetails` ErrorResponse handling for those types (guide-images is the only multipart endpoint; evidence/vehicle-photo are binary PUTs).
- **Dropped translations (D-FF-05):** `saveOverlays` skipped every non-English entry (and English equals the default, so nothing persisted), and legacy `*Ar` create fields were never merged. Now provided translations persist as `PENDING_REVIEW` `AUTHORED` rows in `content_translation` (correct source hash), including merged legacy fields.
- **One-at-a-time gate (D-FF-04):** item publish checked ITEM overlays, then issue fields one-by-one; template publish/approve checked TEMPLATE then items. All publish paths now aggregate every group into one 409 whose issues carry `entityType/entityId/field/lang/state`.

Aggregated blocker payload shape (live):

```json
{"entityType":"ITEM","entityId":"01a26e7b-…","field":"label","lang":"es",
 "reason":"PENDING_REVIEW","state":"PENDING_REVIEW"}
```

Full suites: `mvn -B test` **154 run / 0 failures** (4 skipped), flutter **450 + 281 + 360 all passed**, `npm run gate` PASS 0, bundle parity 8/8 PASS. Local Maven runs require env exported from gitignored `server/.env.local`; Python drivers need `AUDIT_QA_PASSWORD` (values never committed).
