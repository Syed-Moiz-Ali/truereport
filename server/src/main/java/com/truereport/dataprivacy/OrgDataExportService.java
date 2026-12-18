package com.truereport.dataprivacy;

import com.truereport.dataprivacy.OrgDataExportBundle.Bundle;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.ExportDto;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.ExportRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.shared.time.InstantTimes;
import com.truereport.shared.uuid.UuidV7;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * M6-09 organisation data export (M6-scale-ops §E/§F). An ORG_OWNER requests
 * an export; the leased worker builds the bundle asynchronously into object
 * storage under {@code orgs/{oid}/exports/}; the status endpoint issues a
 * single-use, short-lived download token (only its SHA-256 hash is stored).
 * Every step is audited.
 */
@Service
public class OrgDataExportService {

    private static final Logger log = LoggerFactory.getLogger(OrgDataExportService.class);

    /** M6-05 lease unit for the export worker. */
    static final String WORKER_LEASE = "data-export";

    private static final SecureRandom RANDOM = new SecureRandom();

    private final JdbcTemplate jdbc;
    private final ObjectStorage storage;
    private final OrgDataExportBundle bundles;
    private final DataRightsProperties properties;
    private final FieldAuditService audit;

    public OrgDataExportService(JdbcTemplate jdbc, ObjectStorage storage,
                                OrgDataExportBundle bundles, DataRightsProperties properties,
                                FieldAuditService audit) {
        this.jdbc = jdbc;
        this.storage = storage;
        this.bundles = bundles;
        this.properties = properties;
        this.audit = audit;
    }

    @Transactional
    public ExportDto request(CurrentUser actor, ExportRequest body, HttpServletRequest http) {
        requireOwner(actor);
        UUID organisationId = actor.requireOrg();
        String orgHex = hex(organisationId);
        requireActiveOrganisation(orgHex);

        UUID id = UuidV7.generate();
        jdbc.update("""
                INSERT INTO org_data_export_jobs
                    (id, organisation_id, requested_by, status, created_at, updated_at, version)
                VALUES (UNHEX(?), UNHEX(?), UNHEX(?), 'QUEUED', UTC_TIMESTAMP(6),
                        UTC_TIMESTAMP(6), 0)
                """, hex(id), orgHex, hex(actor.userId()));
        audit.record(actor, "ORG_DATA_EXPORT_REQUESTED", "ORGANISATION",
                organisationId.toString(), null, Map.of("exportId", id.toString()),
                body == null ? null : body.reason(), http);
        return row(orgHex, id);
    }

    @Transactional
    public List<ExportDto> list(CurrentUser actor) {
        requireOwner(actor);
        String orgHex = hex(actor.requireOrg());
        return jdbc.queryForList("""
                SELECT HEX(id) AS id FROM org_data_export_jobs
                WHERE organisation_id = UNHEX(?) ORDER BY created_at DESC LIMIT 20
                """, String.class, orgHex).stream()
                .map(id -> row(orgHex, UUID.fromString(dashed(id))))
                .toList();
    }

    @Transactional
    public ExportDto status(CurrentUser actor, String id) {
        requireOwner(actor);
        String orgHex = hex(actor.requireOrg());
        ExportDto dto = row(orgHex, uuid(id));
        if ("READY".equals(dto.status())) {
            String token = createDownloadToken(dto.id());
            return new ExportDto(dto.id(), dto.status(), dto.createdAt(), dto.completedAt(),
                    dto.expiresAt(), dto.bytes(), dto.entryCount(),
                    "/api/v1/org/data-exports/" + dto.id() + "/download?token=" + token,
                    dto.failureReason());
        }
        return dto;
    }

    @Transactional
    public byte[] download(CurrentUser actor, String id, String token) {
        requireOwner(actor);
        String orgHex = hex(actor.requireOrg());
        UUID exportId = uuid(id);
        if (token == null || token.isBlank()) {
            throw ApiException.notFound();
        }
        String storageKey = jdbc.query("""
                SELECT storage_key FROM org_data_export_jobs
                WHERE id = UNHEX(?) AND organisation_id = UNHEX(?) AND status = 'READY'
                """, (rs, i) -> rs.getString(1), hex(exportId), orgHex).stream()
                .findFirst().orElseThrow(ApiException::notFound);
        int used = jdbc.update("""
                UPDATE org_data_export_links SET used_at = UTC_TIMESTAMP(6)
                WHERE token_hash = ? AND used_at IS NULL AND expires_at > UTC_TIMESTAMP(6)
                  AND export_id = UNHEX(?)
                """, sha256(token), hex(exportId));
        if (used == 0) {
            throw ApiException.notFound();
        }
        audit.record(actor, "ORG_DATA_EXPORT_DOWNLOADED", "ORGANISATION",
                actor.requireOrg().toString(), null, Map.of("exportId", exportId.toString()),
                null, null);
        return storage.get(storageKey);
    }

    /**
     * Claims and processes one QUEUED export. Returns false when the queue is
     * empty. Called by the leased worker; tests call it directly.
     */
    public boolean processNextQueued() {
        List<String> queued = jdbc.queryForList(
                "SELECT HEX(id) FROM org_data_export_jobs WHERE status = 'QUEUED'"
                        + " ORDER BY created_at LIMIT 5", String.class);
        for (String idHex : queued) {
            int claimed = jdbc.update("""
                    UPDATE org_data_export_jobs
                    SET status = 'RUNNING', updated_at = UTC_TIMESTAMP(6), version = version + 1
                    WHERE id = UNHEX(?) AND status = 'QUEUED'
                    """, idHex);
            if (claimed == 1) {
                process(idHex);
                return true;
            }
        }
        return false;
    }

    private void process(String idHex) {
        String orgHex = jdbc.queryForObject(
                "SELECT HEX(organisation_id) FROM org_data_export_jobs WHERE id = UNHEX(?)",
                String.class, idHex);
        UUID organisationId = UUID.fromString(dashed(orgHex));
        try {
            Bundle bundle = bundles.build(organisationId);
            String storageKey = "orgs/" + organisationId + "/exports/" + dashed(idHex) + ".zip";
            storage.put(storageKey, bundle.content(), "application/zip");
            jdbc.update("""
                    UPDATE org_data_export_jobs
                    SET status = 'READY', storage_key = ?, bytes = ?, entry_count = ?,
                        completed_at = UTC_TIMESTAMP(6),
                        expires_at = DATE_ADD(UTC_TIMESTAMP(6), INTERVAL ? DAY),
                        updated_at = UTC_TIMESTAMP(6), version = version + 1
                    WHERE id = UNHEX(?)
                    """, storageKey, bundle.content().length, bundle.entries(),
                    properties.exportRetentionDays(), idHex);
            audit.recordActor(null, "SYSTEM", "ORG_DATA_EXPORT_COMPLETED", "ORGANISATION",
                    organisationId, Map.of("exportId", dashed(idHex),
                            "entries", bundle.entries(), "bytes", bundle.content().length),
                    null, organisationId, null);
        } catch (RuntimeException exception) {
            log.error("Organisation data export failed: {}", idHex, exception);
            jdbc.update("""
                    UPDATE org_data_export_jobs
                    SET status = 'FAILED', failure_reason = ?, updated_at = UTC_TIMESTAMP(6),
                        version = version + 1
                    WHERE id = UNHEX(?)
                    """, trim(exception.getMessage(), 500), idHex);
        }
    }

    private ExportDto row(String orgHex, UUID exportId) {
        Map<String, Object> row;
        try {
            row = jdbc.queryForMap("""
                    SELECT HEX(id) AS id, status, created_at, completed_at, expires_at,
                           bytes, entry_count, failure_reason
                    FROM org_data_export_jobs
                    WHERE id = UNHEX(?) AND organisation_id = UNHEX(?)
                    """, hex(exportId), orgHex);
        } catch (org.springframework.dao.EmptyResultDataAccessException exception) {
            throw ApiException.notFound();
        }
        String status = (String) row.get("status");
        LocalDateTime expiresAt = (LocalDateTime) row.get("expires_at");
        if ("READY".equals(status) && expiresAt != null
                && expiresAt.isBefore(LocalDateTime.now(ZoneOffset.UTC))) {
            expire(exportId);
            status = "EXPIRED";
        }
        return new ExportDto(dashed((String) row.get("id")), status,
                time(row.get("created_at")), time(row.get("completed_at")),
                time(row.get("expires_at")), number(row.get("bytes")),
                row.get("entry_count") == null ? null
                        : ((Number) row.get("entry_count")).intValue(),
                null, (String) row.get("failure_reason"));
    }

    private void expire(UUID exportId) {
        String storageKey = jdbc.query("""
                SELECT storage_key FROM org_data_export_jobs WHERE id = UNHEX(?)
                """, (rs, i) -> rs.getString(1), hex(exportId)).stream()
                .filter(key -> key != null).findFirst().orElse(null);
        if (storageKey != null) {
            try {
                storage.delete(storageKey);
            } catch (RuntimeException exception) {
                log.debug("Export bundle already gone from storage: {}", exportId);
            }
        }
        jdbc.update("""
                UPDATE org_data_export_jobs
                SET status = 'EXPIRED', storage_key = NULL, updated_at = UTC_TIMESTAMP(6),
                    version = version + 1
                WHERE id = UNHEX(?) AND status = 'READY'
                """, hex(exportId));
    }

    private String createDownloadToken(String exportId) {
        byte[] raw = new byte[32];
        RANDOM.nextBytes(raw);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(raw);
        jdbc.update("""
                INSERT INTO org_data_export_links
                    (id, export_id, token_hash, expires_at, created_at)
                VALUES (UNHEX(?), UNHEX(?), ?, DATE_ADD(UTC_TIMESTAMP(6), INTERVAL ? SECOND),
                        UTC_TIMESTAMP(6))
                """, hex(UuidV7.generate()), hex(uuid(exportId)), sha256(token),
                properties.exportLinkTtl().toSeconds());
        return token;
    }

    private void requireOwner(CurrentUser actor) {
        if (!"ORG_OWNER".equals(actor.effectiveOrgRole())) {
            throw ApiException.forbidden();
        }
    }

    private void requireActiveOrganisation(String orgHex) {
        Integer active = jdbc.queryForObject("""
                SELECT COUNT(*) FROM organisations
                WHERE id = UNHEX(?) AND status = 'ACTIVE' AND deleted_at IS NULL
                """, Integer.class, orgHex);
        if (active == null || active == 0) {
            throw ApiException.conflict("ORGANISATION_NOT_ACTIVE",
                    "The organisation is not active");
        }
    }

    private static UUID uuid(String value) {
        try {
            return UUID.fromString(value);
        } catch (RuntimeException exception) {
            throw ApiException.notFound();
        }
    }

    private static String hex(UUID id) {
        return id.toString().replace("-", "");
    }

    private static String dashed(String hex) {
        String value = hex.toLowerCase(java.util.Locale.ROOT);
        return value.substring(0, 8) + "-" + value.substring(8, 12) + "-"
                + value.substring(12, 16) + "-" + value.substring(16, 20) + "-"
                + value.substring(20);
    }

    private static byte[] sha256(String value) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }

    private static String time(Object value) {
        return value instanceof LocalDateTime dateTime ? InstantTimes.formatUtc(dateTime) : null;
    }

    private static Long number(Object value) {
        return value == null ? null : ((Number) value).longValue();
    }

    private static String trim(String value, int max) {
        if (value == null) {
            return null;
        }
        return value.length() <= max ? value : value.substring(0, max);
    }
}
