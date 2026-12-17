package com.truereport.webhook.api;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;

import java.util.List;
import java.util.UUID;

/**
 * M5-04 outbound webhook JSON shapes (M5-enterprise §D/§F/§J).
 *
 * <p>{@code secret} appears exactly once, in {@link CreatedWebhookDto} on
 * creation - reads never return it (the server needs it to sign deliveries,
 * so it is stored encrypted, not hashed).
 */
public final class WebhookDtos {

    private WebhookDtos() {
    }

    /** POST body: the receiver URL, selected event names and an optional label. */
    public record CreateWebhookRequest(
            @NotBlank @Size(max = 500) String url,
            @NotEmpty List<String> events,
            @Size(max = 255) String description) {
    }

    /** List/read shape - never the signing secret. */
    public record WebhookDto(UUID id,
                             String url,
                             List<String> events,
                             boolean active,
                             String description,
                             String createdAt,
                             String updatedAt) {
    }

    /** Creation response: metadata plus the signing secret, shown once. */
    public record CreatedWebhookDto(WebhookDto webhook, String secret) {
    }

    /** One row of the delivery log. */
    public record WebhookDeliveryDto(UUID id,
                                     String eventId,
                                     String eventType,
                                     String status,
                                     int attempts,
                                     String lastAttemptAt,
                                     Integer responseStatus,
                                     String nextRetryAt,
                                     String lastError,
                                     String createdAt) {
    }

    /** Paginated delivery log (page is 0-based like every repo page). */
    public record WebhookDeliveryPageDto(List<WebhookDeliveryDto> items,
                                         long total,
                                         int page,
                                         int size) {
    }

    /** Outcome of a synchronous test ping. */
    public record WebhookTestResultDto(boolean delivered, Integer responseStatus, String error) {
    }
}
