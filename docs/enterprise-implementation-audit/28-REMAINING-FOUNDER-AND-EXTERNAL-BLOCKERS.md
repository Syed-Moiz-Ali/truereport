# 28 - Remaining Founder & External Blockers

Everything this remediation pass cannot close without a decision or an external
resource. Each row says what is blocked, why, who owns it, and what unblocks it.
Nothing here is counted as complete.

## Founder decisions

| # | Decision | Blocks | Options / recommendation | Owner |
|---|---|---|---|---|
| 1 | OFF-01 mitigation | Offline data protection implementation + rooted-device test | A SQLCipher + secure-storage key (**recommended**), B platform file protection only, C selective app-layer encryption, D signed residual-risk acceptance. Web build has no SQLCipher - a residual note is needed under A. | Founder |
| 2 | F6 pricing (Q75/Q76) | Real invoices, pricing page, plan seed | Confirm or adjust the seeded Starter/Growth/Enterprise AED tiers, allowances and overage. | Founder |
| 3 | Q137/Q138 transfer defaults | Transfer cockpit final rules | Q137 allow transfer with recovery queue (default applied); Q138 cross-org platform-only (default applied). | Founder |
| 4 | Q139-Q142 template defaults | Template governance final rules | Q139 owner publish/others approval, Q140 retired-template replay, Q141 stages in pilot, Q142 area-manager read-only - all implemented on defaults. | Founder |
| 5 | TPL0-01 basis | Template audit completeness | Recover the original T1-T11 audit or formally close it as lost. | Founder |
| 6 | M7-08 pilot gate | First pilot | Sign the gate after the GO-LIVE rows are evidenced. | Founder |
| 7 | M0-02 history purge | External sharing/public repo | Purge before the repo leaves the team; rotation already done. | Founder/ops |
| 8 | M5-08 gateway | Card gateway go-live | Pick Razorpay or Stripe after AED support is confirmed; manual invoicing stands meanwhile. | Founder |

## External / infrastructure

| # | Blocker | Blocks | Unblocks when |
|---|---|---|---|
| 1 | Staging host + wildcard DNS + TLS certificate | M6-03/M6-04 deployment, LC9 Playwright, fault-injected alerts, rollback rehearsal | Founder/ops provides a host and DNS-01-capable provider (Q86) |
| 2 | Off-host backup target + key custody + 14-day history | GO-LIVE O1/O2, restore drill | Founder names the target/custodian (Q90) |
| 3 | External penetration test | GO-LIVE S4 | Founder commissions it (M6-11 pack is ready) |
| 4 | Legal review/publication of Terms/Privacy/DPA | GO-LIVE L1/L2 | Founder/lawyer (Q92/Q94) |
| 5 | Support mailbox + domain | GO-LIVE P1/P2 | Founder chooses the address (Q98) |
| 6 | Apex domain | Marketing site + subdomains | Founder chooses it (Q97) |
| 7 | SMS sender-ID / WhatsApp Business approval | Real SMS/WhatsApp delivery | Founder completes vendor approvals (Q88) |
| 8 | APNs/FCM credentials | Push end-to-end | Founder creates them |
| 9 | Production row-count re-verification (F1) | Final legacy-deletion confidence | Access to production data |
| 10 | Second API instance | M6-06 external rate-limit store | Scaling trigger |

## What is blocked only by engineering time

The remaining engineering cards in `26-REMEDIATION-EXECUTION-LEDGER.md`
(INT-01 client chooser, MPI-01, TCH-01, M5-PUSH client, R3-LANG, TCH-03,
M0-TZ, BRND-01, ARCH-01, C-DELTA-1, DOC-01, TI-02) need code work, not a
decision - except M5-PUSH, which additionally needs the APNs/FCM credentials
above for full end-to-end proof.
