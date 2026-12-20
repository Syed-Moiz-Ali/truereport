# 16 — Missing Product Features

*HEAD `d844a814` · derived from code and plan evidence, not from feature-checklists of other SaaS products. Each item has a business justification or is explicitly rejected.*

## Essential for the first paying customer

| Feature | Why | Evidence |
|---|---|---|
| Online payment path | Manual invoicing cannot collect money at scale; gateway is a seam, vendor unpicked (Q79) | billing module, plan note |
| Data-rights operator console | Export/delete APIs exist with no platform screen | M6-09 note; platform features list |
| Executed restore drill + real staging | Cannot promise customer data safety otherwise | `deploy/BACKUP-RESTORE.md` documented, not executed here |
| Independent penetration test | Commercial trust; M6-11 is only a readiness pack | plan + no evidence of a test |

## Essential for public launch

| Feature | Why |
|---|---|
| Dependency-vulnerability scanning | Supply-chain exposure across 10 packages + Maven |
| Offline-DB encryption decision (technician) | Customer PII and media on devices |
| Consistent 2FA story (all apps or none) | Lockout risk if ever enabled |
| Runtime E2E regression in CI on staging | Golden/widget tests do not prove workflows |

## Useful future enhancements

- Hardware/OBD/battery-tester integration (currently manual entry).
- Dynamic multi-point indexes and signed/degree-unit measurements (alignment readiness).
- Per-field evidence (if the field-level presets demand it).
- Rich report document types *with* differentiated rendering (the retired module was name-only).
- Self-service customer data export.

## Not recommended

- A separate inspection engine per discipline (auto/EV/tyre) — the single configurable model covers them.
- Technician branch switching beyond management assignment (explicitly forbidden by product rules).
- A fourth tech company's UI kit / parallel design system.
- Reintroducing Document Types without a differentiated renderer.

## Classification vs plan

Most gaps are already represented in the plan (M5-08, M6-03, M6-11, M6-09 follow-up). Newly surfaced by this audit: the empty `admin_app` directory, technician change-password parity, and the explicit offline-encryption/open-2FA decisions.
