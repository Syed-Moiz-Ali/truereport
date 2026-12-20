# 10 — Security Audit

*HEAD `d844a814` · **Internal code-level security review only. No penetration test was conducted, and none is claimed.** Dynamic testing was BLOCKED (no running stack).*

## Controls verified in code (this engagement)

| Area | Control | Evidence |
|---|---|---|
| Authentication | Stateless JWT, generic invalid-credential response, account lockout 5 attempts / 15 min, refresh rotation with family reuse detection | `AuthService.java`, `User.java`, `SecurityConfig.java` |
| Brute force | Per-IP rate limits on login/password/refresh/2FA buckets + per-account lockout | M0-07 implementation; `RateLimitBuckets` table exists |
| Token storage | Session in `flutter_secure_storage`; refresh tokens hash-only in DB (`token_hash BINARY(32)` UNIQUE) | `session_store.dart`; `refresh_tokens` schema |
| Password reset | Neutral 202, single-use hashed tokens, session revocation on reset, rate limited, server-rendered reset page | M0-06/M0-08 |
| Authorization | Role matchers in `SecurityConfig` (platform sub-roles, workshop, technician), `requireOrgPermission`, neutral-404 tenant patterns | `SecurityConfig.java`, `CurrentUser.java`, org services |
| Tenant isolation | Every workshop/org service resolves scope from the session; cross-tenant detail endpoints return neutral 404 | Verified in templates/workshop services; isolation tests exist in suites |
| Secrets | Env-only rule; placeholder-secret production guard; `.env.local` gitignored | `ProductionSafetyGuard`, `SecretPlaceholderConfigTest`, CLAUDE.md rules |
| PII | Application-layer encryption with key ring; audit metadata avoids raw PII | `PiiCipher`/`SecretCipher`; audit notes (ipHash only for auth events) |
| Webhooks | HMAC signatures, SSRF guard for targets | delivery/webhook modules |
| File uploads | Mime/size/dimension/hash validation client + server inspectors | `evidence_validation.dart`, media inspectors |
| Public report links | Token-scoped, revocable, STATUS checked on read | `CleanPublicReportReader` |

## Risks / findings

| ID | Severity | Finding |
|---|---|---|
| SEC-01 | P2 | 2FA surface inconsistent: server can challenge when `ADMIN_TOTP_REQUIRED=true`, but only the platform app can complete it; workshop/technician users with TOTP would be locked out if enabled (default false). |
| SEC-02 | P2 | Technician offline SQLite is unencrypted and holds customer PII and media; device loss = data exposure unless OS-level encryption is the accepted control. |
| SEC-03 | P2 | No dependency-vulnerability scan was run in this audit (Flutter pub / Maven). CI secret scan exists; dependency audit status unverified. |
| SEC-04 | P3 | Production CORS is not guarded at boot (default localhost origins); a misdeployed prod can silently fail or be pasted wide-open. Re-verify at HEAD. |
| SEC-05 | P3 | Reset token travels in the URL query string (standard pattern; referrer/history exposure residual). |
| SEC-06 | P3 | Release base-URL guard only rejects localhost, not plain `http://` elsewhere (Android network config compensates at OS level). |
| SEC-07 | INFO | TOTP endpoints remain in the codebase though 2FA is a no-go product decision; they reject unless `admin-totp.required` is set (`AuthService.java:140`). |

## Explicitly not verified

IDOR sweeps, cross-tenant probing, role escalation attempts, XSS payloads, SQL injection fuzzing, CSRF (stateless JWT + no cookies lowers exposure but not proven), rate-limit effectiveness under load, upload bypasses. These require a live isolated environment.

## Verdict

**CONDITIONALLY ACCEPTABLE at the code level; UNVERIFIED at runtime.** The security architecture is sound and evidence of deliberate hardening is everywhere. It is not enough to declare the product secure: an independent professional penetration test (the plan has M6-11 pen-test readiness) must still be performed before public launch.
