package com.truereport.shared.outbox;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.time.InstantTimes;
import com.truereport.shared.uuid.UuidV7;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

/**
 * M5-04: the outbox writer business code calls inside its own transaction
 * (M5-enterprise §C.3/§E). {@code PROPAGATION_MANDATORY} makes transaction
 * safety structural: a caller without one fails loudly instead of silently
 * writing an event that could commit without its state change (or the other
 * way round).
 *
 * <p>The stored payload is the delivery envelope consumers receive:
 * {@code eventId} (the outbox row id - stable across retries, the receiver's
 * dedupe key per §G.5), {@code eventType}, {@code organisationId},
 * {@code occurredAt} (ISO-8601 UTC) and {@code data} (event-specific ids and
 * status only - no PII, no secrets).
 */
@Service
public class OutboxWriter {

    private final OutboxEventRepository events;
    private final ObjectMapper objectMapper;
    private final Clock clock;

    public OutboxWriter(OutboxEventRepository events, ObjectMapper objectMapper, Clock clock) {
        this.events = events;
        this.objectMapper = objectMapper;
        this.clock = clock;
    }

    /**
     * Appends one event to the outbox in the caller's transaction and returns
     * its event id.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public String publish(String aggregateType, String aggregateId, String eventType,
                          UUID organisationId, Map<String, Object> data) {
        LocalDateTime now = LocalDateTime.now(clock);
        String eventId = UuidV7.generate().toString();
        Map<String, Object> envelope = new LinkedHashMap<>();
        envelope.put("eventId", eventId);
        envelope.put("eventType", eventType);
        envelope.put("organisationId", organisationId == null ? null : organisationId.toString());
        envelope.put("occurredAt", InstantTimes.formatUtc(now));
        envelope.put("data", data == null ? Map.of() : data);
        try {
            events.save(new OutboxEvent(eventId, aggregateType, aggregateId, eventType,
                    objectMapper.writeValueAsString(envelope), now));
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Unable to serialize outbox payload", exception);
        }
        return eventId;
    }
}
