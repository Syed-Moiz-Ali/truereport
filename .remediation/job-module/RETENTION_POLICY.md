# Retention policy and administration

Current policy: retain current job evidence, reports, submission revisions and customer PII indefinitely. This is the user's explicit decision until an administrator configures retention; no deletion period is inferred. No permanent cleanup was executed during remediation.

Deployment administrators control legacy operational maintenance through the existing configuration:

| Variable | Default | Effect |
|---|---|---|
| RETENTION_ENABLED | false | Master switch; false performs no database maintenance |
| RETENTION_REVOKED_LINK_DAYS | 0 | Legacy revoked-link metadata retention; zero retains indefinitely |
| RETENTION_DELIVERY_DAYS | 0 | Terminal delivery request/attempt/webhook history; zero retains indefinitely |
| RETENTION_SOFT_DELETED_EVIDENCE_DAYS | 0 | Legacy soft-deleted, non-finalized evidence metadata only |
| RETENTION_DELETE_SOFT_DELETED_EVIDENCE | false | Additional opt-in for legacy evidence metadata removal |
| RETENTION_CRON | daily 02:30 server scheduler time | Legacy maintenance schedule |

All day values must be nonnegative. Enabling maintenance does not establish a current-job evidence/report/PII purge policy. The worker does not purge current platform job records or immutable reports. There is no application UI for retention administration yet. Do not advertise automatic current-job cleanup support.

Before introducing current-job purging, administrator configuration must define applicable records, a positive period, protection for legal holds/active links/queued deliveries, durable storage deletion recovery, and audit preservation. These are implementation/release gaps, not permission to silently choose a deletion period. Disabled-mode no-write behavior and invalid-period rejection have focused regressions.
