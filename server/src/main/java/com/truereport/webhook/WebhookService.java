package com.truereport.webhook;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import com.truereport.shared.security.SecretCipher;
import com.truereport.shared.time.InstantTimes;
import com.truereport.webhook.api.WebhookDtos.CreateWebhookRequest;
import com.truereport.webhook.api.WebhookDtos.CreatedWebhookDto;
import com.truereport.webhook.api.WebhookDtos.WebhookDeliveryDto;
import com.truereport.webhook.api.WebhookDtos.WebhookDeliveryPageDto;
import com.truereport.webhook.api.WebhookDtos.WebhookDto;
import com.truereport.webhook.api.WebhookDtos.WebhookTestResultDto;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.net.URI;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/**
 * M5-04 organisation webhook management (M5-enterprise §F/§J): subscription
 * CRUD, the synchronous test ping and the delivery log.
 *
 * <p>Authorisation is the M2-02 org permission gate ({@code WEBHOOKS_MANAGE},
 * ORG_OWNER/ORG_ADMIN only); the organisation always comes from the session
 * and a cross-org subscription id is a neutral 404. Signing secrets are
 * generated server-side, stored only as SecretCipher ciphertext and shown
 * exactly once at creation.
 */
@Service
public class WebhookService {

    /** Raw signing secrets are prefixed so they are recognisable in a receiver's config. */
    public static final String SECRET_PREFIX = "whsec_";
    private static final int SECRET_BYTES = 32;

    private final WebhookSubscriptionRepository subscriptions;
    private final WebhookDeliveryRepository deliveries;
    private final WebhookDeliveryWorker deliveryWorker;
    private final SecretCipher cipher;
    private final FieldAuditService audit;
    private final ObjectMapper objectMapper;
    private final Clock clock;
    private final boolean allowPrivateTargets;
    private final SecureRandom random = new SecureRandom();

    public WebhookService(WebhookSubscriptionRepository subscriptions,
                          WebhookDeliveryRepository deliveries,
                          WebhookDeliveryWorker deliveryWorker,
                          SecretCipher cipher,
                          FieldAuditService audit,
                          ObjectMapper objectMapper,
                          Clock clock,
                          @org.springframework.beans.factory.annotation.Value(
                                  "${truereport.webhook.allow-private-targets:false}")
                          boolean allowPrivateTargets) {
        this.subscriptions = subscriptions;
        this.deliveries = deliveries;
        this.deliveryWorker = deliveryWorker;
        this.cipher = cipher;
        this.audit = audit;
        this.objectMapper = objectMapper;
        this.clock = clock;
        this.allowPrivateTargets = allowPrivateTargets;
    }

    // ------------------------------------------------------------- lifecycle

    @Transactional
    public CreatedWebhookDto create(CurrentUser caller, CreateWebhookRequest request,
                                    HttpServletRequest http) {
        caller.requireOrgPermission(OrgPermission.WEBHOOKS_MANAGE);
        UUID organisationId = caller.requireOrg();
        if (request == null) {
            throw validation("WEBHOOK_URL_INVALID", "error.webhook.urlInvalid",
                    new FieldIssue("url", "WEBHOOK_URL_INVALID",
                            "error.webhook.urlInvalid", null, null));
        }
        String url = requireUrl(request.url());
        String events = requireEvents(request.events());
        String description = trimToNull(request.description());
        if (description != null && description.length() > 255) {
            throw validation("WEBHOOK_DESCRIPTION_INVALID", "error.webhook.urlInvalid",
                    new FieldIssue("description", "WEBHOOK_DESCRIPTION_INVALID",
                            "error.webhook.urlInvalid", null, null));
        }
        String secret = generateSecret(random);
        WebhookSubscription subscription = subscriptions.save(new WebhookSubscription(
                organisationId, url, cipher.encrypt(secret), events, description,
                caller.userId()));
        audit.record(caller, "WEBHOOK_CREATED", "WEBHOOK", subscription.getId().toString(),
                null, auditView(subscription), null, http, organisationId, null);
        return new CreatedWebhookDto(toDto(subscription), secret);
    }

    @Transactional(readOnly = true)
    public List<WebhookDto> list(CurrentUser caller) {
        caller.requireOrgPermission(OrgPermission.WEBHOOKS_MANAGE);
        return subscriptions.findByOrganisationIdOrderByCreatedAtDesc(caller.requireOrg())
                .stream()
                .map(WebhookService::toDto)
                .toList();
    }

    /**
     * DELETE is a deactivation: deliveries keep the subscription FK and the
     * history stays readable. Idempotent - an already inactive row is a no-op.
     */
    @Transactional
    public void deactivate(CurrentUser caller, UUID id, HttpServletRequest http) {
        caller.requireOrgPermission(OrgPermission.WEBHOOKS_MANAGE);
        UUID organisationId = caller.requireOrg();
        WebhookSubscription subscription =
                requireSubscription(organisationId, id);
        if (!subscription.isActive()) {
            return;
        }
        Map<String, Object> before = auditView(subscription);
        subscription.deactivate();
        subscription = subscriptions.save(subscription);
        audit.record(caller, "WEBHOOK_DELETED", "WEBHOOK", subscription.getId().toString(),
                before, auditView(subscription), null, http, organisationId, null);
    }

    /**
     * Sends one signed PING synchronously and records it in the delivery log.
     * The HTTP call runs in the worker (own transaction, bounded timeouts),
     * never in a business transaction.
     */
    public WebhookTestResultDto test(CurrentUser caller, UUID id, HttpServletRequest http) {
        caller.requireOrgPermission(OrgPermission.WEBHOOKS_MANAGE);
        UUID organisationId = caller.requireOrg();
        WebhookSubscription subscription = requireSubscription(organisationId, id);
        if (!subscription.isActive()) {
            throw new ApiException(HttpStatus.CONFLICT, "WEBHOOK_INACTIVE",
                    "error.webhook.inactive", "The webhook subscription is inactive");
        }
        String eventId = "ping-" + UUID.randomUUID();
        String payload = pingPayload(eventId, subscription);
        WebhookDelivery delivery = deliveries.save(new WebhookDelivery(
                subscription.getId(), eventId, WebhookEventType.PING, payload));
        deliveryWorker.deliver(delivery.getId());
        WebhookDelivery attempted = deliveries.findById(delivery.getId()).orElse(delivery);
        Map<String, Object> metadata = new LinkedHashMap<>();
        metadata.put("eventId", eventId);
        metadata.put("status", attempted.getStatus());
        metadata.put("responseStatus", attempted.getResponseStatus());
        audit.record(caller, "WEBHOOK_TESTED", "WEBHOOK", subscription.getId().toString(),
                null, metadata, null, http, organisationId, null);
        return new WebhookTestResultDto(
                WebhookDelivery.STATUS_SENT.equals(attempted.getStatus()),
                attempted.getResponseStatus(), attempted.getLastError());
    }

    @Transactional(readOnly = true)
    public WebhookDeliveryPageDto deliveries(CurrentUser caller, UUID id, int page, int size) {
        caller.requireOrgPermission(OrgPermission.WEBHOOKS_MANAGE);
        WebhookSubscription subscription = requireSubscription(caller.requireOrg(), id);
        int safePage = Math.max(page, 0);
        int safeSize = Math.min(Math.max(size, 1), 100);
        Page<WebhookDelivery> result = deliveries.findBySubscriptionIdOrderByCreatedAtDesc(
                subscription.getId(), PageRequest.of(safePage, safeSize));
        return new WebhookDeliveryPageDto(result.getContent().stream()
                .map(WebhookService::toDto)
                .toList(), result.getTotalElements(), safePage, safeSize);
    }

    // -------------------------------------------------------------- helpers

    private WebhookSubscription requireSubscription(UUID organisationId, UUID id) {
        return subscriptions.findByIdAndOrganisationId(id, organisationId)
                .orElseThrow(ApiException::notFound);
    }

    private String pingPayload(String eventId, WebhookSubscription subscription) {
        Map<String, Object> envelope = new LinkedHashMap<>();
        envelope.put("eventId", eventId);
        envelope.put("eventType", WebhookEventType.PING);
        envelope.put("organisationId", subscription.getOrganisationId().toString());
        envelope.put("occurredAt", InstantTimes.formatUtc(LocalDateTime.now(clock)));
        envelope.put("data", Map.of("subscriptionId", subscription.getId().toString()));
        try {
            return objectMapper.writeValueAsString(envelope);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Unable to serialize ping payload", exception);
        }
    }

    private String requireUrl(String raw) {
        String value = raw == null ? "" : raw.trim();
        URI uri = null;
        if (!value.isEmpty() && value.length() <= 500) {
            try {
                uri = URI.create(value);
            } catch (IllegalArgumentException ignored) {
                uri = null;
            }
        }
        String scheme = uri == null ? null : uri.getScheme();
        boolean web = "https".equalsIgnoreCase(scheme) || "http".equalsIgnoreCase(scheme);
        if (uri == null || !web || uri.getHost() == null || uri.getHost().isBlank()
                || (!allowPrivateTargets && isPrivateTarget(uri.getHost()))) {
            throw validation("WEBHOOK_URL_INVALID", "error.webhook.urlInvalid",
                    new FieldIssue("url", "WEBHOOK_URL_INVALID",
                            "error.webhook.urlInvalid", null, null));
        }
        return value;
    }

    /**
     * Rejects loopback/private/link-local literals (SSRF defence: the server
     * makes the request). Hostnames are not resolved here - DNS-based
     * rebinding defence is a deployment-level egress policy concern.
     */
    static boolean isPrivateTarget(String host) {
        String value = host.toLowerCase(Locale.ROOT);
        if (value.equals("localhost") || value.endsWith(".localhost")
                || value.equals("0.0.0.0") || value.contains("::1")
                || value.startsWith("[fe80") || value.startsWith("[fc")
                || value.startsWith("[fd")) {
            return true;
        }
        if (value.matches("\\d{1,3}(\\.\\d{1,3}){3}")) {
            String[] parts = value.split("\\.");
            int first = Integer.parseInt(parts[0]);
            int second = Integer.parseInt(parts[1]);
            return first == 0 || first == 127 || first == 10
                    || (first == 192 && second == 168)
                    || (first == 172 && second >= 16 && second <= 31)
                    || (first == 169 && second == 254);
        }
        return false;
    }

    private static String requireEvents(List<String> raw) {
        if (raw == null || raw.isEmpty()) {
            throw validation("WEBHOOK_EVENTS_REQUIRED", "error.webhook.eventsRequired",
                    new FieldIssue("events", "WEBHOOK_EVENTS_REQUIRED",
                            "error.webhook.eventsRequired", null, null));
        }
        LinkedHashSet<String> unique = new LinkedHashSet<>();
        for (String event : raw) {
            String value = event == null ? "" : event.trim();
            if (!WebhookEventType.SUBSCRIBABLE.contains(value)) {
                throw validation("WEBHOOK_EVENT_UNKNOWN", "error.webhook.eventUnknown",
                        new FieldIssue("events", "WEBHOOK_EVENT_UNKNOWN",
                                "error.webhook.eventUnknown", null, null));
            }
            unique.add(value);
        }
        String csv = String.join(",", unique);
        if (csv.length() > 255) {
            throw validation("WEBHOOK_EVENTS_REQUIRED", "error.webhook.eventsRequired",
                    new FieldIssue("events", "WEBHOOK_EVENTS_REQUIRED",
                            "error.webhook.eventsRequired", null, null));
        }
        return csv;
    }

    static String generateSecret(SecureRandom random) {
        byte[] secret = new byte[SECRET_BYTES];
        random.nextBytes(secret);
        return SECRET_PREFIX + Base64.getUrlEncoder().withoutPadding().encodeToString(secret);
    }

    private static String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static Map<String, Object> auditView(WebhookSubscription subscription) {
        Map<String, Object> view = new LinkedHashMap<>();
        view.put("url", subscription.getUrl());
        view.put("events", subscription.eventList());
        view.put("active", subscription.isActive());
        view.put("description", subscription.getDescription());
        return view;
    }

    private static WebhookDto toDto(WebhookSubscription subscription) {
        return new WebhookDto(subscription.getId(), subscription.getUrl(),
                subscription.eventList(), subscription.isActive(),
                subscription.getDescription(),
                InstantTimes.formatUtc(subscription.getCreatedAt()),
                InstantTimes.formatUtc(subscription.getUpdatedAt()));
    }

    private static WebhookDeliveryDto toDto(WebhookDelivery delivery) {
        return new WebhookDeliveryDto(delivery.getId(), delivery.getEventId(),
                delivery.getEventType(), delivery.getStatus(), delivery.getAttempts(),
                InstantTimes.formatUtc(delivery.getLastAttemptAt()),
                delivery.getResponseStatus(),
                InstantTimes.formatUtc(delivery.getNextRetryAt()),
                delivery.getLastError(),
                InstantTimes.formatUtc(delivery.getCreatedAt()));
    }

    private static ApiException validation(String code, String messageKey, FieldIssue issue) {
        return ApiException.validation(code, "Webhook request is invalid", List.of(issue));
    }
}
