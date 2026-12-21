# 19 - Role × Permission × Action Matrix

Verified against the current tree (2026-12-21). Sources of truth:
`SecurityConfig.java:104-150`, `PlatformPermission.java`, `OrgPermission.java`,
`CurrentUserService.java:84-200`, `CurrentUser.java`, plus the service-level checks
named below. "Matcher" = HTTP rule; "Service" = fine-grained check inside the service.

## Roles

| Layer | Roles | Source |
|---|---|---|
| Platform (above all orgs) | `PLATFORM_OWNER`, `PLATFORM_BILLING`, `PLATFORM_SUPPORT_RO` (legacy `PLATFORM_ADMIN` accepted as OWNER) | M2-01, V165 |
| Organisation | `ORG_OWNER`, `ORG_ADMIN`, `AREA_MANAGER` | M1, V161 |
| Branch | `WORKSHOP_ADMIN`, `TECHNICIAN` | V1 |
| Non-human | API key principal (`APIKEY_*` authorities) | M5-02 |
| Anonymous | public links, branding, signup, reset page, webhooks | permitAll rules |

## Platform permissions (verified `PlatformPermission.forRole`)

| Permission | OWNER | BILLING | SUPPORT_RO | Enforced where |
|---|---|---|---|---|
| ORG_MANAGE | ✓ | ✓ (suspend/reactivate scope) | ✗ | `SecurityConfig.java:143-147` + service re-checks |
| MASTER_WRITE | ✓ | ✗ | ✗ | non-GET `/platform/**` matcher is OWNER-only |
| GOVERNANCE_WRITE | ✓ | ✗ | ✗ | same matcher + governance service guard |
| TRANSLATION_WRITE | ✓ | ✗ | ✗ | same matcher + translation guard |
| REFERENCE_WRITE | ✓ | ✗ | ✗ | `ReferenceController` method guards |
| AUDIT_READ | ✓ | ✓ | ✓ | GET `/platform/**` matcher |
| BILLING_WRITE | ✓ | ✓ | ✗ | `/platform/billing/**` matcher (`:143-144`) |
| SUPPORT_READ | ✓ | ✓ | ✓ | GET `/platform/**` matcher |

## Organisation permissions (verified `OrgPermission.forRole`)

| Permission | ORG_OWNER | ORG_ADMIN | AREA_MANAGER | Branch roles | Enforced where |
|---|---|---|---|---|---|
| BRANCH_OPERATE | ✓ | ✓ | ✓ assigned branches | ✗ | `requireBranch` + service |
| ORG_USERS | ✓ | ✓ | ✗ | ✗ | service |
| ORG_TEMPLATES | ✓ | ✓ | ✗ | ✗ | `WorkshopTemplateService.java:983`, `TemplatePublishGovernance.java:58` |
| ORG_REPORTS | ✓ | ✓ | ✓ assigned | ✗ | service |
| BILLING_VIEW | ✓ | ✓ | ✗ (M2 §J / FIXES.1) | ✗ | `CustomerBillingService.java:103` |
| BRANDING_VIEW | ✓ | ✓ | ✓ read-only | ✗ | `OrgBrandingService.java:78,205` |
| BRANDING_MANAGE | ✓ | ✓ | ✗ | ✗ | `OrgBrandingService.java:90,167,190` |
| API_KEYS_MANAGE | ✓ | ✓ | ✗ | ✗ | `ApiKeyService.java:94,126,139` |
| WEBHOOKS_MANAGE | ✓ | ✓ | ✗ | ✗ | `WebhookService.java:89-174` |
| ORG_OPTION_SETS | ✓ | ✓ | ✗ | ✗ | `PlatformOptionSetService.java:381-426` |
| ORG_MASTER_CONTENT | ✓ | ✓ | ✗ | ✗ | `MasterContentOwnership.java:75,84`, `PlatformItemService.java:140` |

Note: a permission never widens branch access. AREA_MANAGER branch coverage is
resolved server-side from `organisation_membership_branches` and enforced again by
`CurrentUser#requireBranch`.

## Action matrix (representative, verified)

| Action | TECHNICIAN | WORKSHOP_ADMIN | AREA_MANAGER | ORG_ADMIN | ORG_OWNER | PLATFORM_OWNER | PLATFORM_BILLING | SUPPORT_RO |
|---|---|---|---|---|---|---|---|---|
| Execute assigned jobs (`/technician/**`) | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| Create own job (`POST /technician/jobs`) | ✓ (branch toggle + per-tech override + consent) | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| Branch job administration (`/workshop/**`) | ✗ | ✓ | via branch coverage | via branch coverage | ✓ | ✗ | ✗ | ✗ |
| Org billing view | ✗ | ✗ | ✗ | ✓ | ✓ | ✓ | ✓ | ✓ read |
| Org billing write / suspend | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ | ✓ (M3 endpoints) | ✗ |
| Org brand edit | ✗ | ✗ | ✗ | ✓ | ✓ | ✗ | ✗ | ✗ |
| Platform master-data write | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ | ✗ | ✗ |
| Platform GET (support read) | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ | ✓ | ✓ |
| API-key authenticated job read | key principal, branch-bound, `jobs:read` scope | | | | | | | |
| Public report `/r/{token}` | anonymous, token-gated | | | | | | | |
| Public branding / plans / signup | anonymous (rate-limited where applicable) | | | | | | | |

## Gaps found against the matrix

- `POST /auth/select-organisation` and `/auth/select-workshop` are guarded only by
  `isAuthenticated()` (`AuthController.java:130-146`). A TECHNICIAN session is not
  refused, so the 2026-12-16 rule "technicians never select org/branch" is not
  enforced server-side (see `20-CONSOLIDATED-DEFECT-REGISTER.md` DEC-02).
