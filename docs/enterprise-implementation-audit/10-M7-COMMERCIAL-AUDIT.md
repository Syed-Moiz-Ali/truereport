# 10 - M7 Commercial Onboarding & Launch Audit

Audited at HEAD `5f914e2`. Plan source: `M7-go-to-market.md`, `GO-LIVE-GATE.md`.
Backend evidence: `inventory/surefire-summary.tsv`; client: workshop 504 green
(includes the signup wizard/onboarding tests).

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| M7-01 | Signup backend (verify + atomic provision) | `SignupIntegrationTest` 8/8, `SignupServiceGateTest` 1/1, `SignupRateLimitIntegrationTest` 1/1 green; `V188` applied; `SIGNUP_ENABLED` default **false** (`SignupService.java:91`) so public signup stays dark | VERIFIED_COMPLETE |
| M7-02 | Abuse controls | `SignupAbuseControlsIntegrationTest` 5/5, `SignupCaptchaVerifierTest` 9/9 green; captcha off by default (Q95), disposable-domain blocklist config | VERIFIED_COMPLETE |
| M7-03 | Onboarding wizard | `signup_wizard_test.dart`, `signup_wizard_shots_test.dart`, `onboarding_checklist_test.dart` in the green workshop suite; wizard page read (3 steps, error mapping, resumable via token) | VERIFIED_COMPLETE |
| M7-04 | Demo org + weekly refresh | `DemoOrgServiceIntegrationTest` 2/2, `DemoRefreshSchedulerTest` 4/4, `PlatformDemoEndpointIntegrationTest` 1/1 green; `is_demo` column migration applied | VERIFIED_COMPLETE |
| M7-05 | Marketing site + pricing page | `gate_marketing_site` PASS; `node --test marketing/test/site.test.js` 11/11 PASS; `PublicPlansEndpointTest` 2/2 green; apex domain still a placeholder (Q97) | VERIFIED_COMPLETE (domain placeholder) |
| M7-06 | Legal + help centre pages | Pages exist as DRAFT templates with founder/legal markers; lawyer review and publication pending | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| M7-07 | Support process + in-app contact | `marketing/support.html` + `docs/SUPPORT.md` + workshop support card tests; mailbox address is a Q98 placeholder | BLOCKED_BY_EXTERNAL_DEPENDENCY |
| M7-08 | Activation metrics + pilot gate | `ActivationMetricsIntegrationTest` 1/1 green; gate document has per-row evidence; **the pilot gate is not signed** and many rows are deployment/external pending (GO-LIVE-GATE) | PARTIALLY_IMPLEMENTED |

## Pilot vs public-launch scope

- Pilot scope (reconciliation §3): platform-created orgs are sufficient; public
  signup (M7-01) is launch tier. The code honours this via `SIGNUP_ENABLED=false`.
- Pilot gate checklist: code-side rows proven, deployment/external rows pending
  (staging host, wildcard TLS, pen-test, 14-day backups, restore drill, plan
  tiers, legal review, support mailbox, pilot tenants, founder signature).

## Notes

- M7 is the module with the most external dependencies; no M7 card is broken,
  but the launch gate is genuinely open.
