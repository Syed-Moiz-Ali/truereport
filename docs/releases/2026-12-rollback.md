# Rollback — UI rebuild merge (2026-12)

Anchors:

- Merge commit: `4032c0678935c6165c0efac01b17ee403f977443`
  (parents: `9cdf27ef` = pre-merge `main`, `1ea2b652`).
- `pre-ui-rebuild-merge` tag → `1ea2b652` (branch tip; tree is
  identical to the merged tree).
- `before-ui-reset` tag → `9cdf27ef` (pre-rebuild `main` tip).

## Code rollback

### If the merge has not been pushed yet

Drop only the merge commit, keep the rebuilt tree:

```powershell
git reset --hard pre-ui-rebuild-merge
```

Return `main` entirely to its pre-rebuild state:

```powershell
git reset --hard before-ui-reset   # 9cdf27ef
```

### If the merge has been pushed

Never force-push `main`. Revert the merge as a new commit
(parent 1 is pre-merge `main`):

```powershell
git revert -m 1 4032c0678935c6165c0efac01b17ee403f977443
```

This restores the pre-merge tree while preserving history. It
does not touch the database (below).

## Database warning (read before rolling back)

Reverting code does **not** undo applied Flyway migrations.
The merge adds **40** migration files vs pre-merge `main`
(`git diff --name-status 9cdf27ef..1ea2b652 -- server/src/main/resources/db/migration`;
pre-merge `main` carried 12 migrations, up to V18). Once a
database has applied V100–V158, running the pre-rebuild backend
against it is unsupported: Flyway history sits at V158 and the
old code does not know the new tables/columns. To roll the
database back, restore a backup taken before V100 was applied,
or roll forward with a new migration — do not edit applied
migrations.

Classification vs pre-merge `main`. "Internal" means the objects
or rows were created earlier within this same V100–V158 set, so
vs a pre-merge database they never existed; the destructive
effect only bites a database that already applied the interim
migrations.

| Migration | Class | Notes |
| --- | --- | --- |
| V100__platform_admin_clean_baseline | Additive | New platform tables; seed languages |
| V101__platform_clean_content | Additive | New content tables |
| V103__platform_clean_content_constraints | Additive + internal drop | Drops `platform_category_config`, `platform_item_metadata` (created in V100) |
| V105__workshop_jobs_clean | Additive | New job/report/notification tables |
| V106__technician_inspection | Additive | New inspection tables/columns |
| V107__template_categories | Additive + backfill | Backfills the new category column |
| V108__platform_language_lifecycle | Additive | Translations table; lifecycle updates on new rows |
| V114__drop_platform_ui_messages | Destructive (internal) | Clears `platform_translations` (V108); drops the UI-messages table |
| V115__platform_language_ui_messages_path | Backfill | Updates language rows (set-created) |
| V116__platform_settings | Additive | Created here, dropped by V119 |
| V117__platform_ui_message_generation_jobs | Additive | New table |
| V118__platform_language_ui_message_review_metadata | Additive | Alter |
| V119__drop_platform_settings | Destructive (internal) | Drops `platform_settings` (V116) |
| V122__remove_static_generation_storage | Destructive (internal) | Drops static-generation storage table; alters languages |
| V124__english_only_content | Destructive (internal) | Deletes language-preference/translation rows and non-EN language rows from set-created tables |
| V125__reference_taxonomy | Additive | `reference_domain` / transitions |
| V126__evidence_rule_durations | Additive | Alter |
| V129__content_translation | Additive + seed | `translatable_field` seed |
| V130__content_translation_jobs | Additive | New table |
| V131__translation_glossary | Additive + seed | Glossary seed |
| V132__content_translation_review | Additive | Alter + index |
| V133__translation_glossary_coverage | Seed/backfill | Glossary update + insert |
| V139__platform_job_media | Additive | New table |
| V140__Workshop_contact_email | Additive | Adds contact-email column to pre-existing `workshops` |
| V142__scheduled_at_utc_backfill | Backfill | Updates `platform_jobs` (created V105) |
| V143__seeded_rules_no_free_text_notes | Backfill | Repairs seeded evidence rules |
| V144__translatable_field_repair | Seed-only | Insert |
| V145__drop_action_urgency_issue_fields | Destructive (internal) | Deletes action/urgency issue fields and their assessment values |
| V147__job_publication_integrity | Additive + backfill | Dedup updates on set-created public links; index |
| V148__inspection_submission_revisions | Additive + backfill | Submissions table; backfill updates |
| V149__job_private_search_indexes | Additive | Indexes only |
| V150__job_context_and_search_backfill_index | Additive | Index |
| V151__explicit_assignment_decisions | Additive + backfill | Alters + backfill updates |
| V152__job_booking_duration | Additive | Alter + index |
| V153__job_acknowledgement_and_closure | Additive | Alter |
| V154__item_review_change_requests | Additive | New table |
| V155__protect_job_audit_pii | Additive | Alter + index |
| V156__private_customer_analytics | Additive | Alter + indexes |
| V157__seeded_action_urgency_fields | Seed-only | Insert |
| V158__seed_equipment_catalog | Seed-only | Equipment catalog + localized content insert |

Net effect vs a pre-merge database: every pre-existing table is
preserved; the only change to a pre-existing table is V140's
added column. All drops/deletes target objects created earlier
in this same migration set.

## Deploy artifacts

No web deploy artifacts, container images, or release bundles
are recorded in this repository for this merge. If artifacts
were published by an external pipeline, redeploy the artifacts
built from `9cdf27ef` (pre-rebuild `main`) — and pair them with
a database restored to its pre-V100 backup, per above.
