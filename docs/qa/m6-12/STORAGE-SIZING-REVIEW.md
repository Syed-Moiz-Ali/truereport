# M6-12 Storage sizing review - 2026-12-18 cycle

Status: **DONE for this cycle** - recurring card (see PROGRESS). Next review:
**2027-03-18** (quarterly), or earlier when a threshold below trips.

Read-only sizing report of the TrueReport MySQL schema and the evidence
storage volume, generated with the repeatable tool
`tools/ops/storage-review.mjs`. Baselines are the growth history - never
delete them.

## How this baseline was measured

```powershell
# from the repo root; secrets loaded silently from the gitignored server/.env.local
$env:DB_URL  = 'jdbc:mysql://127.0.0.1:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8'
$env:DB_USER = 'truereport'          # DB_PASSWORD comes from server/.env.local
$env:MYSQL_BIN = '<path to mysql.exe>'   # or put mysql on PATH
$env:STORAGE_DIR = 'server/.truereport-storage'
node tools/ops/storage-review.mjs
```

- Source of DB numbers: `information_schema.TABLES` for schema `truereport`
  (InnoDB estimates - **row counts are approximate by design**; no `COUNT(*)`
  ever runs against a live table).
- Storage numbers: walk of the configured storage root (`.sha256` sidecars
  excluded, mirroring `StorageMetrics.scanUsedBytes`).
- Baseline file: `docs/qa/m6-12/storage-baseline-2026-12-18.json`.
- This is the **local dev database and dev storage root**, not production:
  absolute numbers are indicative, the structure and the ratios are the point.
  Dev storage contains synthetic fixture objects, so storage bytes per file
  are tiny compared with real photo/video evidence.

## Baseline - 2026-12-18

- Tables: **118** (201 MiB data + 89.9 MiB index = **291 MiB**)
- Estimated rows: **211,497**
- Storage volume: **1.40 GiB** in 18,193 files (44.3 GiB free of 122 GiB - 36% free)

### By module

| module              | tables | rows (est.) | data MiB | index MiB | total    | share |
| ------------------- | ------ | ----------- | -------- | --------- | -------- | ----- |
| jobs                | 17     | 4,265       | 126.2    | 5.1       | 131 MiB  | 45.1% |
| audit               | 2      | 89,941      | 27.0     | 27.5      | 54.5 MiB | 18.7% |
| content-translation | 7      | 26,536      | 12.2     | 30.4      | 42.6 MiB | 14.6% |
| auth                | 5      | 39,345      | 6.6      | 11.6      | 18.3 MiB | 6.3%  |
| reports             | 8      | 7,562       | 10.6     | 2.0       | 12.6 MiB | 4.3%  |
| idempotency         | 2      | 6,967       | 6.0      | 3.6       | 9.59 MiB | 3.3%  |
| templates           | 17     | 15,368      | 3.6      | 4.9       | 8.50 MiB | 2.9%  |
| notifications       | 1      | 7,319       | 2.5      | 1.5       | 4.03 MiB | 1.4%  |
| tenancy             | 8      | 5,491       | 2.0      | 0.8       | 2.81 MiB | 1.0%  |
| evidence            | 4      | 1,268       | 1.7      | 0.7       | 2.36 MiB | 0.8%  |
| webhooks            | 3      | 1,855       | 1.5      | 0.2       | 1.75 MiB | 0.6%  |
| billing             | 9      | 2,292       | 0.5      | 0.4       | 880 KiB  | 0.3%  |
| masterdata          | 16     | 621         | 0.3      | 0.4       | 752 KiB  | 0.3%  |
| other               | 7      | 2,191       | 0.3      | 0.3       | 608 KiB  | 0.2%  |
| delivery            | 3      | 470         | 0.1      | 0.2       | 368 KiB  | 0.1%  |
| sso                 | 3      | 0           | 0.0      | 0.1       | 144 KiB  | 0.0%  |
| exports             | 3      | 0           | 0.0      | 0.1       | 128 KiB  | 0.0%  |
| device-tokens       | 1      | 0           | 0.0      | 0.1       | 80.0 KiB | 0.0%  |
| leases              | 1      | 6           | 0.0      | 0.0       | 32.0 KiB | 0.0%  |
| rate-limits         | 1      | 0           | 0.0      | 0.0       | 32.0 KiB | 0.0%  |

### Top tables

| table                            | module              | rows (est.) | data MiB | index MiB | total    |
| -------------------------------- | ------------------- | ----------- | -------- | --------- | -------- |
| platform_job_checklists          | jobs                | 150         | 66.5     | 0.0       | 66.5 MiB |
| platform_job_submissions         | jobs                | 84          | 55.5     | 0.0       | 55.5 MiB |
| platform_audit_events            | audit               | 51,795      | 19.5     | 17.5      | 37.0 MiB |
| content_translation_job          | content-translation | 24,078      | 7.0      | 17.2      | 24.2 MiB |
| content_translation              | content-translation | 2,295       | 5.1      | 13.1      | 18.2 MiB |
| refresh_tokens                   | auth                | 39,079      | 6.5      | 11.5      | 18.0 MiB |
| audit_events                     | audit               | 38,146      | 7.5      | 10.0      | 17.5 MiB |
| platform_jobs                    | jobs                | 1,348       | 3.3      | 4.1       | 7.34 MiB |
| platform_idempotency_keys        | idempotency         | 1,964       | 4.5      | 1.5       | 6.02 MiB |
| report_versions                  | reports             | 2,286       | 5.5      | 0.3       | 5.81 MiB |
| platform_assessment_issue_values | templates           | 9,864       | 1.5      | 3.0       | 4.55 MiB |
| platform_notifications           | notifications       | 7,319       | 2.5      | 1.5       | 4.03 MiB |
| account_idempotency_keys         | idempotency         | 5,003       | 1.5      | 2.1       | 3.58 MiB |
| platform_assessment_measurements | templates           | 4,106       | 1.5      | 0.8       | 2.31 MiB |
| platform_public_links            | reports             | 1,382       | 1.5      | 0.8       | 2.28 MiB |

### Storage volume (dev root)

| prefix                     | files | bytes    |
| -------------------------- | ----- | -------- |
| platform-reports           | 3222  | 700 MiB  |
| server__truereport-storage | 1157  | 397 MiB  |
| reports                    | 1041  | 181 MiB  |
| platform-evidence          | 12173 | 156 MiB  |
| test                       | 270   | 477 KiB  |
| vehicle-photo              | 33    | 171 KiB  |
| platform-signatures        | 169   | 53.5 KiB |
| guide                      | 127   | 8.31 KiB |
| fx4-pub-8b712394           | 1     | 631 B    |

No default threshold was crossed in this baseline.

## Growth projection notes

### Per-job evidence bytes (the dominant future driver)

Measured inputs (dev): 892 `platform_evidence_assets` rows across 1,348 jobs
(~0.66 assets/job), metadata ~1.7 KiB/asset; report PDFs average ~182 KiB
(1,041 files, 190 MiB under `reports/`). Dev object bytes are fixture-sized,
so use the upload contract for planning: 50 MiB per binary evidence object
(`EVIDENCE_MAX_BYTES`), photo uploads typically 2-4 MB, compressed video tens
of MB.

| per-job assumption                         | evidence/job | at 1,000 jobs/month |
| ------------------------------------------ | ------------ | ------------------- |
| conservative (3 photos + short video + PDF) | ~10 MB       | ~10 GB/month        |
| planning (5 photos + 10 MB video + PDF)     | ~25 MB       | ~25 GB/month        |
| upper bound (10 photos + 30 MB video)       | ~80 MB       | ~80 GB/month        |

With the 365-day proposed evidence retention the steady state is
**120-960 GB** - far beyond the 200 GB pilot server proposal. Per-org
retention (M6-09 `evidence_retention_days`) must be set well below 365 days
for pilot orgs, or the disk grows before the next quarterly review.

DB side: the jobs module is 131 MiB / 1,348 jobs (~97 KiB/job) today, but the
two JSON payload tables hold ~547 KiB per completed checklist/submission row
(66.5 MiB / 150 rows, 55.5 MiB / 84 rows). If every job eventually produces
one checklist + one submission at that size, DB growth is ~550 MB per 1,000
jobs - worth verifying with production-shaped payloads.

### Audit - never purged

`platform_audit_events` is 37.0 MiB for 51,795 rows (~750 B/row, index is
47% of it), and `data_retention_policy` keeps `audit-events` with
`purgeable = FALSE` by design (M6-09). Every 10,000 audit rows adds ~7.3 MB
forever. Needs a founder/legal decision (Q92) on archive-to-cold-storage.

### Content translation

`content_translation_job` alone is 24.2 MiB (24,078 rows) with no retention
class - completed translation jobs accumulate forever.

### Backups (M6-02: 14 daily + 4 weekly, newest never pruned)

Up to 18 retained sets. DB dumps are small (291 MiB raw compresses to tens of
MiB), but if `STORAGE_BACKUP=api` tars the evidence volume into every set, the
backup target holds up to **18 x storage size**: 25 GB today at 1.4 GiB,
~450 GB at 25 GiB, ~1.4 TB at 80 GiB. The backup target must be off-host and
sized for that, or the storage tar must be incremental/limited.

### Exports (M6-09)

Export bundles expire after 7 days, but `OrgDataExportService.expire()` deletes
the zip only when the export is read after expiry - an abandoned bundle can
stay in `orgs/{oid}/exports/` indefinitely.

## Recommendations

| # | Recommendation | Owner | Priority |
|---|---|---|---|
| 1 | Set `evidence_retention_days` (and `retention_days`) per pilot org before real evidence lands; 365d steady state does not fit the 200 GB server. | Founder + ops | P1 |
| 2 | Decide audit archival: keep hot table small by archiving `platform_audit_events` to cold storage after legal confirm (Q92). | Founder/legal | P2 |
| 3 | Add a retention class for `content_translation_job` (e.g. completed 90d) - 24 MiB with zero policy today. | Backend | P2 |
| 4 | Verify job checklist/submission payload sizes with production-shaped data; compress or prune superseded submissions if ~547 KiB/row holds. | Backend | P2 |
| 5 | Purge expired export bundles on a tick instead of lazily on read. | Backend | P3 |
| 6 | Keep the evidence-volume tar off the 200 GB NVMe and size the backup target for 18 retained sets (or make the tar incremental). | Ops | P1 |
| 7 | No action for idempotency keys / refresh tokens / rate-limit buckets - retention classes already bound them (monitor only). | - | - |

## Thresholds that trigger an off-cycle review

The script flags these in its `Attention` section (JSON `flags`):

- any single table > **1 GiB**;
- any module > **50%** of database bytes;
- storage volume < **20% free**;
- a table grown > **25%** and > **50 MiB** since the previous baseline;
- any threshold in the runbook that a human judges relevant (disk at
  provider/foundation level, backup target < 30% free, a new large data
  class).

## Recurrence

- **Cadence:** quarterly. Next due **2027-03-18**.
- **Instructions:** run `node tools/ops/storage-review.mjs` (see
  `docs/qa/m6-12/README.md`), paste the generated tables into a new
  `## Baseline - YYYY-MM-DD` section of this file (or a dated copy), update
  the projections and recommendations, tick the PROGRESS M6-12 row with the
  next due date, and commit the new baseline JSON with the review.
- **Decision log:** whenever a threshold trips, record the decision
  (expand disk / archive / retention change) in the review section before
  closing the cycle.
