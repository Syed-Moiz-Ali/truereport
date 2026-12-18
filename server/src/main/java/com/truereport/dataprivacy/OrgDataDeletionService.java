package com.truereport.dataprivacy;

import com.truereport.dataprivacy.api.OrgDataRightsDtos.ConfirmDeleteRequest;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.DeleteRequest;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.DeleteRequestDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.shared.time.InstantTimes;
import com.truereport.shared.uuid.UuidV7;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * M6-09 organisation deletion requests (M6-scale-ops §E/§F/§G.5). Maker/
 * checker: an ORG_OWNER requests, a PLATFORM_OWNER confirms by typing the org
 * slug. Confirmation is a soft delete + PII anonymisation - it never
 * hard-deletes rows or files synchronously:
 *
 * <ul>
 *   <li>organisation and branches disabled, memberships disabled, refresh
 *       tokens revoked (login/session blocked);</li>
 *   <li>customer PII on jobs anonymised, public report links revoked (they
 *       404 immediately, stronger than the spec's post-grace wording);</li>
 *   <li>member users with no other organisation are anonymised and
 *       disabled; users shared with another organisation keep their account
 *       and only lose this organisation's memberships.</li>
 * </ul>
 *
 * <p>Kept deliberately: the unified audit trail (legal evidence), immutable
 * report snapshots and backups (backup residual is disclosed in the terms,
 * M6-02 rotation). A legal hold ({@code organisations.retention_hold}) blocks
 * both the request and the confirmation.
 */
@Service
public class OrgDataDeletionService {

    private static final String DELETED_ORG_NAME = "Deleted organisation";
    private static final String REDACTED = "[deleted]";

    private final JdbcTemplate jdbc;
    private final PiiCipher pii;
    private final FieldAuditService audit;

    public OrgDataDeletionService(JdbcTemplate jdbc, PiiCipher pii, FieldAuditService audit) {
        this.jdbc = jdbc;
        this.pii = pii;
        this.audit = audit;
    }

    @Transactional
    public DeleteRequestDto request(CurrentUser actor, DeleteRequest body,
                                    HttpServletRequest http) {
        requireOwner(actor);
        UUID organisationId = actor.requireOrg();
        String orgHex = hex(organisationId);
        Map<String, Object> org = organisation(orgHex);
        if (org.get("deleted_at") != null || !"ACTIVE".equals(org.get("status"))) {
            throw ApiException.conflict("ORGANISATION_NOT_ACTIVE",
                    "The organisation is not active");
        }
        if (Boolean.TRUE.equals(org.get("retention_hold"))) {
            throw ApiException.conflict("DATA_RETENTION_HOLD",
                    "A legal hold blocks deletion requests for this organisation");
        }
        Integer pending = jdbc.queryForObject("""
                SELECT COUNT(*) FROM org_data_delete_requests
                WHERE organisation_id = UNHEX(?) AND status = 'PENDING_REVIEW'
                """, Integer.class, orgHex);
        if (pending != null && pending > 0) {
            throw ApiException.conflict("DELETE_REQUEST_PENDING",
                    "A deletion request is already pending review");
        }
        UUID id = UuidV7.generate();
        jdbc.update("""
                INSERT INTO org_data_delete_requests
                    (id, organisation_id, requested_by, status, reason, created_at,
                     updated_at, version)
                VALUES (UNHEX(?), UNHEX(?), UNHEX(?), 'PENDING_REVIEW', ?, UTC_TIMESTAMP(6),
                        UTC_TIMESTAMP(6), 0)
                """, hex(id), orgHex, hex(actor.userId()),
                body == null ? null : trim(body.reason(), 500));
        jdbc.update("""
                UPDATE organisations SET deletion_requested_at = UTC_TIMESTAMP(6),
                    updated_at = UTC_TIMESTAMP(6), version = version + 1
                WHERE id = UNHEX(?)
                """, orgHex);
        audit.record(actor, "ORG_DATA_DELETE_REQUESTED", "ORGANISATION",
                organisationId.toString(), null, Map.of("requestId", id.toString()),
                body == null ? null : body.reason(), http);
        return row(orgHex, id);
    }

    @Transactional
    public List<DeleteRequestDto> list(CurrentUser actor) {
        requireOwner(actor);
        String orgHex = hex(actor.requireOrg());
        return jdbc.queryForList("""
                SELECT HEX(id) FROM org_data_delete_requests
                WHERE organisation_id = UNHEX(?) ORDER BY created_at DESC LIMIT 20
                """, String.class, orgHex).stream()
                .map(id -> row(orgHex, UUID.fromString(dashed(id))))
                .toList();
    }

    /**
     * Platform OWNER confirmation. {@code confirmSlug} must equal the org slug
     * (the typed confirm token, §F), the organisation must not be under a
     * legal hold, and the request must still be PENDING_REVIEW.
     */
    @Transactional
    public DeleteRequestDto confirm(CurrentUser platformActor, UUID organisationId,
                                    String requestId, ConfirmDeleteRequest body,
                                    HttpServletRequest http) {
        platformActor.requirePlatformPermission(PlatformPermission.ORG_MANAGE);
        UUID id = uuid(requestId);
        String orgHex = hex(organisationId);
        Map<String, Object> org = organisation(orgHex);
        Map<String, Object> request = requestRow(orgHex, id);
        if (!"PENDING_REVIEW".equals(request.get("status"))) {
            throw ApiException.conflict("DELETE_REQUEST_NOT_PENDING",
                    "The deletion request is no longer pending review");
        }
        if (body == null || body.confirmSlug() == null
                || !body.confirmSlug().trim().equals(org.get("slug"))) {
            throw ApiException.unprocessable("CONFIRM_TOKEN_MISMATCH",
                    "Type the organisation slug to confirm deletion");
        }
        if (Boolean.TRUE.equals(org.get("retention_hold"))) {
            throw ApiException.conflict("DATA_RETENTION_HOLD",
                    "A legal hold blocks deletion of this organisation");
        }
        if (org.get("deleted_at") != null) {
            throw ApiException.conflict("ORGANISATION_ALREADY_DELETED",
                    "The organisation is already deleted");
        }
        anonymise(orgHex, id, platformActor.userId());
        audit.record(platformActor, "ORG_DATA_DELETE_CONFIRMED", "ORGANISATION",
                organisationId.toString(), null,
                Map.of("requestId", id.toString(), "anonymised", true),
                "CONFIRMED", http, organisationId, null);
        return row(orgHex, id);
    }

    private void anonymise(String orgHex, UUID requestId, UUID confirmedBy) {
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        List<String> branchHexIds = jdbc.queryForList(
                "SELECT HEX(id) FROM workshops WHERE organisation_id = UNHEX(?)",
                String.class, orgHex);
        List<String> branchIds = branchHexIds.stream().map(OrgDataDeletionService::dashed).toList();
        List<String> memberHexIds = memberIds(orgHex, branchIds);

        anonymiseJobs(branchIds);
        anonymiseLegacyJobs(branchIds);
        revokePublicLinks(branchIds);

        jdbc.update("""
                UPDATE organisation_memberships
                SET status = 'DISABLED', updated_at = UTC_TIMESTAMP(6), version = version + 1
                WHERE organisation_id = UNHEX(?)
                """, orgHex);
        for (List<String> chunk : chunks(branchIds)) {
            jdbc.update("""
                    UPDATE workshop_memberships
                    SET status = 'DISABLED', updated_at = UTC_TIMESTAMP(6),
                        version = version + 1
                    WHERE workshop_id IN (%s)
                    """.formatted(binaryPlaceholders(chunk.size())), chunk.toArray());
            jdbc.update("""
                    UPDATE workshops SET status = 'DISABLED', updated_at = UTC_TIMESTAMP(6),
                        version = version + 1
                    WHERE id IN (%s)
                    """.formatted(binaryPlaceholders(chunk.size())), chunk.toArray());
        }
        revokeRefreshTokens(orgHex, memberHexIds);
        for (String memberHex : memberHexIds) {
            anonymiseMember(memberHex, orgHex, now);
        }
        jdbc.update("""
                UPDATE organisations
                SET status = 'DISABLED', deleted_at = UTC_TIMESTAMP(6),
                    anonymised_at = UTC_TIMESTAMP(6), name = ?, contact_email = NULL,
                    billing_email = NULL, brand_name = NULL, logo_key = NULL,
                    support_email = NULL, updated_at = UTC_TIMESTAMP(6), version = version + 1
                WHERE id = UNHEX(?)
                """, DELETED_ORG_NAME, orgHex);
        jdbc.update("""
                UPDATE org_data_delete_requests
                SET status = 'CONFIRMED', confirmed_by = UNHEX(?), confirmed_at = UTC_TIMESTAMP(6),
                    updated_at = UTC_TIMESTAMP(6), version = version + 1
                WHERE id = UNHEX(?)
                """, hex(confirmedBy), hex(requestId));
    }

    private void anonymiseJobs(List<String> branchIds) {
        String encrypted = pii.encrypt(REDACTED);
        for (List<String> chunk : chunks(branchIds)) {
            // gate-allow: business SQL - customer/vehicle PII is overwritten with a redaction marker
            jdbc.update("""
                    UPDATE platform_jobs
                    SET customer_name = ?, customer_phone = ?, customer_email = NULL,
                        vehicle_vin = ?, vehicle_plate = ?, vin_search = NULL,
                        plate_search = NULL, customer_name_search = NULL,
                        updated_at = UTC_TIMESTAMP(6), version = version + 1
                    WHERE workshop_id IN (%s)
                    """.formatted(placeholders(chunk.size())), encrypted, encrypted, encrypted,
                    encrypted, chunk.toArray());
        }
    }

    private void anonymiseLegacyJobs(List<String> branchIds) {
        for (List<String> chunk : chunks(branchIds)) {
            jdbc.update("""
                    UPDATE inspection_jobs
                    SET customer_name = ?, customer_phone = NULL, customer_email = NULL,
                        vehicle_vin = NULL, vehicle_plate = NULL,
                        updated_at = UTC_TIMESTAMP(6), version = version + 1
                    WHERE workshop_id IN (%s)
                    """.formatted(binaryPlaceholders(chunk.size())), REDACTED, chunk.toArray());
        }
    }

    private void revokePublicLinks(List<String> branchIds) {
        for (List<String> chunk : chunks(branchIds)) {
            jdbc.update("""
                    UPDATE public_share_links
                    SET status = 'REVOKED', revoked_at = UTC_TIMESTAMP(6),
                        revocation_reason_code = 'ORG_DELETED', updated_at = UTC_TIMESTAMP(6),
                        version = version + 1
                    WHERE workshop_id IN (%s) AND status <> 'REVOKED'
                    """.formatted(binaryPlaceholders(chunk.size())), chunk.toArray());
            jdbc.update("""
                    UPDATE platform_public_links
                    SET status = 'REVOKED', revoked_at = UTC_TIMESTAMP(6),
                        updated_at = UTC_TIMESTAMP(6), version = version + 1
                    WHERE job_id IN (SELECT id FROM platform_jobs WHERE workshop_id IN (%s))
                      AND status <> 'REVOKED'
                    """.formatted(placeholders(chunk.size())), chunk.toArray());
        }
    }

    private void revokeRefreshTokens(String orgHex, List<String> memberHexIds) {
        jdbc.update("""
                UPDATE refresh_tokens SET revoked_at = UTC_TIMESTAMP(6)
                WHERE revoked_at IS NULL AND organisation_id = UNHEX(?)
                """, orgHex);
        for (List<String> chunk : chunks(memberHexIds)) {
            jdbc.update("""
                    UPDATE refresh_tokens SET revoked_at = UTC_TIMESTAMP(6)
                    WHERE revoked_at IS NULL AND user_id IN (%s)
                    """.formatted(binaryPlaceholders(chunk.size())), chunk.toArray());
        }
    }

    /**
     * A member shared with another organisation keeps the account; one whose
     * only organisation is this one is anonymised and disabled.
     */
    private void anonymiseMember(String memberHex, String orgHex, LocalDateTime now) {
        Integer otherOrgs = jdbc.queryForObject("""
                SELECT
                  (SELECT COUNT(*) FROM organisation_memberships
                   WHERE user_id = UNHEX(?) AND organisation_id <> UNHEX(?) AND status = 'ACTIVE')
                + (SELECT COUNT(*) FROM workshop_memberships wm
                   JOIN workshops w ON w.id = wm.workshop_id
                   WHERE wm.user_id = UNHEX(?) AND (w.organisation_id IS NULL
                         OR w.organisation_id <> UNHEX(?)) AND wm.status = 'ACTIVE')
                """, Integer.class, memberHex, orgHex, memberHex, orgHex);
        if (otherOrgs != null && otherOrgs > 0) {
            return;
        }
        String email = "deleted-" + dashed(memberHex) + "@deleted.invalid";
        jdbc.update("""
                UPDATE users
                SET email = ?, email_normalized = ?, display_name = 'Deleted user',
                    status = 'DISABLED', totp_enabled = FALSE, totp_secret_enc = NULL,
                    totp_last_step = NULL, locked_until = NULL, failed_login_count = 0,
                    password_hash = ?, updated_at = ?, version = version + 1
                WHERE id = UNHEX(?)
                """, email, email, "deleted-" + UUID.randomUUID(), now, memberHex);
    }

    private List<String> memberIds(String orgHex, List<String> branchIds) {
        List<String> ids = new ArrayList<>(jdbc.queryForList("""
                SELECT DISTINCT HEX(user_id) FROM organisation_memberships
                WHERE organisation_id = UNHEX(?)
                """, String.class, orgHex));
        for (List<String> chunk : chunks(branchIds)) {
            ids.addAll(jdbc.queryForList("""
                    SELECT DISTINCT HEX(user_id) FROM workshop_memberships
                    WHERE workshop_id IN (%s)
                    """.formatted(binaryPlaceholders(chunk.size())), String.class, chunk.toArray()));
        }
        return ids.stream().distinct().toList();
    }

    private Map<String, Object> organisation(String orgHex) {
        return jdbc.queryForMap("""
                SELECT HEX(id) AS id, slug, status, retention_hold, deleted_at
                FROM organisations WHERE id = UNHEX(?)
                """, orgHex);
    }

    private Map<String, Object> requestRow(String orgHex, UUID requestId) {
        try {
            return jdbc.queryForMap("""
                    SELECT HEX(id) AS id, status, reason, created_at, confirmed_at
                    FROM org_data_delete_requests
                    WHERE id = UNHEX(?) AND organisation_id = UNHEX(?)
                    """, hex(requestId), orgHex);
        } catch (org.springframework.dao.EmptyResultDataAccessException exception) {
            throw ApiException.notFound();
        }
    }

    private DeleteRequestDto row(String orgHex, UUID requestId) {
        Map<String, Object> row = requestRow(orgHex, requestId);
        return new DeleteRequestDto(dashed((String) row.get("id")),
                dashed(orgHex), (String) row.get("status"), (String) row.get("reason"),
                time(row.get("created_at")), time(row.get("confirmed_at")));
    }

    private void requireOwner(CurrentUser actor) {
        if (!"ORG_OWNER".equals(actor.effectiveOrgRole())) {
            throw ApiException.forbidden();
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

    private static String placeholders(int count) {
        return placeholders(count, "?");
    }

    /** Placeholders for BINARY(16) columns fed dashed UUID strings. */
    private static String binaryPlaceholders(int count) {
        return placeholders(count, "UNHEX(REPLACE(?, '-', ''))");
    }

    private static String placeholders(int count, String placeholder) {
        return String.join(",", Collections.nCopies(count, placeholder));
    }

    private static List<List<String>> chunks(List<String> ids) {
        if (ids.isEmpty()) {
            return List.of();
        }
        List<List<String>> chunks = new ArrayList<>();
        for (int from = 0; from < ids.size(); from += 500) {
            chunks.add(ids.subList(from, Math.min(ids.size(), from + 500)));
        }
        return chunks;
    }

    private static String time(Object value) {
        return value instanceof LocalDateTime dateTime ? InstantTimes.formatUtc(dateTime) : null;
    }

    private static String trim(String value, int max) {
        if (value == null) {
            return null;
        }
        return value.length() <= max ? value : value.substring(0, max);
    }
}
