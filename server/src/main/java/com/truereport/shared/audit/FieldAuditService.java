package com.truereport.shared.audit;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.shared.web.RequestIdFilter;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.MDC;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;


/**
 * Append-only, field-level audit trail for the rebuilt platform configuration.
 */
@Service
public class FieldAuditService {

    private final JdbcTemplate jdbc;
    private final ObjectMapper objectMapper;
    private final com.truereport.shared.security.PiiCipher pii;

    public FieldAuditService(
            JdbcTemplate jdbc,
            ObjectMapper objectMapper,
            com.truereport.shared.security.PiiCipher pii) {
        this.jdbc = jdbc;
        this.objectMapper = objectMapper;
        this.pii = pii;
    }

    public void record(CurrentUser actor, String action, String entityType, String entityId,
                       Object before, Object after, String reason, HttpServletRequest request) {
        jdbc.update(
                """
                INSERT INTO platform_audit_events
                    (id, actor_user_id, actor_role, action_code, entity_type, entity_id, reason,
                     before_json, after_json, trace_id, ip_address, occurred_at, pii_protected)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP, TRUE)
                """,
                UuidV7.generate().toString(),
                actor == null || actor.userId() == null ? null : actor.userId().toString(),
                actor == null ? null : actor.role(),
                action,
                entityType,
                entityId,
                trim(reason, 255),
                "JOB".equals(entityType) ? protectJobPii(toJson(before)) : toJson(before),
                "JOB".equals(entityType) ? protectJobPii(toJson(after)) : toJson(after),
                MDC.get(RequestIdFilter.MDC_KEY),
                request == null ? null : trim(request.getRemoteAddr(), 64));
    }

    @org.springframework.context.event.EventListener(
            org.springframework.boot.context.event.ApplicationReadyEvent.class)
    public void backfillJobPii() {
        while (true) {
            var rows =
                    jdbc.queryForList(
                            """
                            SELECT id,before_json,after_json FROM platform_audit_events
                            WHERE entity_type='JOB' AND action_code IN ('JOB_UPDATED','JOB_UNASSIGNED','JOB_RESCHEDULED')
                              AND pii_protected=FALSE ORDER BY action_code,id LIMIT 200
                            """);
            if (rows.isEmpty()) return;
            for (var row : rows)
                jdbc.update(
                        "UPDATE platform_audit_events SET before_json=?,after_json=?,pii_protected=TRUE WHERE id=? AND pii_protected=FALSE",
                        protectJobPii((String) row.get("before_json")),
                        protectJobPii((String) row.get("after_json")),
                        row.get("id"));
        }
    }

    private String protectJobPii(String json) {
        if (json == null) return null;
        try {
            var node = objectMapper.readTree(json);
            protect(node);
            return objectMapper.writeValueAsString(node);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Cannot protect job audit JSON", exception);
        }
    }

    private void protect(com.fasterxml.jackson.databind.JsonNode node) {
        if (node.isObject()) {
            var object = (com.fasterxml.jackson.databind.node.ObjectNode) node;
            for (String field :
                    java.util.List.of(
                            "customerName",
                            "customerPhone",
                            "customerEmail",
                            "vehicleVin",
                            "vehiclePlate")) {
                var value = object.remove(field);
                if (value != null) {
                    if (value.isNull()) object.putNull(field + "Encrypted");
                    else object.put(field + "Encrypted", pii.encrypt(value.asText()));
                }
            }
            object.elements().forEachRemaining(this::protect);
        } else if (node.isArray()) node.elements().forEachRemaining(this::protect);
    }

    private String toJson(Object value) {
        if (value == null) {
            return null;
        }
        try {
            return objectMapper.writeValueAsString(value);
        } catch (JsonProcessingException ex) {
            return String.valueOf(value);
        }
    }

    private static String trim(String value, int max) {
        if (value == null) {
            return null;
        }
        return value.length() <= max ? value : value.substring(0, max);
    }
}
