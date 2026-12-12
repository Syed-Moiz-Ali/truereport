# TRACEABILITY — UI action -> request -> response -> rendered state (Q4)

Evidence: Playwright request interception (evidence/Q3 runs described below) + FULLFLOW.1 API/UI evidence for mutation flows (same endpoints/bodies).

## Traced loads (this wave, verbatim request lists)

### Workshop Jobs page load (8144 /workshop/jobs)
```
GET /api/v1/auth/me
GET /api/v1/i18n/ui-messages/workshop_admin/manifest
GET /api/v1/i18n/ui-messages/workshop_admin/bundle   ×5
GET /api/v1/workshop/notifications
GET /api/v1/workshop/jobs
GET /api/v1/workshop/jobs/counts
GET /api/v1/reference/statuses/job
```
Rendered: jobs list + counts chips + notification badge — all values traceable to responses. **Flag: bundle fetched 5× per page load** (also on platform) — duplicate-request defect A-FF-16 (S3 perf/noise; likely per-namespace/provider fan-out without caching).

### Platform Workshops page load (8143 /workshops)
```
GET /api/v1/auth/me
GET /api/v1/i18n/ui-messages/platform_admin/manifest
GET /api/v1/i18n/ui-messages/platform_admin/bundle   ×5
GET /api/v1/platform/hierarchy
GET /api/v1/reference/statuses/workshop
```
Rendered counts (5 workshops, member counts) match `/platform/hierarchy` response. No polling observed during 9s windows on either app.

## Flow traces (from FULLFLOW.1 executed evidence + Q2/Q3 this wave)

| Flow | UI action | Request(s) | Response → Rendered | Flags |
|---|---|---|---|---|
| Sign-in | Enter credentials, Sign in | POST /auth/login | 200 tokens+user+memberships → role home; wrong/disabled handled 401/403 with message | — |
| Create workshop | New workshop form (name/contact/temp pw) | POST /platform/workshops + POST /platform/users (API path used in FULLFLOW) | 201+200 → list count 4→5, record shows admin | UI form sends contact-email as admin login; API splits into two calls (contract nuance, not drift) |
| Create item | Checklist Add item (Basics→…→Review) | POST /platform/master/items; PUT issue-fields/measurement-bands/evidence-rules | DRAFT with version; reopen shows persisted sub-resources | Missing `sampleData` → cryptic 400 (tester/API robustness) |
| Publish item | Review & publish | POST …/publish | 409 issues list (one group/attempt, D-FF-04) → after desk writes: 200 PUBLISHED; edit page shows Published + derived spec “0–20 MM” | UI displays **derived** standard spec from bands, not the authored standardSpec text — response value ignored/replaced in UI (trace-visible divergence) |
| Publish template | Publish (platform) | POST …/publish → PENDING_APPROVAL; POST …/approve | Self-approve 409 maker-checker; no second approver exists (D-FF-02) | **Blocked flow** |
| Create job | Workshop New job (VIN+odometer+template+tech) | POST /workshop/jobs (+Idempotency-Key) | 201 ASSIGNED/DRAFT → list + record; fake VIN 422 VIN_INVALID field error rendered | Idempotency replay verified for tech-create (Q5) |
| Assign | Assign selector | POST /workshop/jobs/{id}/assign {technicianId, version} | 200 ASSIGNED → Bay visibility flips per technician (E14) | Stale version → 409 |
| Answer item | Technician sheet (result/fields/measurement/evidence) | POST evidence/init → PUT content → POST complete; PUT /technician/jobs/{id}/items/{code} | VERIFIED evidence; band mismatch 422 `MEASUREMENT_BAND_MISMATCH`; evidence-rule 422; success shows suggested/band result | Server hardcodes ≥1 video (D-FF-03) |
| Evidence | Attach/mark/delete | as above; DELETE evidence | 204 delete; workshop review evidence list + content 200 | Draw-markup not re-traced this wave |
| Sign-off | Signature pad → Sign off | POST …/signature; POST …/complete | 200 hash ea8beb…; complete → PENDING_REVIEW score/grade | Empty signature 422 |
| Approve/Publish | Workshop Review → Approve → Consent → Publish | POST approve; PUT consent; POST report/link; POST publish | APPROVED → ACTIVE token+publicUrl (localhost host, D-FF-12) | Acknowledge pre-approve correctly 409 |
| Report/PDF | Download PDF (workshop + public) | GET …/report/pdf; GET /r/{t}/pdf | 200 application/pdf (2.4 MB job1); public page renders vehicle/grade/checks | PDF text layers compressed; visual verified on public page |
| Public view | Open /r/<token> incognito-equivalent | GET /r/{token} (no auth) | 200 HTML, vehicle/results/grade/evidence; after rotate old 404; after revoke 404 | Token endpoints absent from api-docs (A-FF-01) |
| Language switch | Tech Profile → Language → العربية | PUT /i18n/me (preference) + bundle refetch | Full RTL flip; Arabic item label served from snapshot | FR partial-string fallback observed; sign-in toggle did not flip (FULLFLOW) |
| Sync retry | Tech Sync screen → Sync now | POST /technician/jobs/{id}/sync {mutations} | Empty sync 200 {applied:[],conflicts:[]}; UI 0/0/0 | Stale mutation applied silently (D-FF-11) |

## Flag summary

- **Invented/divergent UI values:** item-edit Standard Spec shows derived “0–20 MM” instead of authored text; dashboard Flow totals (`0 +37`) contradict Jobs-by-status (known D-A2 family, re-verified Q3); workshop pre-submission counts 0 (D-FF-07).
- **Response values ignored:** client models drop server fields (CONTRACT-DRIFT: labelEn/labelAr, defaultScore, translations, setKind…); audit UI entity column shows truncated UUIDs instead of references.
- **Duplicate requests:** i18n bundle ×5 per page load (both desktop apps, traced above).
- **Requests without user action:** none observed beyond load-time fan-out (no polling in 9s windows).
- **Local-only state changes:** language preference is server-stored (`/i18n/me`); offline queue is client-local by design (D-C2 family).
