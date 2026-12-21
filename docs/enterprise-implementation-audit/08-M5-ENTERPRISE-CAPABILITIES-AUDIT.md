# 08 - M5 Enterprise Capabilities Audit

Audited at HEAD `5f914e2`. Plan source: `M5-enterprise.md`.
Backend evidence: `inventory/surefire-summary.tsv`; client: workshop 504,
technician 748, platform 556 green.

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| M5-01 | SSO schema + platform config | `PlatformSsoConfigIntegrationTest` 4/4, `SsoConfigServiceTest` 9/9 green; `V178` applied; secret stored encrypted, write-only | VERIFIED_COMPLETE |
| M5-02 | API keys backend | `ApiKeyServiceTest` 10/10, `ApiKeyAuthIntegrationTest` 8/8, `ApiKeyAuthenticationFilterTest` 6/6, `ApiKeyRateLimiterTest` 1/1 green; `V179` applied; hashed key, prefix, branch binding, scope checks | VERIFIED_COMPLETE |
| M5-03 | API keys + webhooks admin UI (workshop) | Workshop settings `webhooks_test`, `integrations_test` groups in the green workshop suite; secret-once dialog | VERIFIED_COMPLETE |
| M5-04 | Outbound webhooks + outbox writers | `WebhookIntegrationTest` 6/6 green; `V180` applied; signature, dedupe, retry/dead-letter logic read (`WebhookDispatcher`, `WebhookService`) | VERIFIED_COMPLETE |
| M5-05 | SMS provider | `HttpSmsProviderTest` 7/7, `SmsDeliveryProviderTest` 5/5, selection/condition tests, `SmsDeliveryIntegrationTest` 2/2, `E164Test` 3/3 green; vendor endpoint/key are env names | VERIFIED_COMPLETE (real vendor sandbox is external) |
| M5-06 | WhatsApp provider | `HttpWhatsAppProviderTest` 10/10, `WhatsAppDeliveryProviderTest` 5/5, selection/condition tests, `WhatsAppDeliveryIntegrationTest` 3/3 green | VERIFIED_COMPLETE (vendor sandbox external) |
| M5-07 | Push notifications | Server: `HttpPushProviderTest` 11/11, `PushSenderIntegrationTest` 4/4, `DeviceTokenApiIntegrationTest` 6/6, rate-limit and selection tests green; `V182` device_tokens. **Client push token registration is absent from the technician app** (grep: no FCM/APNs/device-token lifecycle) | PARTIALLY_IMPLEMENTED |
| M5-08 | Payment gateway go-live | Not implemented. `ManualPaymentProvider` throws not-implemented for checkout/webhook parse; vendor pick Q79 open | DEFERRED_BY_APPROVED_DECISION |
| M5-09 | SSO login flow + Q49 checkpoint | `SsoLoginIntegrationTest` 12/12, `IdTokenVerifierTest` 6/6, `OidcProviderClientTest` 6/6 green; Q49 checkpoint recorded in the session log (NO-2FA stands, revisit at first enterprise security review) | VERIFIED_COMPLETE |

## Notes

- Vendor-dependent functionality (real SMS/WhatsApp delivery, APNs/FCM credentials,
  gateway) is implemented behind provider interfaces with fake/HTTP test doubles.
  External credentials and sandboxes are founder/external items, not code gaps,
  except M5-08 which is deliberately deferred.
- M5-07's client half is the only code gap: the technician app never registers a
  device token, so push cannot reach a device even though the server supports it.
