# Batch 2 report — security + validation (S3)

## QD-1 — evidence content sniffing
New `media.EvidenceContentInspector`: magic-byte check per declared MIME
(JPEG/PNG/HEIC/HEIF/WebP, MP4/WebM/QuickTime, PDF), ImageIO decode check for
JPEG/PNG (incl. documents carrying images), markup/script payloads rejected
up front (`CONTENT_NOT_ALLOWED`, code `EVIDENCE_CONTENT_REJECTED`).
Wired into `uploadEvidence` after the SHA check; init keeps declared
size/sha/type gates plus max-size caps. `nosniff` serving unchanged.
Tests: `EvidenceContentInspectorTest` 8/8 (HTML-as-jpeg, SVG-as-png,
PNG-as-jpeg, truncated jpeg, real jpeg/png, PDF vs HTML, mp4 magic vs text,
empty). Manual: spoof/photo/video matrix + oversize on live API.

## QD-2 — signature validation
New `technician.SignatureRules` (pure, unit-tested): name ≥ 2 chars
(`NAME_TOO_SHORT`), MIME allowlist png/jpeg (`MIME_NOT_ALLOWED`), base64
decode (`BASE64_INVALID`), 1MB cap (`PAYLOAD_TOO_LARGE`); service additionally
requires ImageIO-decodable bytes (`IMAGE_INVALID`). Signed output now carries
Z (`InstantTimes.formatUtc`).
Tests: `SignatureRulesTest` 8/8 (incl. Phase D "abc" case → rejected).
Manual: signature matrix on live API.

## QA-A2 — pagination
New `shared.web.PageValidator` (`page >= 0`, `1 <= size <= 100`, else 400
`INVALID_PAGINATION`). Applied to workshop list, technician list, audit
`page`, content units, review queue (previous silent clamps incl. audit's
200-cap removed).
Tests: `PageValidatorTest` 4/4 (`-1`, `0`, `99999`, `100`).
Manual: edge matrix on live API (workshop/tech/audit/review endpoints).

## QB-5 — workshop uniqueness (D3)
`WorkshopRepository.findByContactEmailIgnoreCase` + `ensureContactEmailUnique`
in create/update → 409 `WORKSHOP_EMAIL_EXISTS`. Name may repeat (no index;
grandfathered `qa.workshopc@` dupe documented, untouched).
Tests: `WorkshopEmailUniquenessIT` 3/3 (case-insensitive clash, same-name OK,
update clash). Manual: live duplicate probes.

## QC-2 — duplicate VIN warning (D2)
`PlatformJobStore.countOtherJobsWithVin` + `warnings: ["DUPLICATE_VIN"]` on
`JobDto` (additive field) computed in `jobDto()`; Flutter `CleanJob.warnings`
parsed + warning banner on the job detail page (new `jobsDuplicateVinWarning`
key in EN/ES/FR bundles + schema).
Tests: `workshop_job_models_test` (warnings parsing).
Manual: two same-VIN jobs → second response/detail carries the warning.

## QA-A6 — public i18n bundles
Verified: 3 client bundles + manifest return 200 unauthenticated; triaged
matches are benign UI copy/placeholders (`token` wording, `name@…`/`support@…`
examples). No secrets, JWTs, DB strings, or customer PII. CLOSED-BY-VERIFICATION.

## Verification summary
- `mvn test`: **40/40 pass, BUILD SUCCESS** (`UserLockoutTest` 4,
  `LoginLockoutTest` 1, `WorkshopEmailUniquenessTest` 3,
  `EvidenceContentInspectorTest` 8, `PublicBaseUrlGuardTest` 2,
  `ReportPdfPhotoDataUriTest` 3, `InstantTimesTest` 7, `PageValidatorTest` 4,
  `SignatureRulesTest` 8).
- Flutter: `flutter analyze` clean on all touched files;
  `workshop_job_models_test` + `workshop_clock_test` pass (8/8); technician
  suite 225/225 (Batch 1 goldens still current — no tech Dart changes here).
- Manual acceptance (live :8090, Batch 2 build): QD-1 spoof matrix → init 201 /
  upload 422 `EVIDENCE_CONTENT_REJECTED`, valid JPEG 200; QD-2 matrix →
  empty/1-char/wrong-mime/oversize/garbage 422, valid 200; QA-A2 edges → 400 on
  workshop/tech/audit/review, valid sizes 200; QB-5 → 201 / 409
  `WORKSHOP_EMAIL_EXISTS` / same-name 201; QC-2 → fresh create 201
  `["DUPLICATE_VIN"]`, both dupes warn on read (idempotent replay serves the
  stored response — recorded); duplicate-VIN banner screenshot;
  QA-A6 → bundles clean (only benign copy/placeholder matches).
- Evidence: `remediation/batch2/` (acceptance.json, qd_acceptance.json,
  qc2_warnings.json, qb5_live.json, qa_a6_bundles.json, job_vin_banner screenshot).
- Fixture hygiene: disposable lock users deleted; TZ jobs cancelled; no new
  migrations (service-level validation only, per D3/no-unique-index rule).
