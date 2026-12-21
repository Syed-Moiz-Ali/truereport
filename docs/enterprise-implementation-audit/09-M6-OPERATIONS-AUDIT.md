# 09 - M6 Operations & Scalability Audit

Audited at HEAD `5f914e2`. Plan source: `M6-scale-ops.md`.
Backend evidence: `inventory/surefire-summary.tsv`; config gates re-run by this
audit (all PASS, see `22-TEST-EVIDENCE-REGISTER.md`).

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| M6-01 | Reverse proxy + wildcard TLS/DNS | `deploy/proxy/Caddyfile` present; `gate_proxy_config` PASS (HTTPS redirect, HSTS, body limit, actuator 404, host passthrough, cert hygiene); wildcard DNS + certificate issuance is ops work not done | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED |
| M6-02 | Automated encrypted backups + restore drill | `BackupCryptoTest` 6/6, `BackupScriptsTest` 6/6 green; `BackupRestoreDrillTest` skipped here (needs container/host); off-host target and a recorded timed drill are founder/ops items | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED |
| M6-03 | Staging environment | Compose overlay + `STAGING.md`; `gate_staging_config` PASS; no staging host/DNS exists | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED |
| M6-04 | Image pipeline + promotion | `deploy/promote.ps1/.sh`, `IMAGE-PIPELINE.md`; `gate_image_pipeline` PASS; no staging host to rehearse on | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED |
| M6-05 | Worker leases | `WorkerLeaseServiceTest` 9/9, `WorkerLeaseIntegrationTest` 5/5 green; all nine scheduled worker classes use the lease service; `V185` applied | VERIFIED_COMPLETE |
| M6-06 | Externalised rate limits | Trigger-gated by the plan itself (only at a second instance). The shared rate-limit store seam exists; `InMemoryRateLimitStoreTest` 9/9, `JdbcRateLimitStoreIntegrationTest` 9/9, `RateLimitStoreConfigTest` 4/4 green. No Redis, no behaviour change | DEFERRED_BY_APPROVED_DECISION (trigger not met); seam verified |
| M6-07 | Dashboards + alerting | `deploy/observability/` dashboards and 16 alerts; `gate_observability` PASS (33 server metrics, all references real, images pinned); fault injection on a live stack not run | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED |
| M6-08 | Error tracking + log aggregation + uptime | `DefaultErrorTrackingServiceTest` 5/5, `ApiExceptionHandlerErrorTrackingTest` 6/6 green; ECS logging configured; no 7-day uptime history | IMPLEMENTED_BUT_RUNTIME_UNVERIFIED |
| M6-09 | Retention defaults + PDPL export/delete | `RetentionPolicyIntegrationTest` 6/6, `RetentionServiceTest` 2/2, `RetentionServiceCoverageTest` 2/2, `OrgDataRightsIntegrationTest` 5/5 green; `V187` applied | VERIFIED_COMPLETE |
| M6-10 | Legacy drops after evidence | No legacy table dropped (verified: no `DROP TABLE audit_events`/legacy job tables in migrations); evidence tool self-test 14/14 PASS; drops gated on the 14-day zero-call window | DEFERRED_BY_APPROVED_DECISION |
| M6-11 | Pen-test readiness pack | `docs/qa/m6-11/` pack + security facts; external engagement not performed | BLOCKED_BY_EXTERNAL_DEPENDENCY (pack delivered) |
| M6-12 | Storage growth + sizing review | `gate_storage_review` PASS; baseline recorded; recurring quarterly card | VERIFIED_COMPLETE (this cycle) |

## Notes

- No production deployment is claimed. Staging/prod hosts, wildcard TLS,
  14-day backup history, a timed restore drill and fault-injected alerts all
  remain pending external/ops actions - externally blocked, not code gaps.
- Single-instance constraint documented: M6-06 stays a seam until a second
  instance exists (approved plan rule).
