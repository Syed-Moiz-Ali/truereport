package com.truereport.dataprivacy;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.shared.time.InstantTimes;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

/**
 * M6-09: builds one organisation's export bundle (M6-scale-ops §E: org/brands/
 * users/jobs CSV+JSON, evidence files manifest + files, invoices). Every query
 * is scoped to the organisation's branches or id, so another organisation's
 * rows can never leak in (the isolation test pins that with two orgs).
 *
 * <p>Customer PII is decrypted for the org owner's export - that is the point
 * of a data-subject export - and the bundle is delivered only through the
 * short-lived, single-use link. Credentials are never exported: no password
 * hash, TOTP secret, refresh token or API key appears in any file.
 */
@Component
public class OrgDataExportBundle {

    private static final Logger log = LoggerFactory.getLogger(OrgDataExportBundle.class);

    private final JdbcTemplate jdbc;
    private final ObjectStorage storage;
    private final PiiCipher pii;
    private final ObjectMapper objectMapper;

    public OrgDataExportBundle(JdbcTemplate jdbc, ObjectStorage storage, PiiCipher pii,
                               ObjectMapper objectMapper) {
        this.jdbc = jdbc;
        this.storage = storage;
        this.pii = pii;
        this.objectMapper = objectMapper;
    }

    public record Bundle(byte[] content, int entries) {
    }

    public Bundle build(UUID organisationId) {
        String orgHex = hex(organisationId);
        Map<String, byte[]> entries = new LinkedHashMap<>();

        List<String> branchIds = jdbc.queryForList(
                "SELECT HEX(id) FROM workshops WHERE organisation_id = UNHEX(?) ORDER BY name",
                String.class, orgHex).stream().map(OrgDataExportBundle::dashed).toList();

        entries.put("README.txt", readme().getBytes(StandardCharsets.UTF_8));
        entries.put("organisation.json", organisationJson(orgHex));
        entries.put("branches.csv", branchesCsv(orgHex));
        entries.put("users.csv", usersCsv(orgHex, branchIds));
        entries.put("jobs.csv", jobsCsv(branchIds));
        entries.put("report-snapshots.jsonl", reportSnapshotsJsonl(branchIds));
        entries.put("evidence-manifest.csv", evidence(branchIds, entries));
        entries.put("invoices.csv", invoicesCsv(orgHex));
        entries.put("invoice-lines.csv", invoiceLinesCsv(orgHex));

        byte[] zip = zip(entries);
        return new Bundle(zip, entries.size());
    }

    private String readme() {
        return """
                TrueReport organisation data export
                ===================================
                Generated at: %s

                Files
                -----
                organisation.json        organisation profile and retention settings
                branches.csv             branches (workshops) of the organisation
                users.csv                organisation and branch members (no credentials)
                jobs.csv                 job metadata with customer/vehicle data decrypted
                report-snapshots.jsonl   immutable report snapshots (one JSON object per line)
                evidence-manifest.csv    evidence metadata; files under evidence/ when available
                invoices.csv             invoice headers
                invoice-lines.csv        invoice line items

                The bundle is delivered through a single-use link that expires shortly
                after it is issued. Deleted-org data in backups persists until the
                backup rotation window passes.
                """.formatted(InstantTimes.formatUtc(LocalDateTime.now(ZoneOffset.UTC)));
    }

    private byte[] organisationJson(String orgHex) {
        Map<String, Object> row = jdbc.queryForMap("""
                SELECT HEX(id) AS id, name, slug, status, timezone, contact_email,
                       billing_email, enabled_languages, default_language, brand_name,
                       primary_color, accent_color, support_email, retention_days,
                       evidence_retention_days, retention_hold, created_at, updated_at
                FROM organisations WHERE id = UNHEX(?)
                """, orgHex);
        Map<String, Object> json = new LinkedHashMap<>();
        json.put("id", dashed(String.valueOf(row.get("id"))));
        json.put("name", row.get("name"));
        json.put("slug", row.get("slug"));
        json.put("status", row.get("status"));
        json.put("timezone", row.get("timezone"));
        json.put("contactEmail", row.get("contact_email"));
        json.put("billingEmail", row.get("billing_email"));
        json.put("enabledLanguages", row.get("enabled_languages"));
        json.put("defaultLanguage", row.get("default_language"));
        json.put("brandName", row.get("brand_name"));
        json.put("primaryColor", row.get("primary_color"));
        json.put("accentColor", row.get("accent_color"));
        json.put("supportEmail", row.get("support_email"));
        json.put("retentionDays", row.get("retention_days"));
        json.put("evidenceRetentionDays", row.get("evidence_retention_days"));
        json.put("retentionHold", row.get("retention_hold"));
        json.put("createdAt", time(row.get("created_at")));
        json.put("updatedAt", time(row.get("updated_at")));
        try {
            return objectMapper.writerWithDefaultPrettyPrinter().writeValueAsBytes(json);
        } catch (IOException exception) {
            throw new IllegalStateException("Cannot serialize organisation export", exception);
        }
    }

    private byte[] branchesCsv(String orgHex) {
        StringBuilder csv = new StringBuilder("branchId,name,status,timezone,contactEmail,createdAt\n");
        jdbc.query("""
                SELECT HEX(id) AS id, name, status, timezone, contact_email, created_at
                FROM workshops WHERE organisation_id = UNHEX(?) ORDER BY name
                """, rs -> {
            csv.append(csv(dashed(rs.getString("id")))).append(',')
                    .append(csv(rs.getString("name"))).append(',')
                    .append(csv(rs.getString("status"))).append(',')
                    .append(csv(rs.getString("timezone"))).append(',')
                    .append(csv(rs.getString("contact_email"))).append(',')
                    .append(csv(InstantTimes.formatUtc(
                            rs.getObject("created_at", LocalDateTime.class))))
                    .append('\n');
        }, orgHex);
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    private byte[] usersCsv(String orgHex, List<String> branchIds) {
        Map<String, String[]> base = new LinkedHashMap<>();
        Map<String, List<String>> roles = new LinkedHashMap<>();
        jdbc.query("""
                SELECT HEX(u.id) AS id, u.email, u.display_name, u.status, om.org_role
                FROM organisation_memberships om
                JOIN users u ON u.id = om.user_id
                WHERE om.organisation_id = UNHEX(?) AND om.status = 'ACTIVE'
                ORDER BY u.email
                """, rs -> {
            String id = dashed(rs.getString("id"));
            base.putIfAbsent(id, new String[]{rs.getString("email"),
                    rs.getString("display_name"), rs.getString("status")});
            roles.computeIfAbsent(id, key -> new ArrayList<>())
                    .add("ORG:" + rs.getString("org_role"));
        }, orgHex);
        for (List<String> chunk : chunks(branchIds)) {
            jdbc.query("""
                    SELECT HEX(u.id) AS id, u.email, u.display_name, u.status,
                           wm.member_role, HEX(wm.workshop_id) AS workshop_id
                    FROM workshop_memberships wm
                    JOIN users u ON u.id = wm.user_id
                    WHERE wm.workshop_id IN (%s) AND wm.status = 'ACTIVE'
                    ORDER BY u.email
                    """.formatted(binaryPlaceholders(chunk.size())), rs -> {
                String id = dashed(rs.getString("id"));
                base.putIfAbsent(id, new String[]{rs.getString("email"),
                        rs.getString("display_name"), rs.getString("status")});
                roles.computeIfAbsent(id, key -> new ArrayList<>())
                        .add("BRANCH:" + dashed(rs.getString("workshop_id")) + ":"
                                + rs.getString("member_role"));
            }, chunk.toArray());
        }
        StringBuilder csv = new StringBuilder("userId,email,displayName,status,roles\n");
        base.forEach((id, values) -> csv.append(csv(id)).append(',')
                .append(csv(values[0])).append(',')
                .append(csv(values[1])).append(',')
                .append(csv(values[2])).append(',')
                .append(csv(String.join(";", roles.getOrDefault(id, List.of()))))
                .append('\n'));
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    private byte[] jobsCsv(List<String> branchIds) {
        StringBuilder csv = new StringBuilder(
                "jobId,reference,status,reviewStatus,publicationStatus,customerName,"
                        + "customerPhone,customerEmail,vehicleVin,vehicleMake,vehicleModel,"
                        + "vehicleYear,vehiclePlate,score,gradeCode,createdAt,completedAt,"
                        + "publishedAt\n");
        for (List<String> chunk : chunks(branchIds)) {
            jdbc.query("""
                    SELECT id, reference, status, review_status, publication_status,
                           customer_name, customer_phone, customer_email, vehicle_vin,
                           vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                           score, grade_code, created_at, completed_at, published_at
                    FROM platform_jobs WHERE workshop_id IN (%s) ORDER BY created_at
                    """.formatted(placeholders(chunk.size())), rs -> {
                csv.append(csv(rs.getString("id"))).append(',')
                        .append(csv(rs.getString("reference"))).append(',')
                        .append(csv(rs.getString("status"))).append(',')
                        .append(csv(rs.getString("review_status"))).append(',')
                        .append(csv(rs.getString("publication_status"))).append(',')
                        .append(csv(decrypt(rs.getString("customer_name")))).append(',')
                        .append(csv(decrypt(rs.getString("customer_phone")))).append(',')
                        .append(csv(decrypt(rs.getString("customer_email")))).append(',')
                        .append(csv(decrypt(rs.getString("vehicle_vin")))).append(',')
                        .append(csv(rs.getString("vehicle_make"))).append(',')
                        .append(csv(rs.getString("vehicle_model"))).append(',')
                        .append(csv(rs.getObject("vehicle_year"))).append(',')
                        .append(csv(decrypt(rs.getString("vehicle_plate")))).append(',')
                        .append(csv(rs.getObject("score"))).append(',')
                        .append(csv(rs.getString("grade_code"))).append(',')
                        .append(csv(time(rs.getObject("created_at")))).append(',')
                        .append(csv(time(rs.getObject("completed_at")))).append(',')
                        .append(csv(time(rs.getObject("published_at"))))
                        .append('\n');
            }, chunk.toArray());
        }
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    private byte[] reportSnapshotsJsonl(List<String> branchIds) {
        StringBuilder jsonl = new StringBuilder();
        for (List<String> chunk : chunks(branchIds)) {
            jdbc.query("""
                    SELECT rv.id, rv.job_id, rv.version_no, rv.snapshot_json, rv.created_at
                    FROM platform_report_versions rv
                    JOIN platform_jobs j ON j.id = rv.job_id
                    WHERE j.workshop_id IN (%s)
                    ORDER BY rv.created_at, rv.version_no
                    """.formatted(placeholders(chunk.size())), rs -> {
                Map<String, Object> line = new LinkedHashMap<>();
                line.put("id", rs.getString("id"));
                line.put("jobId", rs.getString("job_id"));
                line.put("versionNo", rs.getInt("version_no"));
                line.put("createdAt", time(rs.getObject("created_at")));
                line.put("snapshot", jsonOrText(rs.getString("snapshot_json")));
                try {
                    jsonl.append(objectMapper.writeValueAsString(line)).append('\n');
                } catch (IOException exception) {
                    throw new IllegalStateException("Cannot serialize report snapshot", exception);
                }
            }, chunk.toArray());
        }
        return jsonl.toString().getBytes(StandardCharsets.UTF_8);
    }

    private byte[] evidence(List<String> branchIds, Map<String, byte[]> entries) {
        StringBuilder csv = new StringBuilder(
                "evidenceId,jobId,itemCode,type,status,mime,bytes,sha256,capturedAt,"
                        + "fileIncluded,bundlePath\n");
        for (List<String> chunk : chunks(branchIds)) {
            jdbc.query("""
                    SELECT ea.id, ea.job_id, ea.item_code, ea.type, ea.status, ea.mime,
                           ea.bytes, ea.sha256, ea.captured_at, ea.storage_key
                    FROM platform_evidence_assets ea
                    JOIN platform_jobs j ON j.id = ea.job_id
                    WHERE j.workshop_id IN (%s) AND ea.deleted_at IS NULL
                    ORDER BY ea.captured_at
                    """.formatted(placeholders(chunk.size())), rs -> {
                String id = rs.getString("id");
                String storageKey = rs.getString("storage_key");
                String bundlePath = "";
                boolean included = false;
                if (storageKey != null && !storageKey.isBlank()) {
                    try {
                        byte[] content = storage.get(storageKey);
                        bundlePath = "evidence/" + safe(id) + "/" + safe(fileName(storageKey));
                        entries.put(bundlePath, content);
                        included = true;
                    } catch (RuntimeException exception) {
                        log.debug("Evidence file unavailable for export: {}", id);
                    }
                }
                csv.append(csv(id)).append(',')
                        .append(csv(rs.getString("job_id"))).append(',')
                        .append(csv(rs.getString("item_code"))).append(',')
                        .append(csv(rs.getString("type"))).append(',')
                        .append(csv(rs.getString("status"))).append(',')
                        .append(csv(rs.getString("mime"))).append(',')
                        .append(csv(rs.getObject("bytes"))).append(',')
                        .append(csv(rs.getString("sha256"))).append(',')
                        .append(csv(time(rs.getObject("captured_at")))).append(',')
                        .append(included).append(',')
                        .append(csv(bundlePath))
                        .append('\n');
            }, chunk.toArray());
        }
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    private byte[] invoicesCsv(String orgHex) {
        StringBuilder csv = new StringBuilder(
                "invoiceId,number,status,subtotalMinor,vatMinor,totalMinor,currency,"
                        + "periodStart,periodEnd,issuedAt,paidAt\n");
        jdbc.query("""
                SELECT HEX(id) AS id, number, status, subtotal_minor, vat_minor,
                       total_minor, currency, period_start, period_end, issued_at, paid_at
                FROM invoices WHERE organisation_id = UNHEX(?) ORDER BY created_at
                """, rs -> {
            csv.append(csv(dashed(rs.getString("id")))).append(',')
                    .append(csv(rs.getString("number"))).append(',')
                    .append(csv(rs.getString("status"))).append(',')
                    .append(csv(rs.getObject("subtotal_minor"))).append(',')
                    .append(csv(rs.getObject("vat_minor"))).append(',')
                    .append(csv(rs.getObject("total_minor"))).append(',')
                    .append(csv(rs.getString("currency"))).append(',')
                    .append(csv(rs.getObject("period_start"))).append(',')
                    .append(csv(rs.getObject("period_end"))).append(',')
                    .append(csv(time(rs.getObject("issued_at")))).append(',')
                    .append(csv(time(rs.getObject("paid_at"))))
                    .append('\n');
        }, orgHex);
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    private byte[] invoiceLinesCsv(String orgHex) {
        StringBuilder csv = new StringBuilder(
                "invoiceId,lineId,description,quantity,unitAmountMinor,lineTotalMinor,kind\n");
        jdbc.query("""
                SELECT HEX(l.invoice_id) AS invoice_id, HEX(l.id) AS id, l.description,
                       l.quantity, l.unit_amount_minor, l.line_total_minor, l.kind
                FROM invoice_lines l
                JOIN invoices i ON i.id = l.invoice_id
                WHERE i.organisation_id = UNHEX(?) ORDER BY i.created_at, l.id
                """, rs -> {
            csv.append(csv(dashed(rs.getString("invoice_id")))).append(',')
                    .append(csv(dashed(rs.getString("id")))).append(',')
                    .append(csv(rs.getString("description"))).append(',')
                    .append(csv(rs.getObject("quantity"))).append(',')
                    .append(csv(rs.getObject("unit_amount_minor"))).append(',')
                    .append(csv(rs.getObject("line_total_minor"))).append(',')
                    .append(csv(rs.getString("kind")))
                    .append('\n');
        }, orgHex);
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    // ---------------------------------------------------------------- helpers

    private String decrypt(String stored) {
        if (stored == null || stored.isEmpty()) {
            return stored;
        }
        try {
            return pii.decrypt(stored);
        } catch (RuntimeException exception) {
            // Legacy rows may hold plaintext; never fail the whole export over one value.
            return stored;
        }
    }

    private Object jsonOrText(String value) {
        if (value == null) {
            return null;
        }
        try {
            return objectMapper.readTree(value);
        } catch (IOException exception) {
            return value;
        }
    }

    private static byte[] zip(Map<String, byte[]> entries) {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (ZipOutputStream zip = new ZipOutputStream(out)) {
            for (Map.Entry<String, byte[]> entry : entries.entrySet()) {
                zip.putNextEntry(new ZipEntry(entry.getKey()));
                zip.write(entry.getValue());
                zip.closeEntry();
            }
        } catch (IOException exception) {
            throw new IllegalStateException("Cannot build export bundle", exception);
        }
        return out.toByteArray();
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

    private static String placeholders(int count) {
        return String.join(",", Collections.nCopies(count, "?"));
    }

    /** Placeholders for BINARY(16) columns fed dashed UUID strings. */
    private static String binaryPlaceholders(int count) {
        return String.join(",", Collections.nCopies(count, "UNHEX(REPLACE(?, '-', ''))"));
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

    private static String time(Object value) {
        return value instanceof LocalDateTime dateTime
                ? InstantTimes.formatUtc(dateTime) : value == null ? null : value.toString();
    }

    private static String fileName(String key) {
        int slash = key.lastIndexOf('/');
        return slash < 0 ? key : key.substring(slash + 1);
    }

    private static String safe(String value) {
        return value.replaceAll("[^A-Za-z0-9._-]", "_");
    }

    private static String csv(Object value) {
        if (value == null) {
            return "";
        }
        String text = value.toString();
        if (text.contains(",") || text.contains("\"")
                || text.contains("\n") || text.contains("\r")) {
            return "\"" + text.replace("\"", "\"\"") + "\"";
        }
        return text;
    }
}
