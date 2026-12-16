Status: DRAFT, last updated 2026-12-10

# Hierarchy and Roles (confirmed)

## Hierarchy

```
PLATFORM_ADMIN  (= SaaS owner — the founder; top of the hierarchy, above ALL organisations)
  └── Organisation          (the tenant / account; one subscription; billing + branding owner)
        └── Workshop = Branch   (operational unit; data-isolation boundary)
              ├── Jobs, evidence, customer/vehicle PII  (per-branch in v1)
              ├── Templates (branch-scoped; org templates inherit down)
              └── Staff (branch members)
```

- **PLATFORM_ADMIN is the SaaS owner** — manages organisations, subscriptions,
  plans, usage, and suspension for every tenant. Sits *above* all organisations;
  is a member of none (`wid=null` today, `shared/security/CurrentUserService.java:57`).
- **Organisation** = billing owner + branding owner + subscription owner.
  Customers (org owner/admin) **only view** their plan and usage; they never
  change plan, price, or limits. All plan/subscription writes are platform-only.
  One subscription per organisation (no franchise level for now).
- **Workshop (branch)** = isolation boundary for operational data. A single
  workshop customer is an organisation with exactly 1 branch.
- Customer/vehicle history stays **per-branch** in v1 (no cross-branch merging).

## Roles

### Platform level (above orgs)

| Role | Status | Powers |
|---|---|---|
| `PLATFORM_ADMIN` (today: boolean flag) | **Confirmed, live** | Everything platform: orgs, branches, plans, subscriptions, usage, suspension, master library, governance, audit. Founder is the owner |
| `PLATFORM_OWNER` (proposed) | **Open decision — see below** | Same as today's `PLATFORM_ADMIN` |
| `PLATFORM_BILLING` (proposed) | **Open decision** | Organisations list, plans, subscriptions, usage, suspension — **no** master-data/governance writes |
| `PLATFORM_SUPPORT_RO` (proposed) | **Open decision** | Read-only everywhere (GET only): org/branch state, usage, audit |

### Organisation level

| Role | Scope | Powers |
|---|---|---|
| `ORG_OWNER` | Whole org | Everything org-level incl. payment ownership, ownership transfer. View-only on plan/pricing (platform owns it) |
| `ORG_ADMIN` | Whole org | All branches: operations, users, org templates, cross-branch reports, view billing/usage. Cannot change payment method or transfer ownership |
| `AREA_MANAGER` | Assigned branches only | Operate (edit) inside assigned branches + filtered cross-branch reporting. No billing, no branding ownership |

### Branch level

| Role | Scope | Powers |
|---|---|---|
| `WORKSHOP_ADMIN` | One branch | Existing behaviour, unchanged |
| `TECHNICIAN` | One branch | Existing behaviour, unchanged (assigned jobs only) |
> SUPERSEDED BY technician-job-creation.md — technicians also create + perform their own jobs (branch toggle default ON, per-tech override, self-service templates).

Memberships: one global user identity (`users`, unique email) can hold
organisation memberships and/or branch memberships in several organisations.
Tokens (JWT v2): `uid`, effective `role`, `scope` ∈ {PLATFORM, ORG, WORKSHOP},
`oid`, active `wid`. Branch lists are resolved server-side per request, never
carried in the JWT. Login returns all memberships; the client then selects
organisation → branch (technicians with one branch land directly).

## Open decision: platform sub-roles

**Question:** introduce sub-roles for platform admins
(`OWNER` / `BILLING` / `SUPPORT_RO`) instead of the single boolean?

**Recommended default (accepted unless founder overrides): plan for them in M2.**
Reasons: today `platform_admin` is one boolean (`identity/User.java:40-41`)
checked via URL matchers, ~30 `@PreAuthorize` sites, and `isPlatformAdmin()`
branches in 11 files. Retrofitting scoped platform roles *after* billing
exists (M3) would touch the billing enforcement surface. Planning them in M2
means: `platform_role` enum column (OWNER derives today's flag semantics),
`/platform/billing/**` + GET-only support matchers, permission checks replacing
boolean branches, last-owner guard. The founder remains OWNER with unrestricted
access; a billing-only admin could then never reach master-data writes, and a
read-only support admin could never mutate anything.

Until M2 lands, there is exactly **one** platform role and the founder is its
only intended holder.

## DECISION CHANGE: NO 2FA (appended 2026-12-10)

Founder decision: **2FA/TOTP is NOT needed** at any level — not enforced, no
enrol/verify/recovery UI; server TOTP code dormant (flag off), removal
optional later. Supersedes W-G1/P-G2 (moot). Platform sub-role planning (M2)
is unaffected: if sub-roles land, none of them require TOTP either under this
decision. Compensating controls kept: password policy, lockout, auth rate
limiting (M0-07, XFF fix), forgot-password. Open item Q49: re-evaluate 2FA
for PLATFORM_ADMIN before enterprise/SSO sales (`open-questions.md`).

## DECISION CHANGE: TECHNICIAN CAN CREATE JOBS (appended 2026-12-10)

TECHNICIAN row above ("assigned jobs only") is **INCOMPLETE**: technicians also
create + perform their own jobs (branch toggle default ON, per-tech override in
`workshop_memberships.can_create_jobs`, templates opt-in via
`self_service_enabled`). Self-created jobs skip accept flow (assignment starts
ACCEPTED) and enter the normal review→publish pipeline unchanged. Design:
`technician-job-creation.md` (JC-01..JC-08). Hierarchy itself unchanged:
PLATFORM_ADMIN > Organisation > Branch > roles.

## DECISION CHANGE 2026-12-16 (founder): Management-controlled technician assignment

Technicians are bound to ONE active organisation+workshop assignment set exclusively by management.
- SUPERSEDES: technician-controlled organisation selection, workshop selection, branch switching and role selection (select-organisation/select-workshop usable by technicians today, AuthService.java:297-348; earlier multi-branch/switch UX proposals D3-adjacent, M1-06 technician switcher scope, "cross-branch tech" questions).
- TECHNICIAN login: server resolves the active assignment, issues scoped JWT, lands directly on the technician dashboard; assigned workshop is read-only. Missing/disabled/revoked assignment => clear blocked screen (no fallback to another membership).
- MANAGEMENT TRANSFER: reuse/extend HierarchyService.transferUser (HierarchyService.java:406-434; revokes sessions :429; audits :430) instead of new APIs where possible. In-org transfers authorised by ORG_OWNER/ORG_ADMIN/AREA_MANAGER (branch-scoped) or WORKSHOP_ADMIN within its branch; cross-organisation transfers require Platform Admin or explicit dual-tenant authorization. Pre-transfer review of outstanding work + reason + full audit history.
- OFFLINE: all local jobs/assessments/evidence/ops stay bound to their original user/org/workshop (M1-11). A transfer never moves unsynchronised work. On reconnect: revalidate assignment, deny previous branch, retain unresolved local work for a management-controlled recovery/reconciliation process - never silently deleted, never synced under the new branch.
- Self-created jobs (JC-01..08) unchanged: org/workshop come from backend context only; technicians never select them.
- Unchanged: multi-branch management navigation in workshop admin app for ORG_OWNER/ORG_ADMIN/AREA_MANAGER (management capability is a different operation from technician assignment).
- Acceptance: one active branch per technician; login opens it directly; tech cannot change org/branch; management transfer revokes old access; historical inspections stay with original branch; offline work protected; cross-tenant isolation preserved.
