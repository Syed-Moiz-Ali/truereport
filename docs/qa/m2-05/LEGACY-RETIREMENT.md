# M2-05 — Legacy jobs retirement: evidence and 410 procedure

Status: **mechanism shipped, flag OFF**. Counters are live; the 410 flip waits for
the evidence window below. Tables and code stay until the M6 drop window.

## 1. Legacy endpoints in scope

`WorkshopJobController` (`server/src/main/java/com/truereport/jobs/api/WorkshopJobController.java`)
is the only legacy-data bridge controller: it reads unmigrated `inspection_jobs`
rows through `WorkshopJobService` (`inspection_jobs`, `job_assignments`) for the
workshop archive screen.

| Method | Path | Backing legacy data |
|---|---|---|
| GET | `/api/v1/workshop/legacy/jobs/counts` | `inspection_jobs` |
| GET | `/api/v1/workshop/legacy/jobs` (list, `search`/`status` filters) | `inspection_jobs` |
| GET | `/api/v1/workshop/legacy/jobs/{id}/assignments` | `inspection_jobs` + `job_assignments` |

Searched the whole server for other `legacy` route aliases: the only other hit is
`UiMessageController`'s `/manifest` and `/bundle` legacy aliases
(`/api/v1/i18n/ui-messages`, thin delegates to the `platform_admin` client). Those
are active contract aliases, not the `inspection_jobs` bridge, and are **not**
metered or retired by M2-05 (no other endpoints touched).

## 2. Counters

`legacy.endpoint` (Micrometer) → Prometheus **`legacy_endpoint_total`**.

| Tag | Values | Meaning |
|---|---|---|
| `path` | normalized template, e.g. `/workshop/legacy/jobs/counts`, `/workshop/legacy/jobs`, `/workshop/legacy/jobs/{id}/assignments` | request path with UUID segments replaced by `{id}` and the `/api/v1` prefix dropped — never raw ids |
| `outcome` | `served` (flag OFF) / `retired` (flag ON) | gate state at request time, not the final HTTP status |

Implementation: `LegacyEndpointMetricsFilter` runs ahead of the security chain, so
**every** request to the prefix is counted: 2xx, 400/404 from the controller,
401/403 refusals and 410s alike. Counter resets on restart are expected;
`increase()` in Prometheus handles them.

## 3. Querying the evidence

```promql
# calls per legacy path over the evidence window (must be 0 everywhere)
sum by (path) (increase(legacy_endpoint_total[14d]))

# daily detail while watching
sum by (path, outcome) (increase(legacy_endpoint_total[1d]))

# raw totals since process start
sum by (path, outcome) (legacy_endpoint_total)
```

Run the 14-day query against **every** environment's Prometheus (dev, staging,
production) and keep the screenshots/exports with this document when flipping.

## 4. Evidence criteria before the flip

All must hold, and are recorded here with dates when met:

1. **≥ 14 consecutive days with zero calls** to every path in §1, in every
   environment (`sum by (path) (increase(legacy_endpoint_total[14d]))` empty/0).
2. **Zero client callers in the repo** (see §5).
3. No open support ticket or customer report tied to the workshop job archive.
4. The `legacy.endpoint` counter has been deployed for the whole window (no
   blind spot from a release without the filter).

## 5. Client caller grep (2026-12-16)

```text
rg "legacy/jobs|workshop/legacy" client
client/packages/api_client/lib/src/api_endpoints.dart:120-122
```

The only client reference is a declared getter
`String get workshopJobs => '$_root/workshop/legacy/jobs';` in
`api_endpoints.dart`. Grep for its name (`workshopJobs`) finds **no caller** anywhere
in the repo: the getter is dead code, not traffic. No client changes were made in
M2-05 (card scope); the getter must be deleted before the flip so a future caller
cannot silently resurrect traffic. Server-side tests are not callers either.

## 6. Flip procedure (later card / release, one line)

1. Confirm §4 evidence is complete and attach it here.
2. Set `LEGACY_JOBS_RETIREMENT=true` (or `truereport.legacy.jobs-retirement: true`)
   for the target environment and deploy. Nothing else changes.
3. Verify: all three routes return `410` with problem-detail
   `code=LEGACY_ENDPOINT_RETIRED`; `legacy_endpoint_total{outcome="retired"}`
   increments for any remaining caller.
4. Watch `outcome="retired"` for a release; any traffic there is a caller to
   contact before deletion. Code/tables are deleted in the M6 window.

## 7. Rollback

Set the flag back to `false` and redeploy: the controller immediately serves the
archive again. No migration, no data change, no code revert needed. The flag is
read at startup, so rollback is one config line plus a restart.

## 8. Notes / honest limitations

- Authentication and authorisation run before the controller: with the flag ON,
  an unauthenticated or non-workshop-admin caller still gets 401/403, not 410.
  Every such request is counted by the filter, so it still blocks retirement.
- The flag is OFF in this card: evidence cannot exist yet (the counter ships
  now). Counters + 410 mechanism are shipped; the flip is a one-line config
  change later.
