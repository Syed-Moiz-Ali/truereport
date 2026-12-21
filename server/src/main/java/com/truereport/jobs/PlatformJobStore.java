package com.truereport.jobs;

import com.truereport.shared.jdbc.JdbcTime;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.templates.TemplateAvailability;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;

/**
 * Clean workshop job store. Reads and writes only platform_* job tables and the
 * unified Platform/Workshop template configuration.
 */
@Repository
public class PlatformJobStore {

    private final JdbcTemplate jdbc;
    private final PiiCipher pii;

    public PlatformJobStore(JdbcTemplate jdbc, PiiCipher pii) {
        this.jdbc = jdbc;
        this.pii = pii;
    }

    // --------------------------------------------------------------- records

    public record JobRow(
            String id,
            String workshopId,
            String reference,
            String status,
            String reviewStatus,
            String publicationStatus,
            String templateVersionId,
            String assignedTechnicianId,
            String customerName,
            String customerPhone,
            String customerEmail,
            String vehicleVin,
            String vehicleMake,
            String vehicleModel,
            Integer vehicleYear,
            String vehiclePlate,
            Integer odometerValue,
            String odometerUnit,
            String transmission,
            String fuelType,
            String preferredLanguage,
            LocalDateTime scheduledAt,
            LocalDateTime startedAt,
            LocalDateTime completedAt,
            LocalDateTime approvedAt,
            LocalDateTime publishedAt,
            LocalDateTime cancelledAt,
            String approvedBy,
            String cancelledBy,
            String cancelReason,
            Integer score,
            String gradeCode,
            boolean safetyCapApplied,
            String safetyCapReason,
            boolean consentGranted,
            boolean signaturePresent,
            String createdBy,
            LocalDateTime createdAt,
            LocalDateTime updatedAt,
            int version,
            Integer durationMinutes,
            LocalDateTime acknowledgedAt,
            LocalDateTime closedAt,
            String source) {}

    public record TemplateVersionRow(
            String versionId, String templateId, String code, String scope, String name,
            int versionNo, String status, String templateStatus) {
    }

    public record TemplateItemRow(
            String itemVersionId, String stableCode, String label,
            String categoryId, String categoryName,
            boolean safetyCritical, String measurementUnit, int sortOrder) {
    }

    public record ResultRow(
            String id, String jobId, String itemVersionId, String resultCode, Integer score,
            int evidencePhotoCount, int evidenceVideoCount, int evidenceDocumentCount,
            boolean signaturePresent,
            LocalDateTime completedAt, String issueValuesJson) {
    }

    public record AssignmentRow(
            String id,
            String jobId,
            String technicianId,
            String technicianName,
            String assignedBy,
            LocalDateTime assignedAt,
            LocalDateTime unassignedAt,
            String reason,
            String endReason) {}

    public record ReportItemRow(
            String itemCode, String itemVersionId, String resultCode, String severityCode,
            String notesEn, String notesAr, String reasonCode, Integer score,
            String labelEn, String labelAr, String instructionEn, String instructionAr,
            String standardSpecEn, String categoryId, String categoryEn, String categoryAr,
            int sortOrder) {
    }

    public record EvidenceRuleRow(int minPhotos, int minVideos, String requiredEvidenceType) {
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

    public record TurnaroundRow(Long averageMinutes, int completedJobs) {}

    public record QualityRow(Double averageScore, int scoredJobs) {
    }

    public record GradeCountRow(String grade, long count) {
    }

    public record TemplateUsageRow(String templateId, String name, long jobs, long published) {
    }

    public record AssignedCountRow(String technicianId, long count) {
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

    public Optional<JobRow> lockJob(String workshopId, String jobId) {
        return jdbc
                .query(
                        """
                        SELECT * FROM platform_jobs WHERE workshop_id = ? AND id = ? FOR UPDATE
                        """,
                        JOB_MAPPER,
                        workshopId,
                        jobId)
                .stream()
                .findFirst();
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
        appendPrivateSearch(sql, args, workshopId, search);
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
        appendPrivateSearch(sql, args, workshopId, search);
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

    private void appendPrivateSearch(
            StringBuilder sql, List<Object> args, String workshopId, String search) {
        if (search == null || search.isBlank()) return;
        sql.append(
                " AND (LOWER(reference) LIKE ? OR LOWER(vehicle_make) LIKE ? OR LOWER(vehicle_model) LIKE ?");
        String pattern = "%" + search.trim().toLowerCase(Locale.ROOT) + "%";
        args.add(pattern);
        args.add(pattern);
        args.add(pattern);
        String[] fields = {"vin", "plate", "name", "phone", "email"};
        String[] columns = {
            "vin_search",
            "plate_search",
            "customer_name_search",
            "customer_phone_search",
            "customer_email_search"
        };
        for (int i = 0; i < fields.length; i++) {
            var tokens = pii.searchTokens(workshopId, fields[i], search);
            if (!tokens.isEmpty()) {
                sql.append(" OR ")
                        .append(columns[i])
                        .append(" IN (")
                        .append(String.join(",", java.util.Collections.nCopies(tokens.size(), "?")))
                        .append(")");
                args.addAll(tokens);
            }
        }
        sql.append(")");
    }

    private void indexPrivateFields(
            String id,
            String workshopId,
            String vin,
            String plate,
            String name,
            String phone,
            String email) {
        indexPrivateFields(id, workshopId, vin, plate, name, phone, email, null);
    }

    private void indexPrivateFields(
            String id,
            String workshopId,
            String vin,
            String plate,
            String name,
            String phone,
            String email,
            Integer expectedVersion) {
        jdbc.update(
                """
                UPDATE platform_jobs SET vin_search=?, plate_search=?, customer_name_search=?,
                    customer_phone_search=?, customer_email_search=?, search_indexed=TRUE,
                    customer_name_identity=?,customer_identity_indexed=TRUE
                WHERE id=? AND (? IS NULL OR (version=? AND customer_identity_indexed=FALSE))
                """,
                pii.searchToken(workshopId, "vin", vin),
                pii.searchToken(workshopId, "plate", plate),
                pii.searchToken(workshopId, "name", name),
                pii.searchToken(workshopId, "phone", phone),
                pii.searchToken(workshopId, "email", email),
                pii.customerNameIdentity(workshopId, name),
                id,
                expectedVersion,
                expectedVersion);
    }

    @org.springframework.context.event.EventListener(
            org.springframework.boot.context.event.ApplicationReadyEvent.class)
    public void backfillPrivateSearch() {
        // Bound memory and avoid overwriting indexes if an edit races the startup backfill.
        while (true) {
            var rows =
                    jdbc.query(
                            "SELECT * FROM platform_jobs WHERE customer_identity_indexed=FALSE ORDER BY id LIMIT 200",
                            JOB_MAPPER);
            if (rows.isEmpty()) return;
            for (JobRow row : rows) {
                indexPrivateFields(
                        row.id(),
                        row.workshopId(),
                        row.vehicleVin(),
                        row.vehiclePlate(),
                        row.customerName(),
                        row.customerPhone(),
                        row.customerEmail(),
                        row.version());
            }
        }
    }

    public java.util.Map<String, Long> statusCounts(String workshopId) {
        var counts = new java.util.LinkedHashMap<String, Long>();
        jdbc.query(
                "SELECT status, COUNT(*) AS c FROM platform_jobs WHERE workshop_id=? GROUP BY status",
                (org.springframework.jdbc.core.RowCallbackHandler)
                        rs -> counts.put(rs.getString("status"), rs.getLong("c")),
                workshopId);
        return counts;
    }

    public List<String> statuses(String workshopId) {
        return jdbc.queryForList(
                "SELECT status FROM platform_jobs WHERE workshop_id = ?", String.class, workshopId);
    }

    // ------------------------------------------------------------ dashboard

    public List<DailyCountRow> createdPerDay(String workshopId, LocalDateTime from) {
        return jdbc.query(
                """
                SELECT CAST(DATE_ADD(created_at, INTERVAL 4 HOUR) AS DATE) AS day, COUNT(*) AS c
                FROM platform_jobs WHERE workshop_id = ? AND created_at >= ?
                GROUP BY CAST(DATE_ADD(created_at, INTERVAL 4 HOUR) AS DATE)
                """,
                (rs, i) -> new DailyCountRow(rs.getDate("day").toLocalDate(), rs.getLong("c")),
                workshopId,
                from);
    }

    public List<DailyCountRow> publishedPerDay(String workshopId, LocalDateTime from) {
        return jdbc.query(
                """
                SELECT CAST(DATE_ADD(published_at, INTERVAL 4 HOUR) AS DATE) AS day, COUNT(*) AS c
                FROM platform_jobs
                WHERE workshop_id = ? AND published_at IS NOT NULL AND published_at >= ?
                GROUP BY CAST(DATE_ADD(published_at, INTERVAL 4 HOUR) AS DATE)
                """,
                (rs, i) -> new DailyCountRow(rs.getDate("day").toLocalDate(), rs.getLong("c")),
                workshopId,
                from);
    }

    public TurnaroundRow turnaround(String workshopId, LocalDateTime from) {
        return jdbc.queryForObject(
                """
                SELECT ROUND(AVG(TIMESTAMPDIFF(MINUTE,started_at,completed_at))) AS average_minutes,COUNT(*) AS completed_jobs FROM platform_jobs
                WHERE workshop_id=? AND started_at IS NOT NULL AND completed_at>=?
                  AND completed_at>=started_at
                """,
                (rs, n) ->
                        new TurnaroundRow(
                                nullableLong(rs, "average_minutes"), rs.getInt("completed_jobs")),
                workshopId,
                from);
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

    public long countCreatedBetween(String workshopId, LocalDateTime from, LocalDateTime to) {
        return nz(jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_jobs
                WHERE workshop_id = ? AND created_at >= ? AND created_at < ?
                """, Long.class, workshopId, from, to));
    }

    public long countPublishedBetween(String workshopId, LocalDateTime from, LocalDateTime to) {
        return nz(jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_jobs
                WHERE workshop_id = ? AND published_at IS NOT NULL
                  AND published_at >= ? AND published_at < ?
                """, Long.class, workshopId, from, to));
    }

    /**
     * M7-08 activation funnel: true when this organisation has no job yet.
     * The demo tenant never counts (M7-go-to-market §C excludes it from
     * metrics) - the {@code is_demo} flag, never the slug, decides. One
     * EXISTS on {@code ix_platform_jobs_organisation_created}, so the check
     * stays cheap on every create; no schema change is needed.
     */
    public boolean isFirstJobForOrganisation(UUID organisationId) {
        Integer value = jdbc.queryForObject("""
                SELECT NOT EXISTS (SELECT 1 FROM platform_jobs WHERE organisation_id = ?)
                   AND NOT EXISTS (SELECT 1 FROM organisations
                                   WHERE id = UNHEX(REPLACE(?, '-', '')) AND is_demo = TRUE)
                """, Integer.class, organisationId.toString(), organisationId.toString());
        return value != null && value == 1;
    }

    /** M7-08: same rule for the organisation's first PUBLISHED report. */
    public boolean isFirstPublicationForOrganisation(UUID organisationId) {
        Integer value = jdbc.queryForObject("""
                SELECT NOT EXISTS (SELECT 1 FROM platform_jobs
                                   WHERE organisation_id = ? AND published_at IS NOT NULL)
                   AND NOT EXISTS (SELECT 1 FROM organisations
                                   WHERE id = UNHEX(REPLACE(?, '-', '')) AND is_demo = TRUE)
                """, Integer.class, organisationId.toString(), organisationId.toString());
        return value != null && value == 1;
    }

    public List<GradeCountRow> gradeCounts(String workshopId, LocalDateTime from) {
        return jdbc.query("""
                SELECT grade_code, COUNT(*) AS c
                FROM platform_jobs
                WHERE workshop_id = ? AND grade_code IS NOT NULL
                  AND published_at IS NOT NULL AND published_at >= ?
                GROUP BY grade_code
                """, (rs, i) -> new GradeCountRow(rs.getString("grade_code"), rs.getLong("c")),
                workshopId, from);
    }

    public int safetyCapCount(String workshopId, LocalDateTime from) {
        return (int) nz(jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_jobs
                WHERE workshop_id = ? AND safety_cap_applied = TRUE
                  AND published_at IS NOT NULL AND published_at >= ?
                """, Long.class, workshopId, from));
    }

    public List<TemplateUsageRow> topTemplates(String workshopId, LocalDateTime from, int limit) {
        return jdbc.query("""
                SELECT t.id AS template_id, t.name,
                       COUNT(*) AS jobs,
                       COALESCE(SUM(CASE WHEN j.published_at IS NOT NULL THEN 1 ELSE 0 END), 0) AS published
                FROM platform_jobs j
                JOIN platform_template_versions v ON v.id = j.template_version_id
                JOIN platform_templates t ON t.id = v.template_id
                WHERE j.workshop_id = ? AND j.created_at >= ?
                GROUP BY t.id, t.name
                ORDER BY jobs DESC, t.name ASC
                LIMIT ?
                """, (rs, i) -> new TemplateUsageRow(
                rs.getString("template_id"),
                rs.getString("name"),
                rs.getLong("jobs"),
                rs.getLong("published")), workshopId, from, limit);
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

    public record CustomerCountsRow(int served, int repeat) {}

    public record CustomerLoadRow(String name, long jobs) {}

    public CustomerCountsRow customerCounts(String workshopId, LocalDateTime from) {
        return jdbc.queryForObject(
                """
                SELECT COUNT(*) AS served,COALESCE(SUM(job_count>1),0) AS repeated FROM (
                  SELECT COUNT(*) AS job_count FROM platform_jobs
                  WHERE workshop_id=? AND created_at>=? AND customer_name_identity IS NOT NULL
                  GROUP BY customer_name_identity
                ) grouped_customers
                """,
                (rs, n) -> new CustomerCountsRow(rs.getInt("served"), rs.getInt("repeated")),
                workshopId,
                from);
    }

    public List<CustomerLoadRow> topCustomers(String workshopId, LocalDateTime from) {
        return jdbc.query(
                """
                SELECT ANY_VALUE(customer_name) AS encrypted_name,COUNT(*) AS jobs FROM platform_jobs
                WHERE workshop_id=? AND created_at>=? AND customer_name_identity IS NOT NULL
                GROUP BY customer_name_identity ORDER BY jobs DESC,customer_name_identity LIMIT 5
                """,
                (rs, n) ->
                        new CustomerLoadRow(
                                decrypt(rs.getString("encrypted_name")), rs.getLong("jobs")),
                workshopId,
                from);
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
    public java.util.Map<String, List<String>> duplicateVinWarnings(
            List<JobRow> rows, String workshopId) {
        if (rows.isEmpty()) return java.util.Map.of();
        var tokensByJob = new java.util.HashMap<String, List<String>>();
        var allTokens = new java.util.LinkedHashSet<String>();
        for (var row : rows) {
            var searchTokens =
                    pii.searchTokens(workshopId, "vin", row.vehicleVin()).stream()
                            .distinct()
                            .toList();
            tokensByJob.put(row.id(), searchTokens);
            allTokens.addAll(searchTokens);
        }
        if (allTokens.isEmpty()) return java.util.Map.of();
        var arguments = new ArrayList<Object>();
        arguments.add(workshopId);
        arguments.addAll(allTokens);
        var counts = new java.util.HashMap<String, Long>();
        jdbc.query(
                "SELECT vin_search,COUNT(*) AS matches FROM platform_jobs WHERE workshop_id=? AND vin_search IN ("
                        + String.join(",", java.util.Collections.nCopies(allTokens.size(), "?"))
                        + ") GROUP BY vin_search",
                rs -> {
                    counts.put(rs.getString(1), rs.getLong(2));
                },
                arguments.toArray());
        arguments.clear();
        arguments.add(workshopId);
        rows.forEach(row -> arguments.add(row.id()));
        var ownTokens = new java.util.HashMap<String, String>();
        jdbc.query(
                "SELECT id,vin_search FROM platform_jobs WHERE workshop_id=? AND id IN ("
                        + String.join(",", java.util.Collections.nCopies(rows.size(), "?"))
                        + ")",
                rs -> {
                    ownTokens.put(rs.getString(1), rs.getString(2));
                },
                arguments.toArray());
        var warnings = new java.util.HashMap<String, List<String>>();
        for (var row : rows) {
            var searchTokens = tokensByJob.get(row.id());
            long matches =
                    searchTokens.stream().mapToLong(token -> counts.getOrDefault(token, 0L)).sum();
            if (searchTokens.contains(ownTokens.get(row.id()))) matches--;
            warnings.put(row.id(), matches > 0 ? List.of("DUPLICATE_VIN") : List.of());
        }
        return warnings;
    }

    public long countOtherJobsWithVin(String workshopId, String vin, String excludeJobId) {
        var tokens = pii.searchTokens(workshopId, "vin", vin);
        if (tokens.isEmpty()) return 0;
        var args = new ArrayList<Object>();
        args.add(workshopId);
        args.add(excludeJobId);
        args.addAll(tokens);
        Long count =
                jdbc.queryForObject(
                        "SELECT COUNT(*) FROM platform_jobs WHERE workshop_id=? AND id<>? AND vin_search IN ("
                                + String.join(
                                        ",", java.util.Collections.nCopies(tokens.size(), "?"))
                                + ")",
                        Long.class,
                        args.toArray());
        return count == null ? 0 : count;
    }

    public String insertJob(JobRow job) {
        String id = job.id() == null ? UuidV7.generate().toString() : job.id();
        // M1-04b: organisation_id is NOT NULL post-V164; derive from the workshop
        // (dashed-string form, the platform_jobs representation) and fail loud
        // when the workshop has no organisation.
        String organisationId = organisationIdForWorkshop(job.workshopId());
        jdbc.update("""
                INSERT INTO platform_jobs
                    (id, workshop_id, organisation_id, reference, status, review_status, publication_status,
                     template_version_id, assigned_technician_id, customer_name, customer_phone,
                     customer_email, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                     vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                     preferred_language, scheduled_at, consent_granted, signature_present,
                     created_by, created_at, updated_at, version, source)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)
                """, id, job.workshopId(), organisationId, job.reference(), job.status(), job.reviewStatus(),
                job.publicationStatus(), job.templateVersionId(), job.assignedTechnicianId(),
                pii.encrypt(job.customerName()), pii.encrypt(job.customerPhone()),
                encryptNullable(job.customerEmail()), pii.encrypt(job.vehicleVin()),
                job.vehicleMake(), job.vehicleModel(), job.vehicleYear(),
                pii.encrypt(job.vehiclePlate()), job.odometerValue(), job.odometerUnit(),
                job.transmission(), job.fuelType(), job.preferredLanguage(),
                job.scheduledAt(), job.consentGranted(), job.signaturePresent(),
                job.createdBy(), now(), now(), job.source());
        jdbc.update(
                "UPDATE platform_jobs SET duration_minutes=? WHERE id=?",
                job.durationMinutes(),
                id);
        indexPrivateFields(
                id,
                job.workshopId(),
                job.vehicleVin(),
                job.vehiclePlate(),
                job.customerName(),
                job.customerPhone(),
                job.customerEmail());
        return id;
    }

    private String organisationIdForWorkshop(String workshopId) {
        var rows = jdbc.queryForList(
                "SELECT HEX(organisation_id) FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))"
                        + " AND organisation_id IS NOT NULL",
                String.class, workshopId);
        if (rows.isEmpty() || rows.get(0) == null) {
            throw new IllegalStateException(
                    "Workshop has no organisation (post-V164 enforce): " + workshopId);
        }
        String hex = rows.get(0).toLowerCase(java.util.Locale.ROOT);
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-" + hex.substring(12, 16)
                + "-" + hex.substring(16, 20) + "-" + hex.substring(20);
    }

    public String assignmentStatus(String jobId) {
        return jdbc.queryForObject(
                "SELECT assignment_status FROM platform_jobs WHERE id=?", String.class, jobId);
    }

    public void initializeAssignmentStatus(String jobId, boolean assigned) {
        jdbc.update(
                "UPDATE platform_jobs SET assignment_status=? WHERE id=?",
                assigned ? "INVITED" : "REVOKED",
                jobId);
    }

    /** JC-01: technician self-created jobs start already ACCEPTED (no invite step). */
    public void initializeAcceptedAssignmentStatus(String jobId) {
        jdbc.update(
                "UPDATE platform_jobs SET assignment_status='ACCEPTED' WHERE id=?", jobId);
    }

    public record JobContextRow(String vehicleType, String serviceType, String scope) {}

    public void copyTemplateContext(String jobId, String templateVersionId) {
        jdbc.update(
                """
                UPDATE platform_jobs j
                JOIN platform_template_versions v ON v.id = ?
                JOIN platform_templates t ON t.id = v.template_id
                SET j.vehicle_type = t.vehicle_type, j.service_type = t.service_type,
                    j.scope = t.service_type
                WHERE j.id = ?
                """,
                templateVersionId,
                jobId);
    }

    public JobContextRow jobContext(String jobId) {
        return jdbc.queryForObject(
                "SELECT vehicle_type, service_type, scope FROM platform_jobs WHERE id=?",
                (rs, i) -> new JobContextRow(rs.getString(1), rs.getString(2), rs.getString(3)),
                jobId);
    }

    public java.util.Map<String, Object> customerVehicleAudit(JobRow row) {
        var audit = new java.util.LinkedHashMap<String, Object>();
        audit.put("workshopId", row.workshopId());
        audit.put("version", row.version());
        audit.put("customerNameEncrypted", encryptNullable(row.customerName()));
        audit.put("customerPhoneEncrypted", encryptNullable(row.customerPhone()));
        audit.put("customerEmailEncrypted", encryptNullable(row.customerEmail()));
        audit.put("vehicleVinEncrypted", encryptNullable(row.vehicleVin()));
        audit.put("vehiclePlateEncrypted", encryptNullable(row.vehiclePlate()));
        audit.put("vehicleMake", row.vehicleMake());
        audit.put("vehicleModel", row.vehicleModel());
        audit.put("vehicleYear", row.vehicleYear());
        audit.put("odometerValue", row.odometerValue());
        audit.put("odometerUnit", row.odometerUnit());
        audit.put("transmission", row.transmission());
        audit.put("fuelType", row.fuelType());
        audit.put("preferredLanguage", row.preferredLanguage());
        return audit;
    }

    public int updateCustomerVehicle(JobRow current, String customerName, String customerPhone,
                                     String customerEmail, String vehicleVin, String vehicleMake,
                                     String vehicleModel, Integer vehicleYear, String vehiclePlate,
                                     Integer odometerValue, String odometerUnit,
                                     String transmission, String fuelType,
                                     String preferredLanguage, int expectedVersion) {
        int updated =
                jdbc.update(
                        """
                        UPDATE platform_jobs
                        SET customer_name = ?, customer_phone = ?, customer_email = ?, vehicle_vin = ?,
                            vehicle_make = ?, vehicle_model = ?, vehicle_year = ?, vehicle_plate = ?,
                            odometer_value = ?, odometer_unit = ?, transmission = ?, fuel_type = ?,
                            preferred_language = ?, updated_at = ?, version = version + 1
                        WHERE id = ? AND version = ?
                        """,
                        pii.encrypt(customerName),
                        pii.encrypt(customerPhone),
                        encryptNullable(customerEmail),
                        pii.encrypt(vehicleVin),
                        vehicleMake,
                        vehicleModel,
                        vehicleYear,
                        pii.encrypt(vehiclePlate),
                        odometerValue,
                        odometerUnit,
                        transmission,
                        fuelType,
                        preferredLanguage,
                        now(),
                        current.id(),
                        expectedVersion);
        if (updated > 0)
            indexPrivateFields(
                    current.id(),
                    current.workshopId(),
                    vehicleVin,
                    vehiclePlate,
                    customerName,
                    customerPhone,
                    customerEmail);
        return updated;
    }

    public int assign(String jobId, int expectedVersion, String technicianId, String status) {
        return jdbc.update(
                """
                UPDATE platform_jobs
                SET assigned_technician_id = ?, status = ?, assignment_status = 'INVITED',
                    signature_present = FALSE, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """,
                technicianId,
                status,
                now(),
                jobId,
                expectedVersion);
    }

    public List<String> openJobsForTechnician(String workshopId, String technicianId) {
        return jdbc.queryForList(
                """
                SELECT id FROM platform_jobs WHERE workshop_id=? AND assigned_technician_id=?
                AND status IN ('DRAFT','SCHEDULED','ASSIGNED','IN_PROGRESS') ORDER BY id FOR UPDATE
                """,
                String.class,
                workshopId,
                technicianId);
    }

    public int unassign(String jobId, int expectedVersion) {
        return jdbc.update(
                """
                UPDATE platform_jobs
                SET assigned_technician_id = NULL, assignment_status='REVOKED', signature_present=FALSE,
                    status=CASE WHEN started_at IS NOT NULL THEN 'IN_PROGRESS'
                      WHEN scheduled_at IS NULL THEN 'DRAFT' ELSE 'SCHEDULED' END,
                    updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """,
                now(),
                jobId,
                expectedVersion);
    }

    public boolean hasScheduleConflict(
            String workshopId,
            String technicianId,
            String excludedJob,
            LocalDateTime start,
            Integer durationMinutes) {
        if (start == null || durationMinutes == null) return false;
        var conflicts =
                jdbc.queryForList(
                        """
                        SELECT id FROM platform_jobs
                        WHERE workshop_id=? AND assigned_technician_id=? AND id<>?
                          AND status IN ('DRAFT','SCHEDULED','ASSIGNED','IN_PROGRESS')
                          AND duration_minutes IS NOT NULL AND scheduled_at < ?
                          AND DATE_ADD(scheduled_at, INTERVAL duration_minutes MINUTE) > ?
                        FOR UPDATE
                        """,
                        String.class,
                        workshopId,
                        technicianId,
                        excludedJob == null ? "" : excludedJob,
                        start.plusMinutes(durationMinutes),
                        start);
        return !conflicts.isEmpty();
    }

    public int reschedule(
            String jobId, int expectedVersion, LocalDateTime scheduledAt, Integer durationMinutes) {
        return jdbc.update(
                """
                UPDATE platform_jobs SET scheduled_at=?, duration_minutes=?,
                    status=CASE WHEN assigned_technician_id IS NOT NULL THEN 'ASSIGNED'
                        WHEN ? IS NULL THEN 'DRAFT' ELSE 'SCHEDULED' END,
                    updated_at=?, version=version+1 WHERE id=? AND version=?
                """,
                scheduledAt,
                durationMinutes,
                scheduledAt,
                now(),
                jobId,
                expectedVersion);
    }

    public int cancel(String jobId, int expectedVersion, String actorId, String reason) {
        return jdbc.update(
                """
                UPDATE platform_jobs
                SET status = 'CANCELLED', cancelled_at = ?, cancelled_by = ?, cancel_reason = ?,
                    assigned_technician_id = NULL, assignment_status='REVOKED', review_status = 'NOT_SUBMITTED',
                    updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """,
                now(),
                actorId,
                reason,
                now(),
                jobId,
                expectedVersion);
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
        return jdbc.update(
                """
                UPDATE platform_jobs
                SET status = 'REJECTED', review_status = 'REJECTED', rejected_at = ?,
                    rejected_by = ?, approved_at = NULL, approved_by = NULL, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """,
                now(),
                actorId,
                now(),
                jobId,
                expectedVersion);
    }

    public int reopen(String jobId, int expectedVersion) {
        return jdbc.update(
                """
                UPDATE platform_jobs
                SET status = 'IN_PROGRESS', review_status = 'REJECTED',
                    assessment_state = 'IN_PROGRESS', signature_present = FALSE,
                    completed_at = NULL, approved_at = NULL, approved_by = NULL,
                    score = NULL, grade_code = NULL, safety_cap_applied = FALSE,
                    safety_cap_reason = NULL, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ? AND status = 'REJECTED'
                """,
                now(),
                jobId,
                expectedVersion);
    }

    public void insertReviewComment(String jobId, String itemCode, String comment, String actorId) {
        Integer revision =
                jdbc.queryForObject(
                        "SELECT COALESCE(MAX(revision),0) FROM platform_job_submissions WHERE job_id=?",
                        Integer.class,
                        jobId);
        jdbc.update(
                """
                INSERT INTO platform_job_review_comments
                (id,job_id,submission_revision,item_code,comment_text,reviewer_id,created_at)
                VALUES(?,?,?,?,?,?,?)
                """,
                UuidV7.generate().toString(),
                jobId,
                revision,
                itemCode,
                comment,
                actorId,
                now());
    }

    public int acknowledge(String jobId, int version, String actor) {
        return jdbc.update(
                "UPDATE platform_jobs SET acknowledged_at=?, acknowledged_by=?, updated_at=?, version=version+1 WHERE id=? AND version=?",
                now(),
                actor,
                now(),
                jobId,
                version);
    }

    public int close(String jobId, int version, String actor, String reason) {
        return jdbc.update(
                """
                UPDATE platform_jobs SET status='CLOSED', closed_at=?, closed_by=?, closure_reason=?,
                    updated_at=?, version=version+1 WHERE id=? AND version=? AND acknowledged_at IS NOT NULL
                """,
                now(),
                actor,
                reason,
                now(),
                jobId,
                version);
    }

    public record HistoryRow(
            String fromStatus,
            String toStatus,
            String actorId,
            LocalDateTime occurredAt,
            String reason) {}

    public List<HistoryRow> history(String jobId, int offset, int limit) {
        return jdbc.query(
                """
                SELECT from_status,to_status,actor_id,occurred_at,reason
                FROM platform_job_status_history WHERE job_id=?
                ORDER BY occurred_at DESC,id DESC LIMIT ? OFFSET ?
                """,
                (rs, i) ->
                        new HistoryRow(
                                rs.getString(1),
                                rs.getString(2),
                                rs.getString(3),
                                dateTime(rs, "occurred_at"),
                                rs.getString(5)),
                jobId,
                limit,
                offset);
    }

    public int publish(String jobId, int expectedVersion) {
        return jdbc.update(
                """
                UPDATE platform_jobs
                SET status = CASE WHEN status='CLOSED' THEN 'CLOSED' ELSE 'PUBLISHED' END, publication_status = 'PUBLISHED', published_at = ?,
                    updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """,
                now(),
                now(),
                jobId,
                expectedVersion);
    }

    public int updatePublication(String jobId, int expectedVersion, String publicationStatus,
                                 String status) {
        return jdbc.update(
                """
                UPDATE platform_jobs
                SET publication_status = ?, status = ?, published_at = NULL, updated_at = ?, version = version + 1
                WHERE id = ? AND version = ?
                """,
                publicationStatus,
                status,
                now(),
                jobId,
                expectedVersion);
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
        insertAssignment(jobId, technicianId, assignedBy, reason, "INVITED");
    }

    public void insertAssignment(String jobId, String technicianId, String assignedBy,
                                 String reason, String status) {
        jdbc.update(
                """
                INSERT INTO platform_job_assignments
                    (id, job_id, technician_id, assigned_by, assigned_at, reason, status)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                UuidV7.generate().toString(),
                jobId,
                technicianId,
                assignedBy,
                now(),
                reason,
                status);
    }

    public void closeAssignments(String jobId, String reason) {
        jdbc.update(
                """
                UPDATE platform_job_assignments
                SET unassigned_at = ?, end_reason = ?, status = 'REVOKED'
                WHERE job_id = ? AND unassigned_at IS NULL
                """,
                now(),
                reason,
                jobId);
    }

    public List<AssignmentRow> assignments(String jobId) {
        return jdbc.query(
                """
                SELECT a.id, a.job_id, a.technician_id, a.assigned_by, a.assigned_at,
                       a.unassigned_at, a.reason, a.end_reason
                FROM platform_job_assignments a
                WHERE a.job_id = ?
                ORDER BY a.assigned_at DESC, a.id
                """,
                (rs, i) ->
                        new AssignmentRow(
                                rs.getString("id"),
                                rs.getString("job_id"),
                                rs.getString("technician_id"),
                                null,
                                rs.getString("assigned_by"),
                                dateTime(rs, "assigned_at"),
                                dateTime(rs, "unassigned_at"),
                                rs.getString("reason"),
                                rs.getString("end_reason")),
                jobId);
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
                rs.getInt("evidence_document_count"),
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
        return jdbc.query(
                """
                SELECT a.item_code, a.item_version_id, a.result_code, a.severity_code,
                       a.notes_en, a.notes_ar, a.reason_code, a.score,
                       v.label AS label_en,
                       (SELECT body FROM content_translation pt
                        WHERE pt.entity_type = 'ITEM' AND pt.entity_id = v.id
                          AND pt.field_name = 'label' AND pt.lang = 'ar' AND pt.status='REVIEWED' AND pt.source_hash=SHA2(COALESCE(v.label,''),256)) AS label_ar,
                       v.instruction AS instruction_en,
                       (SELECT body FROM content_translation pt
                        WHERE pt.entity_type = 'ITEM' AND pt.entity_id = v.id
                          AND pt.field_name = 'instruction' AND pt.lang = 'ar' AND pt.status='REVIEWED' AND pt.source_hash=SHA2(COALESCE(v.instruction,''),256)) AS instruction_ar,
                       v.standard_spec AS standard_spec_en,
                       c.id AS category_id,
                       c.name AS category_en,
                       (SELECT body FROM content_translation pt
                        WHERE pt.entity_type = 'CATEGORY' AND pt.entity_id = c.id
                          AND pt.field_name = 'name' AND pt.lang = 'ar' AND pt.status='REVIEWED' AND pt.source_hash=SHA2(COALESCE(c.name,''),256)) AS category_ar,
                       c.sort_order AS category_sort, i.sort_order AS item_sort
                FROM platform_assessments a
                JOIN platform_item_versions v ON v.id = a.item_version_id
                JOIN platform_items i ON i.id = v.item_id
                JOIN platform_categories c ON c.id = i.category_id
                WHERE a.job_id = ?
                ORDER BY c.sort_order, i.sort_order, a.item_code
                """,
                (rs, i) ->
                        new ReportItemRow(
                                rs.getString("item_code"),
                                rs.getString("item_version_id"),
                                rs.getString("result_code"),
                                rs.getString("severity_code"),
                                rs.getString("notes_en"),
                                rs.getString("notes_ar"),
                                rs.getString("reason_code"),
                                nullableInt(rs, "score"),
                                rs.getString("label_en"),
                                rs.getString("label_ar"),
                                rs.getString("instruction_en"),
                                rs.getString("instruction_ar"),
                                rs.getString("standard_spec_en"),
                                rs.getString("category_id"),
                                rs.getString("category_en"),
                                rs.getString("category_ar"),
                                rs.getInt("category_sort")),
                jobId);
    }

    /**
     * TPL6-01: the frozen checklist snapshot of the job (stages included).
     * Read-only here so the report can group by the pinned stages instead of
     * the live template rows.
     */
    public Optional<String> pinnedChecklistSnapshot(String jobId) {
        return jdbc.query("SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                (rs, i) -> rs.getString(1), jobId).stream().findFirst();
    }

    public record MeasurementRow(
            String fieldCode, String valueIndex, java.math.BigDecimal numericValue,
            String unitCode, String resultCode, Integer score) {
    }

    public record ReportIssueValueRow(
            String itemCode, String fieldCode, String fieldId, String fieldLabelEn,
            String optionValueId, String optionLabelEn, String valueIndex,
            String optionValueCode, java.math.BigDecimal numericValue,
            String unitCode, String textValue, int sortOrder) {
    }

    public List<ReportIssueValueRow> reportIssueValues(String jobId) {
        return jdbc.query("""
                SELECT a.item_code, iv.field_code, f.id AS field_id, f.label AS field_label_en,
                       ov.id AS option_value_id, ov.label AS option_label_en,
                       iv.value_index, iv.option_value_code, iv.numeric_value,
                       iv.unit_code, iv.text_value, f.sort_order
                FROM platform_assessment_issue_values iv
                JOIN platform_assessments a ON a.id = iv.assessment_id
                JOIN platform_issue_fields f ON f.item_version_id = a.item_version_id
                                             AND f.field_code = iv.field_code
                LEFT JOIN platform_option_values ov ON ov.option_set_id = f.option_set_id
                                                    AND ov.code = iv.option_value_code
                WHERE a.job_id = ?
                ORDER BY a.item_code, f.sort_order, iv.sort_order, iv.field_code, iv.value_index
                """, (rs, i) -> new ReportIssueValueRow(
                rs.getString("item_code"),
                rs.getString("field_code"),
                rs.getString("field_id"),
                rs.getString("field_label_en"),
                rs.getString("option_value_id"),
                rs.getString("option_label_en"),
                rs.getString("value_index"),
                rs.getString("option_value_code"),
                rs.getBigDecimal("numeric_value"),
                rs.getString("unit_code"),
                rs.getString("text_value"),
                rs.getInt("sort_order")), jobId);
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
        return jdbc.query("""
                SELECT min_photos, min_videos, required_evidence_type
                FROM platform_evidence_rules
                WHERE item_version_id = ? AND result_code = ?
                """, (rs, i) -> new EvidenceRuleRow(
                rs.getInt("min_photos"), rs.getInt("min_videos"),
                rs.getString("required_evidence_type")), itemVersionId, resultCode)
                .stream().findFirst();
    }

    // -------------------------------------------------------------- templates

    public List<TemplateVersionRow> availableTemplates(String workshopId, UUID organisationId) {
        return jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.code, t.scope,
                       t.name, v.version_no, v.status, t.status AS template_status
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE %s
                ORDER BY CASE WHEN t.scope = 'PLATFORM' THEN 0
                              WHEN t.scope = 'ORGANISATION' THEN 1 ELSE 2 END,
                         t.code, v.version_no DESC
                """.formatted(TemplateAvailability.AVAILABLE_SQL), TEMPLATE_VERSION_MAPPER,
                TemplateAvailability.orgArg(organisationId),
                TemplateAvailability.workshopArg(workshopId));
    }

    /**
     * JC-03: the self-service subset of {@link #availableTemplates(String, UUID)}
     * - same availability rule plus the admin opt-in flag.
     */
    public List<TemplateVersionRow> availableSelfServiceTemplates(String workshopId,
                                                                  UUID organisationId) {
        return jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.code, t.scope,
                       t.name, v.version_no, v.status, t.status AS template_status
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE %s
                  AND v.self_service_enabled = TRUE
                ORDER BY CASE WHEN t.scope = 'PLATFORM' THEN 0
                              WHEN t.scope = 'ORGANISATION' THEN 1 ELSE 2 END,
                         t.code, v.version_no DESC
                """.formatted(TemplateAvailability.AVAILABLE_SQL), TEMPLATE_VERSION_MAPPER,
                TemplateAvailability.orgArg(organisationId),
                TemplateAvailability.workshopArg(workshopId));
    }

    public boolean isSelfServiceEnabled(String versionId) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_template_versions
                WHERE id = ? AND self_service_enabled = TRUE
                """, Integer.class, versionId);
        return count != null && count > 0;
    }

    public java.util.Map<String, TemplateVersionRow> templateVersions(
            java.util.Set<String> ids, String workshopId, UUID organisationId) {
        if (ids.isEmpty()) return java.util.Map.of();
        var args = new ArrayList<Object>(ids);
        args.add(TemplateAvailability.orgArg(organisationId));
        args.add(TemplateAvailability.workshopArg(workshopId));
        return jdbc
                .query(
                        "SELECT v.id AS version_id,v.template_id,t.code,t.scope,t.name,v.version_no,v.status,t.status AS template_status FROM platform_template_versions v JOIN platform_templates t ON t.id=v.template_id WHERE v.id IN ("
                                + String.join(",", java.util.Collections.nCopies(ids.size(), "?"))
                                + ") AND " + TemplateAvailability.OWNER_SQL,
                        TEMPLATE_VERSION_MAPPER,
                        args.toArray())
                .stream()
                .collect(
                        java.util.stream.Collectors.toMap(
                                TemplateVersionRow::versionId,
                                java.util.function.Function.identity()));
    }

    public Optional<TemplateVersionRow> templateVersion(String versionId, String workshopId,
                                                        UUID organisationId) {
        return jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.code, t.scope,
                       t.name, v.version_no, v.status, t.status AS template_status
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE v.id = ?
                  AND %s
                """.formatted(TemplateAvailability.OWNER_SQL), TEMPLATE_VERSION_MAPPER, versionId,
                TemplateAvailability.orgArg(organisationId),
                TemplateAvailability.workshopArg(workshopId)).stream().findFirst();
    }

    /**
     * M1-12 offline replay: the captured version of an offline-created job is
     * pinned even when its template/version was retired meanwhile (versions
     * are immutable). Ownership still applies; only the published-version
     * gate is relaxed, and only for the technician replay path (Q140 default:
     * accept the retained configuration, block new online jobs).
     */
    public Optional<TemplateVersionRow> templateVersionForReplay(String versionId,
                                                                 String workshopId,
                                                                 UUID organisationId) {
        return jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.code, t.scope,
                       t.name, v.version_no, v.status, t.status AS template_status
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE v.id = ?
                  AND %s
                """.formatted(TemplateAvailability.OWNER_SQL), TEMPLATE_VERSION_MAPPER, versionId,
                TemplateAvailability.orgArg(organisationId),
                TemplateAvailability.workshopArg(workshopId)).stream().findFirst();
    }

    public int templateItemCount(String versionId) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*)
                FROM platform_template_items ti
                JOIN platform_item_versions v ON v.id = ti.item_version_id
                JOIN platform_items i ON i.id = v.item_id
                LEFT JOIN platform_template_categories tc
                       ON tc.template_version_id = ti.template_version_id
                      AND tc.category_id = i.category_id
                WHERE ti.template_version_id = ? AND ti.included = TRUE
                  AND (tc.id IS NULL OR tc.included = TRUE)
                """, Integer.class, versionId);
        return count == null ? 0 : count;
    }

    public boolean hasRetiredTemplateItems(String versionId) {
        Integer count =
                jdbc.queryForObject(
                        """
                        SELECT COUNT(*) FROM platform_template_items ti
                        JOIN platform_item_versions v ON v.id = ti.item_version_id
                        JOIN platform_items i ON i.id = v.item_id
                        WHERE ti.template_version_id = ? AND ti.included = TRUE
                          AND (i.status = 'RETIRED' OR v.status = 'RETIRED')
                        """,
                        Integer.class,
                        versionId);
        return count != null && count > 0;
    }

    public List<TemplateItemRow> templateItems(String versionId) {
        return jdbc.query("""
                SELECT ti.item_version_id, i.stable_code,
                       v.label,
                       i.category_id,
                       c.name AS category_name,
                       v.safety_critical, v.measurement_unit, ti.sort_order
                FROM platform_template_items ti
                JOIN platform_item_versions v ON v.id = ti.item_version_id
                JOIN platform_items i ON i.id = v.item_id
                JOIN platform_categories c ON c.id = i.category_id
                LEFT JOIN platform_template_categories tc
                       ON tc.template_version_id = ti.template_version_id
                      AND tc.category_id = c.id
                WHERE ti.template_version_id = ? AND ti.included = TRUE
                  AND (tc.id IS NULL OR tc.included = TRUE)
                ORDER BY COALESCE(tc.sort_order, c.sort_order), ti.sort_order, i.sort_order, i.stable_code
                """, (rs, i) -> new TemplateItemRow(
                rs.getString("item_version_id"), rs.getString("stable_code"),
                rs.getString("label"),
                rs.getString("category_id"), rs.getString("category_name"),
                rs.getBoolean("safety_critical"),
                rs.getString("measurement_unit"), rs.getInt("sort_order")), versionId);
    }

    public record ReviewEvidenceRow(
            String id,
            String itemCode,
            String type,
            String status,
            String mime,
            String storageKey,
            String captionEn,
            String captionAr,
            boolean customerVisible) {}

    public List<ReviewEvidenceRow> reviewEvidence(String jobId) {
        return jdbc.query(
                """
                SELECT id, item_code, type, status, mime, storage_key, caption_en, caption_ar,
                       customer_visible
                FROM platform_evidence_assets
                WHERE job_id = ? AND status = 'VERIFIED' AND deleted_at IS NULL
                ORDER BY captured_at, id
                """,
                (rs, i) ->
                        new ReviewEvidenceRow(
                                rs.getString("id"),
                                rs.getString("item_code"),
                                rs.getString("type"),
                                rs.getString("status"),
                                rs.getString("mime"),
                                rs.getString("storage_key"),
                                rs.getString("caption_en"),
                                rs.getString("caption_ar"),
                                rs.getBoolean("customer_visible")),
                jobId);
    }

    /**
     * R2-02: flips the customer sharing flag of one DOCUMENT evidence row.
     * Scoped by job so a caller with another tenant's evidence id updates
     * nothing; PHOTO/VIDEO are not shareable this way (their derivatives own
     * that decision). Returns the number of updated rows.
     */
    public int setEvidenceCustomerVisible(String jobId, String evidenceId, boolean visible) {
        return jdbc.update(
                """
                UPDATE platform_evidence_assets
                SET customer_visible = ?, updated_at = CURRENT_TIMESTAMP
                WHERE id = ? AND job_id = ? AND type = 'DOCUMENT' AND status = 'VERIFIED'
                  AND deleted_at IS NULL
                """,
                visible,
                evidenceId,
                jobId);
    }

    public record SubmissionRow(
            int revision,
            String snapshotJson,
            String snapshotHash,
            String submittedBy,
            LocalDateTime submittedAt) {}

    public List<SubmissionRow> submissions(String jobId) {
        return jdbc.query(
                "SELECT revision,snapshot_json,snapshot_hash,submitted_by,submitted_at FROM platform_job_submissions WHERE job_id=? ORDER BY revision DESC",
                (rs, n) ->
                        new SubmissionRow(
                                rs.getInt("revision"),
                                rs.getString("snapshot_json"),
                                rs.getString("snapshot_hash"),
                                rs.getString("submitted_by"),
                                dateTime(rs, "submitted_at")),
                jobId);
    }

    public record ReportSignatureRow(
            String signerName, LocalDateTime signedAt, String signatureHash, String storageKey) {}

    public Optional<ReportSignatureRow> reportSignature(String jobId) {
        return jdbc
                .query(
                        "SELECT signer_name,signed_at,signature_hash,storage_key FROM platform_job_signatures WHERE job_id=?",
                        (rs, n) ->
                                new ReportSignatureRow(
                                        rs.getString("signer_name"),
                                        dateTime(rs, "signed_at"),
                                        rs.getString("signature_hash"),
                                        rs.getString("storage_key")),
                        jobId)
                .stream()
                .findFirst();
    }

    public Optional<String> signatureKey(String jobId) {
        return jdbc
                .query(
                        "SELECT storage_key FROM platform_job_signatures WHERE job_id = ?",
                        (rs, i) -> rs.getString(1),
                        jobId)
                .stream()
                .findFirst();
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

    public java.util.Set<String> activeLinkJobIds(String workshopId, java.util.Set<String> jobIds) {
        if (jobIds.isEmpty()) return java.util.Set.of();
        var args = new ArrayList<Object>();
        args.add(workshopId);
        args.addAll(jobIds);
        return new java.util.HashSet<>(
                jdbc.queryForList(
                        "SELECT l.job_id FROM platform_public_links l JOIN platform_jobs j ON j.id=l.job_id WHERE j.workshop_id=? AND l.job_id IN ("
                                + String.join(
                                        ",", java.util.Collections.nCopies(jobIds.size(), "?"))
                                + ") AND l.status='ACTIVE' AND (l.expires_at IS NULL OR l.expires_at>UTC_TIMESTAMP(6))",
                        String.class,
                        args.toArray()));
    }

    public Optional<LinkRow> activeLink(String jobId) {
        return jdbc
                .query(
                        """
                        SELECT * FROM platform_public_links WHERE job_id = ? AND status = 'ACTIVE'
                          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP(6))
                        ORDER BY created_at DESC
                        """,
                        LINK_MAPPER,
                        jobId)
                .stream()
                .findFirst();
    }

    public Optional<LinkRow> lockLink(String linkId) {
        return jdbc
                .query(
                        "SELECT * FROM platform_public_links WHERE id=? FOR UPDATE",
                        LINK_MAPPER,
                        linkId)
                .stream()
                .findFirst();
    }

    public Optional<LinkRow> findLink(String linkId) {
        return jdbc.query("SELECT * FROM platform_public_links WHERE id = ?",
                LINK_MAPPER, linkId).stream().findFirst();
    }

    public String insertLink(String jobId, String reportVersionId, String tokenHash,
                             String encryptedToken, boolean pdfDownloadEnabled) {
        String id = UuidV7.generate().toString();
        jdbc.update(
                """
                INSERT INTO platform_public_links
                    (id, job_id, report_version_id, token_hash, token_encrypted, status,
                     pdf_download_enabled, activated_at, expires_at, created_at, updated_at, version)
                VALUES (?, ?, ?, ?, ?, 'ACTIVE', ?, ?, DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 30 DAY), ?, ?, 0)
                """,
                id,
                jobId,
                reportVersionId,
                tokenHash,
                encryptedToken,
                pdfDownloadEnabled,
                now(),
                now(),
                now());
        return id;
    }

    public void rotateLink(String linkId, String tokenHash, String encryptedToken) {
        jdbc.update(
                """
                UPDATE platform_public_links
                SET token_hash = ?, token_encrypted = ?, activated_at = ?,
                    expires_at = DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 30 DAY), updated_at = ?,
                    version = version + 1
                WHERE id = ?
                """,
                tokenHash,
                encryptedToken,
                now(),
                now(),
                linkId);
    }

    public void revokeLink(String linkId, String reason) {
        jdbc.update("""
                UPDATE platform_public_links
                SET status = 'REVOKED', revoked_at = ?, revocation_reason = ?, updated_at = ?,
                    version = version + 1
                WHERE id = ?
                """, now(), reason, now(), linkId);
    }

    public void revokeAllLinks(String jobId, String reason) {
        jdbc.update(
                """
                UPDATE platform_public_links
                SET status = 'REVOKED', revoked_at = ?, revocation_reason = ?, updated_at = ?,
                    version = version + 1
                WHERE job_id = ? AND status = 'ACTIVE'
                """,
                now(),
                reason,
                now(),
                jobId);
    }

    public void setPdfDownload(String linkId, boolean enabled) {
        jdbc.update("""
                UPDATE platform_public_links
                SET pdf_download_enabled = ?, updated_at = ?, version = version + 1
                WHERE id = ?
                """, enabled, now(), linkId);
    }

    /**
     * Re-points a link at a newer render revision (REC-12 language
     * regeneration). The previous version row and its stored PDF stay
     * untouched; only the link's served version moves forward.
     */
    public void updateLinkReportVersion(String linkId, String reportVersionId) {
        jdbc.update("""
                UPDATE platform_public_links
                SET report_version_id = ?, updated_at = ?, version = version + 1
                WHERE id = ?
                """, reportVersionId, now(), linkId);
    }

    // ------------------------------------------------------------ documents

    public List<DocumentTypeRow> activeDocumentTypes() {
        return jdbc.query("""
                SELECT d.code, d.name AS name_en,
                       (SELECT body FROM content_translation pt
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
                       (SELECT body FROM content_translation pt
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
                       (SELECT body FROM content_translation pt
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
                       (SELECT body FROM content_translation pt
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
                       (SELECT body FROM content_translation pt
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

    private NotificationRow mapNotification(java.sql.ResultSet rs, int rowNum)
            throws java.sql.SQLException {
        return new NotificationRow(
                rs.getString("id"),
                rs.getString("workshop_id"),
                rs.getString("user_id"),
                rs.getString("type"),
                rs.getString("payload_json"),
                dateTime(rs, "read_at"),
                dateTime(rs, "created_at"));
    }

    public List<NotificationRow> notifications(String workshopId, String userId,
                                               boolean unreadOnly) {
        String sql = unreadOnly
                ? "SELECT * FROM platform_notifications WHERE workshop_id = ? AND user_id = ? "
                        + "AND read_at IS NULL ORDER BY created_at DESC, id DESC LIMIT 100"
                : "SELECT * FROM platform_notifications WHERE workshop_id = ? AND user_id = ? "
                        + "ORDER BY created_at DESC, id DESC LIMIT 100";
        return jdbc.query(sql, this::mapNotification, workshopId, userId);
    }

    public List<NotificationRow> notificationsPage(String workshopId, String userId,
                                                   boolean unreadOnly, int page, int size) {
        String sql = unreadOnly
                ? "SELECT * FROM platform_notifications WHERE workshop_id = ? AND user_id = ? "
                        + "AND read_at IS NULL ORDER BY created_at DESC, id DESC LIMIT ? OFFSET ?"
                : "SELECT * FROM platform_notifications WHERE workshop_id = ? AND user_id = ? "
                        + "ORDER BY created_at DESC, id DESC LIMIT ? OFFSET ?";
        int offset = page * size;
        return jdbc.query(sql, this::mapNotification, workshopId, userId, size, offset);
    }

    public long countNotifications(String workshopId, String userId, boolean unreadOnly) {
        String sql = unreadOnly
                ? "SELECT COUNT(*) FROM platform_notifications WHERE workshop_id = ? AND user_id = ? "
                        + "AND read_at IS NULL"
                : "SELECT COUNT(*) FROM platform_notifications WHERE workshop_id = ? AND user_id = ?";
        Long count = jdbc.queryForObject(sql, Long.class, workshopId, userId);
        return count == null ? 0L : count;
    }

    public Optional<NotificationRow> notification(String workshopId, String userId, String id) {
        return jdbc.query("""
                SELECT * FROM platform_notifications
                WHERE id = ? AND workshop_id = ? AND user_id = ?
                """, this::mapNotification, id, workshopId, userId).stream().findFirst();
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

    private final RowMapper<JobRow> JOB_MAPPER =
            (rs, i) ->
                    new JobRow(
                            rs.getString("id"),
                            rs.getString("workshop_id"),
                            rs.getString("reference"),
                            rs.getString("status"),
                            rs.getString("review_status"),
                            rs.getString("publication_status"),
                            rs.getString("template_version_id"),
                            rs.getString("assigned_technician_id"),
                            decrypt(rs.getString("customer_name")),
                            decrypt(rs.getString("customer_phone")),
                            decrypt(rs.getString("customer_email")),
                            decrypt(rs.getString("vehicle_vin")),
                            rs.getString("vehicle_make"),
                            rs.getString("vehicle_model"),
                            nullableInt(rs, "vehicle_year"),
                            decrypt(rs.getString("vehicle_plate")),
                            nullableInt(rs, "odometer_value"),
                            rs.getString("odometer_unit"),
                            rs.getString("transmission"),
                            rs.getString("fuel_type"),
                            rs.getString("preferred_language"),
                            dateTime(rs, "scheduled_at"),
                            dateTime(rs, "started_at"),
                            dateTime(rs, "completed_at"),
                            dateTime(rs, "approved_at"),
                            dateTime(rs, "published_at"),
                            dateTime(rs, "cancelled_at"),
                            rs.getString("approved_by"),
                            rs.getString("cancelled_by"),
                            rs.getString("cancel_reason"),
                            nullableInt(rs, "score"),
                            rs.getString("grade_code"),
                            rs.getBoolean("safety_cap_applied"),
                            rs.getString("safety_cap_reason"),
                            rs.getBoolean("consent_granted"),
                            rs.getBoolean("signature_present"),
                            rs.getString("created_by"),
                            dateTime(rs, "created_at"),
                            dateTime(rs, "updated_at"),
                            rs.getInt("version"),
                            nullableInt(rs, "duration_minutes"),
                            dateTime(rs, "acknowledged_at"),
                            dateTime(rs, "closed_at"),
                            rs.getString("source"));

    private final RowMapper<TemplateVersionRow> TEMPLATE_VERSION_MAPPER = (rs, i) ->
            new TemplateVersionRow(
                    rs.getString("version_id"), rs.getString("template_id"),
                    rs.getString("code"), rs.getString("scope"), rs.getString("name"),
                    rs.getInt("version_no"), rs.getString("status"),
                    rs.getString("template_status"));

    private final RowMapper<LinkRow> LINK_MAPPER =
            (rs, i) ->
                    new LinkRow(
                            rs.getString("id"),
                            rs.getString("job_id"),
                            rs.getString("report_version_id"),
                            rs.getString("token_hash"),
                            rs.getString("token_encrypted"),
                            "ACTIVE".equals(rs.getString("status"))
                                            && dateTime(rs, "expires_at") != null
                                            && !dateTime(rs, "expires_at").isAfter(now())
                                    ? "REVOKED"
                                    : rs.getString("status"),
                            rs.getBoolean("pdf_download_enabled"),
                            dateTime(rs, "activated_at"),
                            dateTime(rs, "revoked_at"),
                            rs.getString("revocation_reason"));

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

