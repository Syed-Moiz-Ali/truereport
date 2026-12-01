package com.truereport.jobs;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.jdbc.JdbcTime;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.uuid.UuidBinaryConverter;
import com.truereport.shared.uuid.UuidV7;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

/**
 * Clean workshop job store. Reads and writes only platform_* job tables and the
 * published Platform Admin configuration (templates, scoring, document types).
 */
@Repository
public class PlatformJobStore {

    private final JdbcTemplate jdbc;
    private final PiiCipher pii;
    private final ObjectMapper objectMapper;

    public PlatformJobStore(JdbcTemplate jdbc, PiiCipher pii, ObjectMapper objectMapper) {
        this.jdbc = jdbc;
        this.pii = pii;
        this.objectMapper = objectMapper;
    }

    // --------------------------------------------------------------- records

    public record JobRow(
            String id, String workshopId, String reference, String status, String reviewStatus,
            String publicationStatus, String templateVersionId, String assignedTechnicianId,
            String customerName, String customerPhone, String customerEmail,
            String vehicleVin, String vehicleMake, String vehicleModel, Integer vehicleYear,
            String vehiclePlate, Integer odometerValue, String odometerUnit,
            String transmission, String fuelType, String preferredLanguage,
            LocalDateTime scheduledAt, LocalDateTime startedAt, LocalDateTime completedAt,
            LocalDateTime approvedAt, LocalDateTime publishedAt, LocalDateTime cancelledAt,
            String approvedBy, String cancelledBy, String cancelReason,
            Integer score, String gradeCode, boolean safetyCapApplied, String safetyCapReason,
            boolean consentGranted, boolean signaturePresent, String createdBy,
            LocalDateTime createdAt, LocalDateTime updatedAt, int version) {
    }

    public record TemplateVersionRow(
            String versionId, String templateId, String code, String nameEn, String nameAr,
            int versionNo, String status) {
    }

    public record TemplateItemRow(
            String itemVersionId, String stableCode, String labelEn, String labelAr,
            String categoryId, String categoryNameEn, String categoryNameAr,
            boolean safetyCritical, String measurementUnit, int sortOrder) {
    }

    public record ResultRow(
            String id, String jobId, String itemVersionId, String resultCode, Integer score,
            int evidencePhotoCount, int evidenceVideoCount, boolean signaturePresent,
            LocalDateTime completedAt, String issueValuesJson) {
    }

    public record AssignmentRow(
            String id, String jobId, String technicianId, String technicianName,
            String assignedBy, LocalDateTime assignedAt, LocalDateTime unassignedAt,
            String reason) {
    }

    public record ReportItemRow(
            String itemCode, String itemVersionId, String resultCode, String severityCode,
            String notesEn, String notesAr, String reasonCode, Integer score,
            String labelEn, String labelAr, String instructionEn, String instructionAr,
            String standardSpecEn, String categoryId, String categoryEn, String categoryAr,
            int sortOrder) {
    }

    public record EvidenceRuleRow(int minPhotos, int minVideos, String requiredEvidenceType) {
    }

    public record ScoringRuleRow(
            String id, String code, boolean hardFailCapEnabled, String hardFailCapGrade) {
    }

    public record GradeBoundaryRow(
            String gradeCode, int minScore, int maxScore, String labelEn, String labelAr,
            int sortOrder) {
    }

    public record ReportVersionRow(
            String id, String jobId, int versionNo, String snapshotJson, String snapshotHash,
            LocalDateTime createdAt) {
    }

    public record LinkRow(
            String id, String jobId, String reportVersionId, String tokenHash,
            String tokenEncrypted, String status, boolean pdfDownloadEnabled,
            LocalDateTime activatedAt, LocalDateTime revokedAt, String revocationReason) {
    }

    public record DocumentRow(
            String id, String reportVersionId, String documentTypeCode, String nameEn,
            String nameAr, String language, String storageKey, String mime, Long bytes,
            String status, LocalDateTime generatedAt, String error) {
    }

    public record NotificationRow(
            String id, String workshopId, String userId, String type, String payloadJson,
            LocalDateTime readAt, LocalDateTime createdAt) {
    }

    public record DocumentTypeRow(String code, String nameEn, String nameAr, int sortOrder) {
    }

    public record DailyCountRow(java.time.LocalDate date, long count) {
    }

    public record TurnaroundRow(LocalDateTime startedAt, LocalDateTime completedAt) {
    }

    public record QualityRow(Double averageScore, int scoredJobs) {
    }

    public record AssignedCountRow(String technicianId, long count) {
    }

    public record CustomerJobRow(String customerName, LocalDateTime createdAt) {
    }

    public record ReportCountsRow(
            long versions, long published, long documents, long readyDocuments,
            long failedDocuments, long exportBytes, long activeLinks, long revokedLinks) {
    }

    public record ActivityRow(
            String jobId, String reference, String fromStatus, String toStatus, String actorId,
            LocalDateTime occurredAt) {
    }

    // --------------------------------------------------------------- jobs

    public Optional<JobRow> findJob(String workshopId, String jobId) {
        return jdbc.query("""
                SELECT * FROM platform_jobs WHERE id = ? AND workshop_id = ?
                """, JOB_MAPPER, jobId, workshopId).stream().findFirst();
    }

    public Optional<JobRow> findJobById(String jobId) {
        return jdbc.query("SELECT * FROM platform_jobs WHERE id = ?",
                JOB_MAPPER, jobId).stream().findFirst();
    }

    public List<JobRow> listJobs(String workshopId, String status, String search,
                                 LocalDateTime from, LocalDateTime to, int offset, int limit) {
        StringBuilder sql = new StringBuilder("SELECT * FROM platform_jobs WHERE workshop_id = ?");
        List<Object> args = new ArrayList<>();
        args.add(workshopId);
        if (status != null && !status.isBlank()) {
            sql.append(" AND status = ?");
            args.add(status);
        }
        if (search != null && !search.isBlank()) {
            sql.append("""
                     AND (LOWER(reference) LIKE ? OR LOWER(vehicle_make) LIKE ?
                          OR LOWER(vehicle_model) LIKE ? OR LOWER(vehicle_vin) LIKE ?
                          OR LOWER(vehicle_plate) LIKE ?)
                    """);
            String pattern = "%" + search.trim().toLowerCase() + "%";
            for (int i = 0; i < 5; i++) {
                args.add(pattern);
            }
        }
        if (from != null) {
            sql.append(" AND created_at >= ?");
            args.add(from);
        }
        if (to != null) {
            sql.append(" AND created_at <= ?");
            args.add(to);
        }
        sql.append(" ORDER BY created_at DESC, id DESC LIMIT ? OFFSET ?");
        args.add(limit);
        args.add(offset);
        return jdbc.query(sql.toString(), JOB_MAPPER, args.toArray());
    }

    public long countJobs(String workshopId, String status, String search,
                          LocalDateTime from, LocalDateTime to) {
        StringBuilder sql = new StringBuilder("SELECT COUNT(*) FROM platform_jobs WHERE workshop_id = ?");
        List<Object> args = new ArrayList<>();
        args.add(workshopId);
        if (status != null && !status.isBlank()) {
            sql.append(" AND status = ?");
            args.add(status);
        }
        if (search != null && !search.isBlank()) {
            sql.append("""
                     AND (LOWER(reference) LIKE ? OR LOWER(vehicle_make) LIKE ?
                          OR LOWER(vehicle_model) LIKE ? OR LOWER(vehicle_vin) LIKE ?
                          OR LOWER(vehicle_plate) LIKE ?)
                    """);
            String pattern = "%" + search.trim().toLowerCase() + "%";
            for (int i = 0; i < 5; i++) {
                args.add(pattern);
            }
        }
        if (from != null) {
            sql.append(" AND created_at >= ?");
            args.add(from);
        }
        if (to != null) {
            sql.append(" AND created_at <= ?");
            args.add(to);
        }
        Long count = jdbc.queryForObject(sql.toString(), Long.class, args.toArray());
        return count == null ? 0 : count;
    }

    public List<String> statuses(String workshopId) {
        return jdbc.queryForList(
                "SELECT status FROM platform_jobs WHERE workshop_id = ?", String.class, workshopId);
    }

    // ------------------------------------------------------------ dashboard

    public List<DailyCountRow> createdPerDay(String workshopId, LocalDateTime from) {
        return jdbc.query("""
                SELECT CAST(created_at AS DATE) AS day, COUNT(*) AS c
                FROM platform_jobs WHERE workshop_id = ? AND created_at >= ?
                GROUP BY CAST(created_at AS DATE)
                """, (rs, i) -> new DailyCountRow(rs.getDate("day").toLocalDate(), rs.getLong("c")),
                workshopId, from);
    }

    public List<DailyCountRow> publishedPerDay(String workshopId, LocalDateTime from) {
        return jdbc.query("""
                SELECT CAST(published_at AS DATE) AS day, COUNT(*) AS c
                FROM platform_jobs
                WHERE workshop_id = ? AND published_at IS NOT NULL AND published_at >= ?
                GROUP BY CAST(published_at AS DATE)
                """, (rs, i) -> new DailyCountRow(rs.getDate("day").toLocalDate(), rs.getLong("c")),
                workshopId, from);
    }

    public List<TurnaroundRow> completedJobs(String workshopId, LocalDateTime from) {
        return jdbc.query("""
                SELECT started_at, completed_at FROM platform_jobs
                WHERE workshop_id = ? AND started_at IS NOT NULL AND completed_at IS NOT NULL
                  AND completed_at >= ?
                """, (rs, i) -> new TurnaroundRow(
                dateTime(rs, "started_at"), dateTime(rs, "completed_at")), workshopId, from);
    }

    public QualityRow quality(String workshopId, LocalDateTime from) {
        QualityRow row = jdbc.queryForObject("""
                SELECT AVG(score) AS avg_score, COUNT(score) AS scored
                FROM platform_jobs
                WHERE workshop_id = ? AND score IS NOT NULL AND published_at >= ?
                """, (rs, i) -> {
            Object average = rs.getObject("avg_score");
            return new QualityRow(average == null ? null : rs.getDouble("avg_score"),
                    rs.getInt("scored"));
        }, workshopId, from);
        return row == null ? new QualityRow(null, 0) : row;
    }

    public List<AssignedCountRow> openJobsByTechnician(String workshopId) {
        return jdbc.query("""
                SELECT assigned_technician_id AS tech, COUNT(*) AS c
                FROM platform_jobs
                WHERE workshop_id = ? AND assigned_technician_id IS NOT NULL
                  AND status IN ('ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW', 'APPROVED')
                GROUP BY assigned_technician_id
                """, (rs, i) -> new AssignedCountRow(rs.getString("tech"), rs.getLong("c")),
                workshopId);
    }

    public List<AssignedCountRow> completedByTechnician(String workshopId, LocalDateTime from) {
        return jdbc.query("""
                SELECT assigned_technician_id AS tech, COUNT(*) AS c
                FROM platform_jobs
                WHERE workshop_id = ? AND assigned_technician_id IS NOT NULL
                  AND published_at IS NOT NULL AND published_at >= ?
                GROUP BY assigned_technician_id
                """, (rs, i) -> new AssignedCountRow(rs.getString("tech"), rs.getLong("c")),
                workshopId, from);
    }

    public List<CustomerJobRow> customerJobs(String workshopId, LocalDateTime from) {
        return jdbc.query("""
                SELECT customer_name, created_at FROM platform_jobs
                WHERE workshop_id = ? AND created_at >= ?
                """, (rs, i) -> new CustomerJobRow(
                decrypt(rs.getString("customer_name")), dateTime(rs, "created_at")),
                workshopId, from);
    }

    public ReportCountsRow reportCounts(String workshopId, LocalDateTime from) {
        long versions = nz(jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_report_versions v
                JOIN platform_jobs j ON j.id = v.job_id
                WHERE j.workshop_id = ? AND v.created_at >= ?
                """, Long.class, workshopId, from));
        long published = nz(jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_jobs
                WHERE workshop_id = ? AND published_at IS NOT NULL AND published_at >= ?
                """, Long.class, workshopId, from));
        ReportCountsRow documents = jdbc.queryForObject("""
                SELECT COUNT(*) AS total,
                       COALESCE(SUM(CASE WHEN d.status = 'READY' THEN 1 ELSE 0 END), 0) AS ready,
                       COALESCE(SUM(CASE WHEN d.status = 'FAILED' THEN 1 ELSE 0 END), 0) AS failed,
                       COALESCE(SUM(CASE WHEN d.status = 'READY' THEN d.bytes ELSE 0 END), 0) AS bytes
                FROM platform_report_documents d
                JOIN platform_report_versions v ON v.id = d.report_version_id
                JOIN platform_jobs j ON j.id = v.job_id
                WHERE j.workshop_id = ? AND d.created_at >= ?
                """, (rs, i) -> new ReportCountsRow(0, 0, rs.getLong("total"),
                rs.getLong("ready"), rs.getLong("failed"), rs.getLong("bytes"), 0, 0),
                workshopId, from);
        ReportCountsRow links = jdbc.queryForObject("""
                SELECT COALESCE(SUM(CASE WHEN l.status = 'ACTIVE' THEN 1 ELSE 0 END), 0) AS active,
                       COALESCE(SUM(CASE WHEN l.status = 'REVOKED' THEN 1 ELSE 0 END), 0) AS revoked
                FROM platform_public_links l
                JOIN platform_jobs j ON j.id = l.job_id
                WHERE j.workshop_id = ?
                """, (rs, i) -> new ReportCountsRow(0, 0, 0, 0, 0, 0,
                rs.getLong("active"), rs.getLong("revoked")), workshopId);
        long docs = documents == null ? 0 : documents.documents();
        long ready = documents == null ? 0 : documents.readyDocuments();
        long failed = documents == null ? 0 : documents.failedDocuments();
        long bytes = documents == null ? 0 : documents.exportBytes();
        long active = links == null ? 0 : links.activeLinks();
        long revoked = links == null ? 0 : links.revokedLinks();
        return new ReportCountsRow(versions, published, docs, ready, failed, bytes, active, revoked);
    }

    public List<ActivityRow> recentActivity(String workshopId, int limit) {
        int safeLimit = Math.min(20, Math.max(1, limit));
        return jdbc.query("""
                SELECT h.from_status, h.to_status, h.actor_id, h.occurred_at, j.id, j.reference
                FROM platform_job_status_history h
                JOIN platform_jobs j ON j.id = h.job_id
                WHERE j.workshop_id = ?
                ORDER BY h.occurred_at DESC, h.id DESC
                LIMIT %d
                """.formatted(safeLimit), (rs, i) -> new ActivityRow(
                rs.getString("id"), rs.getString("reference"), rs.getString("from_status"),
                rs.getString("to_status"), rs.getString("actor_id"),
                dateTime(rs, "occurred_at")), workshopId);
    }

    private long nz(Long value) {
        return value == null ? 0 : value;
    }

    public boolean referenceExists(String workshopId, String reference) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_jobs WHERE workshop_id = ? AND reference = ?
                """, Integer.class, workshopId, reference);
        return count != null && count > 0;
    }

    /**
     * D2: VINs may repeat across jobs over time, so this never blocks creation.
     * Callers surface a {@code DUPLICATE_VIN} warning when the count is positive.
     *
     * <p> VINs are stored with randomized AES-GCM encryption, so the match
     * cannot run in SQL; candidates are decrypted and compared in memory.
     * Workshop job lists are small and creation is infrequent, which keeps
     * this scan negligible.
     */
    public long countOtherJobsWithVin(String workshopId, String vin, String excludeJobId) {
        List<String> encrypted = jdbc.query("""
                SELECT vehicle_vin FROM platform_jobs
                WHERE workshop_id = ? AND vehicle_vin IS NOT NULL AND id <> ?
                """, (rs, row) -> rs.getString("vehicle_vin"), workshopId, excludeJobId);
        String wanted = vin == null ? "" : vin.trim().toUpperCase(Locale.ROOT);
        long matches = 0;
        for (String stored : encrypted) {
            String plain;
            try {
                plain = pii.decrypt(stored);
            } catch (RuntimeException ignored) {
                continue;
            }
            if (plain != null && plain.trim().toUpperCase(Locale.ROOT).equals(wanted)) {
                matches++;
            }
        }
        return matches;
    }

    public String insertJob(JobRow job) {
        String id = job.id() == null ? UuidV7.generate().toString() : job.id();
        jdbc.update("""
                INSERT INTO platform_jobs
                    (id, workshop_id, reference, status, review_status, publication_status,
                     template_version_id, assigned_technician_id, customer_name, customer_phone,
                     customer_email, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                     vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                     preferred_language, scheduled_at, consent_granted, signature_present,
                     created_by, created_at, updated_at, version)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)
                """, id, job.workshopId(), job.reference(), job.status(), job.reviewStatus(),
                job.publicationStatus(), job.templateVersionId(), job.assignedTechnicianId(),
                pii.encrypt(job.customerName()), pii.encrypt(job.customerPhone()),
                encryptNullable(job.customerEmail()), pii.encrypt(job.vehicleVin()),
                job.vehicleMake(), job.vehicleModel(), job.vehicleYear(),
                pii.encrypt(job.vehiclePlate()), job.odometerValue(), job.odometerUnit(),
                job.transmission(), job.fuelType(), job.preferredLanguage(),
                job.scheduledAt(), job.consentGranted(), job.signaturePresent(),
                job.createdBy(), now(), now());
        return id;
    }

    public int updateCustomerVehicle(JobRow current, String customerName, String customerPhone,
                                     String customerEmail, String vehicleVin, String vehicleMake,
                                     String vehicleModel, Integer vehicleYear, String vehiclePlate,
                                     Integer odometerValue, String odometerUnit,
                                     String transmission, String fuelType,
                                     String preferredLanguage, int expectedVersion) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET customer_name = ?, customer_phone = ?, customer_email = ?, vehicle_vin = ?,
                    vehicle_make = ?, vehicle_model = ?, vehicle_year = ?, vehicle_plate = ?,
                    odometer_value = ?, odometer_unit = ?, transmission = ?, fuel_type = ?,
                    preferred_language = ?, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, pii.encrypt(customerName), pii.encrypt(customerPhone),
                encryptNullable(customerEmail), pii.encrypt(vehicleVin), vehicleMake,
                vehicleModel, vehicleYear, pii.encrypt(vehiclePlate), odometerValue,
                odometerUnit, transmission, fuelType, preferredLanguage, now(),
                current.id(), expectedVersion);
    }

    public int assign(String jobId, int expectedVersion, String technicianId, String status) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET assigned_technician_id = ?, status = ?, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, technicianId, status, now(), jobId, expectedVersion);
    }

    public int unassign(String jobId, int expectedVersion) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET assigned_technician_id = NULL, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, now(), jobId, expectedVersion);
    }

    public int cancel(String jobId, int expectedVersion, String actorId, String reason) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET status = 'CANCELLED', cancelled_at = ?, cancelled_by = ?, cancel_reason = ?,
                    updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, now(), actorId, reason, now(), jobId, expectedVersion);
    }

    public int approve(String jobId, int expectedVersion, String actorId, int score,
                       String gradeCode, boolean safetyCapApplied, String safetyCapReason) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET status = 'APPROVED', review_status = 'APPROVED', approved_at = ?,
                    approved_by = ?, completed_at = COALESCE(completed_at, ?), score = ?,
                    grade_code = ?, safety_cap_applied = ?, safety_cap_reason = ?,
                    updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, now(), actorId, now(), score, gradeCode, safetyCapApplied,
                safetyCapReason, now(), jobId, expectedVersion);
    }

    public int reject(String jobId, int expectedVersion, String actorId) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET status = 'REJECTED', review_status = 'REJECTED', approved_at = ?,
                    approved_by = ?, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, now(), actorId, now(), jobId, expectedVersion);
    }

    public int publish(String jobId, int expectedVersion) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET status = 'PUBLISHED', publication_status = 'PUBLISHED', published_at = ?,
                    updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, now(), now(), jobId, expectedVersion);
    }

    public int updatePublication(String jobId, int expectedVersion, String publicationStatus,
                                 String status) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET publication_status = ?, status = ?, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, publicationStatus, status, now(), jobId, expectedVersion);
    }

    public int updateScorePreview(String jobId, int expectedVersion, int score, String grade,
                                  boolean capApplied, String capReason) {
        return jdbc.update("""
                UPDATE platform_jobs
                SET score = ?, grade_code = ?, safety_cap_applied = ?, safety_cap_reason = ?,
                    updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, score, grade, capApplied, capReason, now(), jobId, expectedVersion);
    }

    public int setConsent(String jobId, int expectedVersion, boolean consent) {
        return jdbc.update("""
                UPDATE platform_jobs SET consent_granted = ?, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """, consent, now(), jobId, expectedVersion);
    }

    // ---------------------------------------------------------- assignments

    public void insertAssignment(String jobId, String technicianId, String assignedBy,
                                 String reason) {
        jdbc.update("""
                INSERT INTO platform_job_assignments
                    (id, job_id, technician_id, assigned_by, assigned_at, reason)
                VALUES (?, ?, ?, ?, ?, ?)
                """, UuidV7.generate().toString(), jobId, technicianId, assignedBy, now(), reason);
    }

    public void closeAssignments(String jobId, String reason) {
        jdbc.update("""
                UPDATE platform_job_assignments
                SET unassigned_at = ?, reason = COALESCE(?, reason)
                WHERE job_id = ? AND unassigned_at IS NULL
                """, now(), reason, jobId);
    }

    public List<AssignmentRow> assignments(String jobId) {
        return jdbc.query("""
                SELECT a.id, a.job_id, a.technician_id, a.assigned_by, a.assigned_at,
                       a.unassigned_at, a.reason
                FROM platform_job_assignments a
                WHERE a.job_id = ?
                ORDER BY a.assigned_at DESC, a.id
                """, (rs, i) -> new AssignmentRow(
                rs.getString("id"), rs.getString("job_id"), rs.getString("technician_id"),
                null, rs.getString("assigned_by"),
                dateTime(rs, "assigned_at"), dateTime(rs, "unassigned_at"),
                rs.getString("reason")), jobId);
    }

    // ------------------------------------------------------------- history

    public void insertApproval(String jobId, String actorId, String decision, String reason) {
        jdbc.update("""
                INSERT INTO platform_job_approvals
                    (id, job_id, approved_by, approved_at, decision, reason)
                VALUES (?, ?, ?, ?, ?, ?)
                """, UuidV7.generate().toString(), jobId, actorId, now(), decision, reason);
    }

    public void insertHistory(String jobId, String fromStatus, String toStatus, String actorId,
                              String reason) {
        jdbc.update("""
                INSERT INTO platform_job_status_history
                    (id, job_id, from_status, to_status, actor_id, occurred_at, reason)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """, UuidV7.generate().toString(), jobId, fromStatus, toStatus, actorId, now(),
                reason);
    }

    // -------------------------------------------------------------- results

    public List<ResultRow> results(String jobId) {
        return jdbc.query("""
                SELECT * FROM platform_job_results WHERE job_id = ? ORDER BY created_at, id
                """, (rs, i) -> new ResultRow(
                rs.getString("id"), rs.getString("job_id"), rs.getString("item_version_id"),
                rs.getString("result_code"), nullableInt(rs, "score"),
                rs.getInt("evidence_photo_count"), rs.getInt("evidence_video_count"),
                rs.getBoolean("signature_present"), dateTime(rs, "completed_at"),
                rs.getString("issue_values_json")), jobId);
    }

    public void insertResult(String jobId, String itemVersionId, String resultCode, Integer score,
                             int photos, int videos, boolean signaturePresent,
                             String issueValuesJson) {
        jdbc.update("""
                INSERT INTO platform_job_results
                    (id, job_id, item_version_id, result_code, score, evidence_photo_count,
                     evidence_video_count, signature_present, completed_at, issue_values_json,
                     created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, UuidV7.generate().toString(), jobId, itemVersionId, resultCode, score,
                photos, videos, signaturePresent, now(), issueValuesJson, now(), now());
    }

    /** Everything the public report needs from the pinned checklist + assessment. */
    public List<ReportItemRow> reportItems(String jobId) {
        return jdbc.query("""
                SELECT a.item_code, a.item_version_id, a.result_code, a.severity_code,
                       a.notes_en, a.notes_ar, a.reason_code, a.score,
                       v.label AS label_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'ITEM' AND pt.entity_id = v.id
                          AND pt.field_name = 'label' AND pt.lang = 'ar') AS label_ar,
                       v.instruction AS instruction_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'ITEM' AND pt.entity_id = v.id
                          AND pt.field_name = 'instruction' AND pt.lang = 'ar') AS instruction_ar,
                       v.standard_spec AS standard_spec_en,
                       c.id AS category_id,
                       c.name AS category_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'CATEGORY' AND pt.entity_id = c.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS category_ar,
                       c.sort_order AS category_sort, i.sort_order AS item_sort
                FROM platform_assessments a
                JOIN platform_item_versions v ON v.id = a.item_version_id
                JOIN platform_items i ON i.id = v.item_id
                JOIN platform_categories c ON c.id = i.category_id
                WHERE a.job_id = ?
                ORDER BY c.sort_order, i.sort_order, a.item_code
                """, (rs, i) -> new ReportItemRow(
                rs.getString("item_code"), rs.getString("item_version_id"),
                rs.getString("result_code"), rs.getString("severity_code"),
                rs.getString("notes_en"), rs.getString("notes_ar"),
                rs.getString("reason_code"), nullableInt(rs, "score"),
                rs.getString("label_en"), rs.getString("label_ar"),
                rs.getString("instruction_en"), rs.getString("instruction_ar"),
                rs.getString("standard_spec_en"), rs.getString("category_id"),
                rs.getString("category_en"), rs.getString("category_ar"),
                rs.getInt("category_sort")), jobId);
    }

    public record MeasurementRow(
            String fieldCode, String valueIndex, java.math.BigDecimal numericValue,
            String unitCode, String resultCode, Integer score) {
    }

    public List<MeasurementRow> reportMeasurements(String jobId, String itemCode) {
        return jdbc.query("""
                SELECT m.field_code, m.value_index, m.numeric_value, m.unit_code,
                       m.derived_result_code, m.derived_score
                FROM platform_assessment_measurements m
                JOIN platform_assessments a ON a.id = m.assessment_id
                WHERE a.job_id = ? AND a.item_code = ?
                ORDER BY m.field_code, m.value_index
                """, (rs, i) -> new MeasurementRow(
                rs.getString("field_code"), rs.getString("value_index"),
                rs.getBigDecimal("numeric_value"), rs.getString("unit_code"),
                rs.getString("derived_result_code"), nullableInt(rs, "derived_score")),
                jobId, itemCode);
    }

    public List<String> reportEvidenceIds(String jobId, String itemCode) {
        return jdbc.query("""
                SELECT id FROM platform_evidence_assets
                WHERE job_id = ? AND item_code = ? AND status IN ('UPLOADED', 'VERIFIED')
                  AND deleted_at IS NULL
                ORDER BY captured_at, id
                """, (rs, i) -> rs.getString("id"), jobId, itemCode);
    }

    public Optional<EvidenceRuleRow> evidenceRule(String templateVersionId, String itemVersionId,
                                                  String resultCode, String workshopId) {
        Optional<EvidenceRuleRow> platform = jdbc.query("""
                SELECT min_photos, min_videos, required_evidence_type
                FROM platform_evidence_rules
                WHERE item_version_id = ? AND result_code = ?
                """, (rs, i) -> new EvidenceRuleRow(
                rs.getInt("min_photos"), rs.getInt("min_videos"),
                rs.getString("required_evidence_type")), itemVersionId, resultCode)
                .stream().findFirst();
        if (templateVersionId == null || templateVersionId.isBlank()
                || workshopId == null || workshopId.isBlank()) {
            return platform;
        }
        String rulesJson = jdbc.query("""
                SELECT effective_rules_json FROM template_items
                WHERE template_version_id = ? AND workshop_id = ?
                  AND master_item_version_id = ?
                """, (rs, i) -> rs.getString("effective_rules_json"),
                bytes(templateVersionId), bytes(workshopId), bytes(itemVersionId))
                .stream().findFirst().orElse(null);
        if (rulesJson == null) {
            return platform;
        }
        JsonNode rules = parse(rulesJson);
        int minPhotos = platform.map(EvidenceRuleRow::minPhotos).orElse(0);
        int minVideos = platform.map(EvidenceRuleRow::minVideos).orElse(0);
        String requiredType = platform.map(EvidenceRuleRow::requiredEvidenceType).orElse(null);
        if (rules.has("minPhotos")) {
            minPhotos = Math.max(minPhotos, rules.path("minPhotos").asInt(0));
        }
        String evidenceRequirement = text(rules, "evidenceRequirement", "");
        if (Set.of("PHOTO", "VIDEO", "DOCUMENT").contains(evidenceRequirement)) {
            requiredType = evidenceRequirement;
        }
        if (minPhotos == 0 && minVideos == 0 && requiredType == null) {
            return Optional.empty();
        }
        return Optional.of(new EvidenceRuleRow(minPhotos, minVideos, requiredType));
    }

    // -------------------------------------------------------------- templates

    public List<TemplateVersionRow> availableTemplates(String workshopId) {
        List<TemplateVersionRow> rows = new ArrayList<>(jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.code,
                       t.name AS name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'TEMPLATE' AND pt.entity_id = t.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS name_ar,
                       v.version_no, v.status
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE v.status = 'PUBLISHED' AND t.status = 'ACTIVE'
                  AND (t.current_published_version_id IS NULL
                       OR t.current_published_version_id = v.id)
                ORDER BY t.code, v.version_no DESC
                """, TEMPLATE_VERSION_MAPPER));
        if (workshopId != null && !workshopId.isBlank()) {
            byte[] id = bytes(workshopId);
            if (id == null) {
                return rows;
            }
            rows.addAll(jdbc.query("""
                    SELECT v.id AS version_id, v.template_id, NULL AS code,
                           t.name AS name_en, NULL AS name_ar, v.version_no, v.status
                    FROM template_versions v
                    JOIN workshop_templates t ON t.id = v.template_id
                    WHERE v.workshop_id = ? AND t.workshop_id = ?
                      AND v.status = 'PUBLISHED' AND t.status <> 'RETIRED'
                      AND (t.current_published_version_id IS NULL
                           OR t.current_published_version_id = v.id)
                    ORDER BY t.name, v.version_no DESC
                    """, WORKSHOP_TEMPLATE_VERSION_MAPPER, id, id));
        }
        return rows;
    }

    public Optional<TemplateVersionRow> templateVersion(String versionId, String workshopId) {
        Optional<TemplateVersionRow> platform = jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.code,
                       t.name AS name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'TEMPLATE' AND pt.entity_id = t.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS name_ar,
                       v.version_no, v.status
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE v.id = ?
                """, TEMPLATE_VERSION_MAPPER, versionId).stream().findFirst();
        if (platform.isPresent()) {
            return platform;
        }
        if (workshopId == null || workshopId.isBlank()) {
            return Optional.empty();
        }
        UUID version = uuid(versionId);
        UUID workshop = uuid(workshopId);
        if (version == null || workshop == null) {
            return Optional.empty();
        }
        return jdbc.query("""
                SELECT v.id AS version_id, v.template_id, NULL AS code,
                       t.name AS name_en, NULL AS name_ar, v.version_no, v.status
                FROM template_versions v
                JOIN workshop_templates t ON t.id = v.template_id
                WHERE v.id = ? AND v.workshop_id = ? AND t.workshop_id = ?
                  AND t.status <> 'RETIRED'
                """, WORKSHOP_TEMPLATE_VERSION_MAPPER,
                UuidBinaryConverter.toBytes(version), UuidBinaryConverter.toBytes(workshop),
                UuidBinaryConverter.toBytes(workshop))
                .stream().findFirst();
    }

    public int templateItemCount(String versionId, String workshopId) {
        byte[] workshop = bytes(workshopId);
        byte[] version = bytes(versionId);
        if (workshop != null && version != null) {
            Integer workshopCount = jdbc.queryForObject("""
                    SELECT COUNT(*) FROM template_items
                    WHERE template_version_id = ? AND workshop_id = ? AND included = TRUE
                    """, Integer.class, version, workshop);
            if (workshopCount != null && workshopCount > 0) {
                return workshopCount;
            }
        }
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_template_items
                WHERE template_version_id = ? AND included = TRUE
                """, Integer.class, versionId);
        return count == null ? 0 : count;
    }

    public List<TemplateItemRow> templateItems(String versionId, String workshopId) {
        byte[] workshop = bytes(workshopId);
        byte[] version = bytes(versionId);
        if (workshop != null && version != null) {
            List<WorkshopItemOrder> order = jdbc.query("""
                    SELECT master_item_version_id, sort_order, effective_rules_json
                    FROM template_items
                    WHERE template_version_id = ? AND workshop_id = ? AND included = TRUE
                    ORDER BY sort_order
                    """, (rs, i) -> new WorkshopItemOrder(
                    UuidBinaryConverter.fromBytes(rs.getBytes("master_item_version_id")).toString(),
                    rs.getInt("sort_order"), rs.getString("effective_rules_json")),
                    version, workshop);
            if (!order.isEmpty()) {
                List<TemplateItemRow> rows = new ArrayList<>();
                for (WorkshopItemOrder item : order) {
                    platformTemplateItem(item.itemVersionId(), item.sortOrder(),
                            item.rulesJson()).ifPresent(rows::add);
                }
                return rows;
            }
        }
        return jdbc.query("""
                SELECT ti.item_version_id, i.stable_code,
                       v.label AS label_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'ITEM' AND pt.entity_id = v.id
                          AND pt.field_name = 'label' AND pt.lang = 'ar') AS label_ar,
                       i.category_id,
                       c.name AS category_name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'CATEGORY' AND pt.entity_id = c.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS category_name_ar,
                       v.safety_critical, v.measurement_unit, ti.sort_order
                FROM platform_template_items ti
                JOIN platform_item_versions v ON v.id = ti.item_version_id
                JOIN platform_items i ON i.id = v.item_id
                JOIN platform_categories c ON c.id = i.category_id
                WHERE ti.template_version_id = ? AND ti.included = TRUE
                ORDER BY ti.sort_order, i.sort_order, i.stable_code
                """, (rs, i) -> templateItemRow(rs, rs.getString("item_version_id"),
                rs.getInt("sort_order"), null), versionId);
    }

    private Optional<TemplateItemRow> platformTemplateItem(String itemVersionId, int sortOrder,
                                                           String rulesJson) {
        return jdbc.query("""
                SELECT i.stable_code, v.label AS label_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'ITEM' AND pt.entity_id = v.id
                          AND pt.field_name = 'label' AND pt.lang = 'ar') AS label_ar,
                       i.category_id,
                       c.name AS category_name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'CATEGORY' AND pt.entity_id = c.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS category_name_ar,
                       v.safety_critical, v.measurement_unit
                FROM platform_item_versions v
                JOIN platform_items i ON i.id = v.item_id
                JOIN platform_categories c ON c.id = i.category_id
                WHERE v.id = ?
                """, (rs, i) -> templateItemRow(rs, itemVersionId, sortOrder, rulesJson),
                itemVersionId).stream().findFirst();
    }

    private record WorkshopItemOrder(String itemVersionId, int sortOrder, String rulesJson) {
    }

    private TemplateItemRow templateItemRow(java.sql.ResultSet rs, String itemVersionId,
                                            int sortOrder, String rulesJson)
            throws java.sql.SQLException {
        JsonNode rules = parse(rulesJson);
        String labelEn = text(rules, "labelEn", rs.getString("label_en"));
        String labelAr = text(rules, "labelAr", rs.getString("label_ar"));
        boolean safetyCritical = rules.has("safetyCritical")
                ? rules.path("safetyCritical").asBoolean(rs.getBoolean("safety_critical"))
                : rs.getBoolean("safety_critical");
        String measurementUnit = text(rules, "measurementUnit", rs.getString("measurement_unit"));
        return new TemplateItemRow(
                itemVersionId, rs.getString("stable_code"), labelEn, labelAr,
                rs.getString("category_id"), rs.getString("category_name_en"),
                rs.getString("category_name_ar"), safetyCritical, measurementUnit, sortOrder);
    }

    private JsonNode parse(String value) {
        try {
            return objectMapper.readTree(value == null || value.isBlank() ? "{}" : value);
        } catch (Exception exception) {
            return objectMapper.createObjectNode();
        }
    }

    private static UUID uuid(String value) {
        try {
            return UUID.fromString(value);
        } catch (RuntimeException exception) {
            return null;
        }
    }

    private static byte[] bytes(String value) {
        UUID id = uuid(value);
        return id == null ? null : UuidBinaryConverter.toBytes(id);
    }

    private static String text(JsonNode node, String field, String fallback) {
        JsonNode value = node.path(field);
        return value.isMissingNode() || value.isNull() || value.asText("").isBlank()
                ? fallback : value.asText();
    }

    public java.math.BigDecimal categoryWeight(String categoryId) {
        if (categoryId == null || categoryId.isBlank()) {
            return java.math.BigDecimal.ZERO;
        }
        return jdbc.query("SELECT weight_percentage FROM platform_categories WHERE id = ?",
                (rs, i) -> rs.getBigDecimal(1), categoryId).stream().findFirst()
                .orElse(java.math.BigDecimal.ZERO);
    }

    // --------------------------------------------------------------- scoring

    public Optional<ScoringRuleRow> activeScoringRule() {
        return jdbc.query("""
                SELECT id, code, hard_fail_cap_enabled, hard_fail_cap_grade
                FROM platform_scoring_rules WHERE active = TRUE
                ORDER BY created_at, id
                """, (rs, i) -> new ScoringRuleRow(
                rs.getString("id"), rs.getString("code"), rs.getBoolean("hard_fail_cap_enabled"),
                rs.getString("hard_fail_cap_grade"))).stream().findFirst();
    }

    public List<GradeBoundaryRow> gradeBoundaries(String ruleId) {
        return jdbc.query("""
                SELECT g.grade_code, g.min_score, g.max_score,
                       g.label AS label_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'GRADE_BOUNDARY' AND pt.entity_id = g.id
                          AND pt.field_name = 'label' AND pt.lang = 'ar') AS label_ar,
                       g.sort_order
                FROM platform_grade_boundaries g WHERE g.scoring_rule_id = ?
                ORDER BY g.sort_order, g.min_score
                """, (rs, i) -> new GradeBoundaryRow(
                rs.getString("grade_code"), rs.getInt("min_score"), rs.getInt("max_score"),
                rs.getString("label_en"), rs.getString("label_ar"), rs.getInt("sort_order")),
                ruleId);
    }

    // ------------------------------------------------------- report versions

    public String insertReportVersion(String jobId, int versionNo, String snapshotJson,
                                      String snapshotHash, String createdBy) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_report_versions
                    (id, job_id, version_no, snapshot_json, snapshot_hash, created_by, created_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """, id, jobId, versionNo, snapshotJson, snapshotHash, createdBy, now());
        return id;
    }

    public int nextReportVersionNo(String jobId) {
        Integer value = jdbc.queryForObject("""
                SELECT COALESCE(MAX(version_no), 0) FROM platform_report_versions WHERE job_id = ?
                """, Integer.class, jobId);
        return (value == null ? 0 : value) + 1;
    }

    public Optional<ReportVersionRow> latestReportVersion(String jobId) {
        return jdbc.query("""
                SELECT * FROM platform_report_versions WHERE job_id = ?
                ORDER BY version_no DESC
                """, (rs, i) -> reportVersion(rs), jobId).stream().findFirst();
    }

    public Optional<ReportVersionRow> findReportVersion(String reportVersionId) {
        return jdbc.query("SELECT * FROM platform_report_versions WHERE id = ?",
                (rs, i) -> reportVersion(rs), reportVersionId).stream().findFirst();
    }

    private static ReportVersionRow reportVersion(java.sql.ResultSet rs)
            throws java.sql.SQLException {
        return new ReportVersionRow(
                rs.getString("id"), rs.getString("job_id"), rs.getInt("version_no"),
                rs.getString("snapshot_json"), rs.getString("snapshot_hash"),
                dateTime(rs, "created_at"));
    }

    // ---------------------------------------------------------- public links

    public Optional<LinkRow> latestLink(String jobId) {
        return jdbc.query("""
                SELECT * FROM platform_public_links WHERE job_id = ?
                ORDER BY created_at DESC, id DESC
                """, LINK_MAPPER, jobId).stream().findFirst();
    }

    public Optional<LinkRow> activeLink(String jobId) {
        return jdbc.query("""
                SELECT * FROM platform_public_links WHERE job_id = ? AND status = 'ACTIVE'
                ORDER BY created_at DESC
                """, LINK_MAPPER, jobId).stream().findFirst();
    }

    public Optional<LinkRow> findLink(String linkId) {
        return jdbc.query("SELECT * FROM platform_public_links WHERE id = ?",
                LINK_MAPPER, linkId).stream().findFirst();
    }

    public String insertLink(String jobId, String reportVersionId, String tokenHash,
                             String encryptedToken, boolean pdfDownloadEnabled) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_public_links
                    (id, job_id, report_version_id, token_hash, token_encrypted, status,
                     pdf_download_enabled, activated_at, created_at, updated_at, version)
                VALUES (?, ?, ?, ?, ?, 'ACTIVE', ?, ?, ?, ?, 0)
                """, id, jobId, reportVersionId, tokenHash, encryptedToken, pdfDownloadEnabled,
                now(), now(), now());
        return id;
    }

    public void rotateLink(String linkId, String tokenHash, String encryptedToken) {
        jdbc.update("""
                UPDATE platform_public_links
                SET token_hash = ?, token_encrypted = ?, activated_at = ?, updated_at = ?,
                    version = version + 1
                WHERE id = ?
                """, tokenHash, encryptedToken, now(), now(), linkId);
    }

    public void revokeLink(String linkId, String reason) {
        jdbc.update("""
                UPDATE platform_public_links
                SET status = 'REVOKED', revoked_at = ?, revocation_reason = ?, updated_at = ?,
                    version = version + 1
                WHERE id = ?
                """, now(), reason, now(), linkId);
    }

    public void setPdfDownload(String linkId, boolean enabled) {
        jdbc.update("""
                UPDATE platform_public_links
                SET pdf_download_enabled = ?, updated_at = ?, version = version + 1
                WHERE id = ?
                """, enabled, now(), linkId);
    }

    // ------------------------------------------------------------ documents

    public List<DocumentTypeRow> activeDocumentTypes() {
        return jdbc.query("""
                SELECT d.code, d.name AS name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'DOCUMENT_TYPE' AND pt.entity_id = d.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS name_ar,
                       d.sort_order
                FROM platform_document_types d
                WHERE d.status = 'ACTIVE' ORDER BY d.sort_order, d.code
                """, (rs, i) -> new DocumentTypeRow(
                rs.getString("code"), rs.getString("name_en"), rs.getString("name_ar"),
                rs.getInt("sort_order")));
    }

    public Optional<DocumentTypeRow> documentType(String code) {
        return jdbc.query("""
                SELECT d.code, d.name AS name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'DOCUMENT_TYPE' AND pt.entity_id = d.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS name_ar,
                       d.sort_order
                FROM platform_document_types d
                WHERE d.code = ?
                """, (rs, i) -> new DocumentTypeRow(
                rs.getString("code"), rs.getString("name_en"), rs.getString("name_ar"),
                rs.getInt("sort_order")), code).stream().findFirst();
    }

    public String insertDocument(String reportVersionId, String documentTypeCode, String language) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_report_documents
                    (id, report_version_id, document_type_code, language, status,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, ?, 'PENDING', ?, ?, 0)
                """, id, reportVersionId, documentTypeCode, language, now(), now());
        return id;
    }

    public void markDocumentReady(String id, String storageKey, String mime, long bytes) {
        jdbc.update("""
                UPDATE platform_report_documents
                SET storage_key = ?, mime = ?, bytes = ?, status = 'READY', generated_at = ?,
                    error = NULL, updated_at = ?, version = version + 1
                WHERE id = ?
                """, storageKey, mime, bytes, now(), now(), id);
    }

    public void markDocumentFailed(String id, String error) {
        jdbc.update("""
                UPDATE platform_report_documents
                SET status = 'FAILED', error = ?, updated_at = ?, version = version + 1
                WHERE id = ?
                """, trim(error, 1000), now(), id);
    }

    public List<DocumentRow> documents(String reportVersionId) {
        return jdbc.query("""
                SELECT d.*, t.name AS name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'DOCUMENT_TYPE' AND pt.entity_id = t.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS name_ar
                FROM platform_report_documents d
                LEFT JOIN platform_document_types t ON t.code = d.document_type_code
                WHERE d.report_version_id = ?
                ORDER BY t.sort_order, d.document_type_code, d.language
                """, DOCUMENT_MAPPER, reportVersionId);
    }

    public List<DocumentRow> documents(String reportVersionId, String documentTypeCode) {
        return jdbc.query("""
                SELECT d.*, t.name AS name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'DOCUMENT_TYPE' AND pt.entity_id = t.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS name_ar
                FROM platform_report_documents d
                LEFT JOIN platform_document_types t ON t.code = d.document_type_code
                WHERE d.report_version_id = ? AND d.document_type_code = ?
                ORDER BY d.language
                """, DOCUMENT_MAPPER, reportVersionId, documentTypeCode);
    }

    public Optional<DocumentRow> document(String id) {
        return jdbc.query("""
                SELECT d.*, t.name AS name_en,
                       (SELECT body FROM platform_translations pt
                        WHERE pt.entity_type = 'DOCUMENT_TYPE' AND pt.entity_id = t.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar') AS name_ar
                FROM platform_report_documents d
                LEFT JOIN platform_document_types t ON t.code = d.document_type_code
                WHERE d.id = ?
                """, DOCUMENT_MAPPER, id).stream().findFirst();
    }

    // --------------------------------------------------------- notifications

    public String insertNotification(String workshopId, String userId, String type,
                                     String payloadJson) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_notifications
                    (id, workshop_id, user_id, type, payload_json, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """, id, workshopId, userId, type, payloadJson, now());
        return id;
    }

    public List<NotificationRow> notifications(String workshopId, String userId,
                                               boolean unreadOnly) {
        String sql = unreadOnly
                ? "SELECT * FROM platform_notifications WHERE workshop_id = ? AND user_id = ? "
                        + "AND read_at IS NULL ORDER BY created_at DESC"
                : "SELECT * FROM platform_notifications WHERE workshop_id = ? AND user_id = ? "
                        + "ORDER BY created_at DESC";
        return jdbc.query(sql, (rs, i) -> new NotificationRow(
                rs.getString("id"), rs.getString("workshop_id"), rs.getString("user_id"),
                rs.getString("type"), rs.getString("payload_json"), dateTime(rs, "read_at"),
                dateTime(rs, "created_at")), workshopId, userId);
    }

    public Optional<NotificationRow> notification(String workshopId, String userId, String id) {
        return jdbc.query("""
                SELECT * FROM platform_notifications
                WHERE id = ? AND workshop_id = ? AND user_id = ?
                """, (rs, i) -> new NotificationRow(
                rs.getString("id"), rs.getString("workshop_id"), rs.getString("user_id"),
                rs.getString("type"), rs.getString("payload_json"), dateTime(rs, "read_at"),
                dateTime(rs, "created_at")), id, workshopId, userId).stream().findFirst();
    }

    public void markNotificationRead(String id) {
        jdbc.update("""
                UPDATE platform_notifications SET read_at = COALESCE(read_at, ?) WHERE id = ?
                """, now(), id);
    }

    // -------------------------------------------------------------- helpers

    private String encryptNullable(String value) {
        return value == null || value.isBlank() ? null : pii.encrypt(value);
    }

    private static String trim(String value, int max) {
        if (value == null) {
            return null;
        }
        return value.length() <= max ? value : value.substring(0, max);
    }

    private static LocalDateTime now() {
        return LocalDateTime.now(ZoneOffset.UTC);
    }

    private static LocalDateTime dateTime(java.sql.ResultSet rs, String column)
            throws java.sql.SQLException {
        return JdbcTime.localDateTime(rs, column);
    }

    private static Integer nullableInt(java.sql.ResultSet rs, String column)
            throws java.sql.SQLException {
        int value = rs.getInt(column);
        return rs.wasNull() ? null : value;
    }

    private final RowMapper<JobRow> JOB_MAPPER = (rs, i) -> new JobRow(
            rs.getString("id"), rs.getString("workshop_id"), rs.getString("reference"),
            rs.getString("status"), rs.getString("review_status"),
            rs.getString("publication_status"), rs.getString("template_version_id"),
            rs.getString("assigned_technician_id"),
            decrypt(rs.getString("customer_name")), decrypt(rs.getString("customer_phone")),
            decrypt(rs.getString("customer_email")), decrypt(rs.getString("vehicle_vin")),
            rs.getString("vehicle_make"), rs.getString("vehicle_model"),
            nullableInt(rs, "vehicle_year"), decrypt(rs.getString("vehicle_plate")),
            nullableInt(rs, "odometer_value"), rs.getString("odometer_unit"),
            rs.getString("transmission"), rs.getString("fuel_type"),
            rs.getString("preferred_language"), dateTime(rs, "scheduled_at"),
            dateTime(rs, "started_at"), dateTime(rs, "completed_at"),
            dateTime(rs, "approved_at"), dateTime(rs, "published_at"),
            dateTime(rs, "cancelled_at"), rs.getString("approved_by"),
            rs.getString("cancelled_by"), rs.getString("cancel_reason"),
            nullableInt(rs, "score"), rs.getString("grade_code"),
            rs.getBoolean("safety_cap_applied"), rs.getString("safety_cap_reason"),
            rs.getBoolean("consent_granted"), rs.getBoolean("signature_present"),
            rs.getString("created_by"), dateTime(rs, "created_at"),
            dateTime(rs, "updated_at"), rs.getInt("version"));

    private final RowMapper<TemplateVersionRow> TEMPLATE_VERSION_MAPPER = (rs, i) ->
            new TemplateVersionRow(
                    rs.getString("version_id"), rs.getString("template_id"),
                    rs.getString("code"), rs.getString("name_en"), rs.getString("name_ar"),
                    rs.getInt("version_no"), rs.getString("status"));

    private final RowMapper<TemplateVersionRow> WORKSHOP_TEMPLATE_VERSION_MAPPER = (rs, i) ->
            new TemplateVersionRow(
                    UuidBinaryConverter.fromBytes(rs.getBytes("version_id")).toString(),
                    UuidBinaryConverter.fromBytes(rs.getBytes("template_id")).toString(),
                    rs.getString("code"), rs.getString("name_en"), rs.getString("name_ar"),
                    rs.getInt("version_no"), rs.getString("status"));

    private final RowMapper<LinkRow> LINK_MAPPER = (rs, i) -> new LinkRow(
            rs.getString("id"), rs.getString("job_id"), rs.getString("report_version_id"),
            rs.getString("token_hash"), rs.getString("token_encrypted"), rs.getString("status"),
            rs.getBoolean("pdf_download_enabled"), dateTime(rs, "activated_at"),
            dateTime(rs, "revoked_at"), rs.getString("revocation_reason"));

    private final RowMapper<DocumentRow> DOCUMENT_MAPPER = (rs, i) -> new DocumentRow(
            rs.getString("id"), rs.getString("report_version_id"),
            rs.getString("document_type_code"), rs.getString("name_en"), rs.getString("name_ar"),
            rs.getString("language"), rs.getString("storage_key"), rs.getString("mime"),
            nullableLong(rs, "bytes"), rs.getString("status"), dateTime(rs, "generated_at"),
            rs.getString("error"));

    private static Long nullableLong(java.sql.ResultSet rs, String column)
            throws java.sql.SQLException {
        long value = rs.getLong(column);
        return rs.wasNull() ? null : value;
    }

    private String decrypt(String value) {
        return value == null || value.isEmpty() ? value : pii.decrypt(value);
    }
}

