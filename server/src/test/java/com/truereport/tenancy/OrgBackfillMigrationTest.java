package com.truereport.tenancy;

import com.truereport.support.HermeticMysql;
import db.migration.V163__Org_backfill;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * M1-04 backfill proof (isolated schema, same pattern as MigrationIntegrityTest):
 * migrate to V160, seed a pre-existing two(+)-workshop world, migrate to latest
 * (V161 expand + V162 columns + V163 Java backfill) and assert §G.8 exactly.
 */
class OrgBackfillMigrationTest {
    private String server;
    private String user;
    private String password;

    // Fixed workshop ids (dashed form is how platform_jobs.workshop_id stores them).
    private static final UUID WS_A = UUID.fromString("11111111-1111-7111-8111-111111111111");
    private static final UUID WS_B = UUID.fromString("22222222-2222-7222-8222-222222222222");
    private static final UUID WS_C = UUID.fromString("33333333-3333-7333-8333-333333333333");
    private static final UUID WS_D = UUID.fromString("44444444-4444-7444-8444-444444444444");
    private static final UUID WS_E = UUID.fromString("55555555-5555-7555-8555-555555555555");
    private static final UUID WS_F = UUID.fromString("66666666-6666-7666-8666-666666666666");
    private static UUID userId(int n) {
        return UUID.fromString("00000000-0000-7000-8000-00000000000" + n);
    }

    @BeforeEach
    void resolveConnection() {
        var container = HermeticMysql.container();
        if (container.isPresent()) {
            server = HermeticMysql.rootJdbcUrl(container.get());
            user = container.get().getUsername();
            password = container.get().getPassword();
            return;
        }
        String envPassword = System.getenv("MIGRATION_TEST_PASSWORD");
        Assumptions.assumeTrue(envPassword != null && !envPassword.isBlank(),
                "OrgBackfillMigrationTest disabled: no Docker (hermetic container) "
                        + "and no MIGRATION_TEST_PASSWORD env");
        server = System.getenv()
                .getOrDefault("MIGRATION_TEST_SERVER_URL", "jdbc:mysql://localhost:3306/");
        user = System.getenv().getOrDefault("MIGRATION_TEST_USER", "root");
        password = envPassword;
    }

    interface Check {
        void run(String url) throws Exception;
    }

    void isolated(Check check) throws Exception {
        String schema = "truereport_qa_migration_" + UUID.randomUUID().toString().replace("-", "");
        boolean created = false;
        try (var connection = DriverManager.getConnection(server, user, password);
                var statement = connection.createStatement()) {
            statement.execute(
                    "CREATE DATABASE "
                            + schema
                            + " CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
            created = true;
            check.run(
                    server
                            + schema
                            + "?allowPublicKeyRetrieval=true&useSSL=false&serverTimezone=UTC");
        } finally {
            if (created) {
                if (!schema.matches("truereport_qa_migration_[a-f0-9]{32}")) {
                    throw new IllegalStateException("Unsafe test schema");
                }
                try (var connection = DriverManager.getConnection(server, user, password);
                        var statement = connection.createStatement()) {
                    statement.execute("DROP DATABASE " + schema);
                }
            }
        }
    }

    Flyway flyway(String url, String target) {
        var config =
                Flyway.configure()
                        .dataSource(url, user, password)
                        .locations("classpath:db/migration", "classpath:db/migration-mysql");
        if (target != null) config.target(MigrationVersion.fromVersion(target));
        return config.load();
    }

    private static byte[] bytes(UUID id) {
        java.nio.ByteBuffer buf = java.nio.ByteBuffer.allocate(16);
        buf.putLong(id.getMostSignificantBits());
        buf.putLong(id.getLeastSignificantBits());
        return buf.array();
    }

    private void seed(Statement sql) throws Exception {
        // Users: 1 ownerA (primary admin of A), 2 adminA2 (non-primary admin of A),
        // 3 techA (technician of A), 4 platformAdmin (platform_admin=true, primary of B),
        // 5 deactivatedOwner (primary admin of C, DISABLED membership).
        for (int n = 1; n <= 6; n++) {
            var u = userId(n);
            boolean platform = n == 4;
            try (var ps = sql.getConnection().prepareStatement(
                    "INSERT INTO users(id,email,email_normalized,password_hash,display_name,status,platform_admin,created_at,updated_at,version)"
                            + " VALUES (?,?,?,?,?,'ACTIVE',?,UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)")) {
                ps.setBytes(1, bytes(u));
                ps.setString(2, "user" + n + "@example.test");
                ps.setString(3, "USER" + n + "@EXAMPLE.TEST");
                ps.setString(4, "hash");
                ps.setString(5, "User " + n);
                ps.setBoolean(6, platform);
                ps.executeUpdate();
            }
        }
        workshop(sql, WS_A, "Alpha Motors", "ACTIVE", "Europe/Berlin", "a@alpha.test", "2026-01-01 00:00:00");
        // B: DISABLED, same name as A (slug collision -> -2), invalid timezone.
        workshop(sql, WS_B, "Alpha Motors", "DISABLED", "Not/AZone", null, "2026-01-02 00:00:00");
        // C: diacritics + punctuation in name.
        workshop(sql, WS_C, "Café Münchën & Söhne!!", "ACTIVE", "Asia/Dubai", null, "2026-01-03 00:00:00");
        // D: no primary admin at all (only a non-primary admin, user 6).
        workshop(sql, WS_D, "Delta Point", "ACTIVE", "Asia/Dubai", null, "2026-01-04 00:00:00");
        // E/F: >120-char slugified names with a collision (suffix must fit VARCHAR(120)).
        String longName = "Workshop " + "Longname".repeat(20);
        workshop(sql, WS_E, longName, "ACTIVE", "Asia/Dubai", null, "2026-01-05 00:00:00");
        workshop(sql, WS_F, longName, "ACTIVE", "Asia/Dubai", null, "2026-01-06 00:00:00");

        membership(sql, WS_A, userId(1), "WORKSHOP_ADMIN", true, "ACTIVE");
        membership(sql, WS_A, userId(2), "WORKSHOP_ADMIN", false, "ACTIVE");
        membership(sql, WS_A, userId(3), "TECHNICIAN", false, "ACTIVE");
        membership(sql, WS_B, userId(4), "WORKSHOP_ADMIN", true, "ACTIVE");
        membership(sql, WS_C, userId(5), "WORKSHOP_ADMIN", true, "DISABLED");
        membership(sql, WS_D, userId(6), "WORKSHOP_ADMIN", false, "ACTIVE");
    }

    private void workshop(Statement sql, UUID id, String name, String status, String tz,
            String contact, String created) throws Exception {
        try (var ps = sql.getConnection().prepareStatement(
                "INSERT INTO workshops(id,name,status,branch_name,timezone,contact_email,created_at,updated_at,version)"
                        + " VALUES (?,?,?,?,?,?,?,UTC_TIMESTAMP(),0)")) {
            ps.setBytes(1, bytes(id));
            ps.setString(2, name);
            ps.setString(3, status);
            ps.setString(4, name);
            ps.setString(5, tz);
            ps.setString(6, contact);
            ps.setTimestamp(7, java.sql.Timestamp.valueOf(created));
            ps.executeUpdate();
        }
    }

    private void membership(Statement sql, UUID ws, UUID user, String role, boolean primary,
            String status) throws Exception {
        try (var ps = sql.getConnection().prepareStatement(
                "INSERT INTO workshop_memberships(id,workshop_id,user_id,member_role,status,is_primary,created_at,updated_at,version)"
                        + " VALUES (?,?,?,?,?,?,UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)")) {
            ps.setBytes(1, bytes(UUID.randomUUID()));
            ps.setBytes(2, bytes(ws));
            ps.setBytes(3, bytes(user));
            ps.setString(4, role);
            ps.setString(5, status);
            ps.setBoolean(6, primary);
            ps.executeUpdate();
        }
    }

    private void job(Statement sql, String id, UUID workshopId) throws Exception {
        sql.executeUpdate(
                "INSERT INTO platform_jobs(id,workshop_id,reference,status,review_status,publication_status,template_version_id,customer_name,customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,vehicle_plate,odometer_value,odometer_unit,transmission,fuel_type,consent_granted,created_by,created_at,updated_at) VALUES ('"
                        + id + "','" + workshopId + "','" + id + "','DRAFT','NOT_SUBMITTED','UNPUBLISHED','template-version','fixture','fixture','fixture','Toyota','Yaris',2022,'fixture',100,'KM','AUTOMATIC','PETROL',false,'qa',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    @Test
    void backfillCreatesOneOrgPerWorkshopWithOwnerSlugAndReportRules() throws Exception {
        isolated(url -> {
            flyway(url, "160").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seed(sql);
                sql.executeUpdate(
                        "INSERT INTO platform_templates(id,code,name,status,scope,created_at,updated_at) VALUES ('template','MIGRATION-QA','Migration QA','ACTIVE','PLATFORM',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                sql.executeUpdate(
                        "INSERT INTO platform_template_versions(id,template_id,version_no,status,created_at,updated_at) VALUES ('template-version','template',1,'PUBLISHED',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
                job(sql, "job-a1", WS_A);
                job(sql, "job-a2", WS_A);
                job(sql, "job-b1", WS_B);
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();

            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                // Exactly one org per workshop (A,B,C,D,E,F).
                assertEquals(6, count(sql, "SELECT COUNT(*) FROM organisations"));
                assertEquals(6, count(sql, "SELECT COUNT(*) FROM workshops WHERE organisation_id IS NOT NULL"));

                // Slugs: A base, B collision suffix, C diacritic-stripped.
                assertEquals("alpha-motors", slugFor(conn, WS_A));
                assertEquals("alpha-motors-2", slugFor(conn, WS_B));
                assertEquals("cafe-munchen-sohne", slugFor(conn, WS_C));
                assertEquals("delta-point", slugFor(conn, WS_D));
                // Long-name collisions: both slugs fit VARCHAR(120), are unique, F is suffixed.
                String slugE = slugFor(conn, WS_E);
                String slugF = slugFor(conn, WS_F);
                assertTrue(slugE.length() <= 120, "slug E too long: " + slugE.length());
                assertTrue(slugF.length() <= 120, "slug F too long: " + slugF.length());
                assertNotEquals(slugE, slugF);
                assertTrue(slugF.endsWith("-2"), "slug F must carry the collision suffix: " + slugF);

                // Status + timezone rules.
                assertEquals("ACTIVE", orgField(conn, WS_A, "status"));
                assertEquals("DISABLED", orgField(conn, WS_B, "status"));
                assertEquals("Europe/Berlin", orgField(conn, WS_A, "timezone"));
                assertEquals("Asia/Dubai", orgField(conn, WS_B, "timezone"));
                assertEquals("a@alpha.test", orgField(conn, WS_A, "contact_email"));

                // Owner only: primary ACTIVE WORKSHOP_ADMIN of A.
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM organisation_memberships om"
                                + " JOIN organisations o ON o.id = om.organisation_id"
                                + " JOIN workshops w ON w.organisation_id = o.id"
                                + " WHERE w.id = X'" + hex(WS_A) + "' AND om.org_role='ORG_OWNER' AND om.is_primary = 1"
                                + " AND om.user_id = X'" + hex(userId(1)) + "'"));
                // Non-primary admin, technician, platform admin, deactivated primary: no org membership.
                assertEquals(0, count(sql,
                        "SELECT COUNT(*) FROM organisation_memberships WHERE user_id IN (X'" + hex(userId(2))
                                + "',X'" + hex(userId(3)) + "',X'" + hex(userId(4)) + "',X'" + hex(userId(5)) + "')"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM organisation_memberships"));

                // Jobs populated from their workshop's org (dashed string form).
                assertEquals(2, count(sql,
                        "SELECT COUNT(*) FROM platform_jobs WHERE workshop_id='" + WS_A
                                + "' AND organisation_id='" + orgUuid(conn, WS_A) + "'"));
                assertEquals(1, count(sql,
                        "SELECT COUNT(*) FROM platform_jobs WHERE workshop_id='" + WS_B
                                + "' AND organisation_id='" + orgUuid(conn, WS_B) + "'"));

                // Report rows + warnings.
                assertEquals(6, count(sql, "SELECT COUNT(*) FROM org_backfill_report"));
                assertTrue(warningsContain(sql, WS_B, "invalid timezone"));
                assertTrue(warningsContain(sql, WS_B, "platform"));
                assertTrue(warningsContain(sql, WS_C, "deactivated"));
                assertTrue(warningsContain(sql, WS_D, "no primary"));
                assertTrue(warningsContain(sql, WS_B, "slug collision"));

                // Idempotent: re-running the backfill logic directly duplicates nothing.
                V163__Org_backfill.backfill(conn);
                assertEquals(6, count(sql, "SELECT COUNT(*) FROM organisations"));
                assertEquals(6, count(sql, "SELECT COUNT(*) FROM org_backfill_report"));
                assertEquals(6, count(sql, "SELECT COUNT(*) FROM workshops WHERE organisation_id IS NOT NULL"));
                assertEquals(1, count(sql, "SELECT COUNT(*) FROM organisation_memberships"));
            }
        });
    }

    @Test
    void enforceAppliesAfterBackfillAndRejectsNullOrganisationInserts() throws Exception {
        isolated(url -> {
            flyway(url, "160").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seed(sql);
                seedJobTemplates(sql);
                job(sql, "job-a1", WS_A);
            }
            flyway(url, null).migrate();
            flyway(url, null).validate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                assertEquals(6, count(sql, "SELECT COUNT(*) FROM organisations"));
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM workshops WHERE organisation_id IS NULL"));
                assertEquals(0, count(sql, "SELECT COUNT(*) FROM platform_jobs WHERE organisation_id IS NULL"));
                // NOT NULL enforced on both tables.
                assertThrows(java.sql.SQLException.class, () -> {
                    try (var ps = conn.prepareStatement(
                            "INSERT INTO workshops(id,name,status,timezone,created_at,updated_at,version)"
                                    + " VALUES (?,?,?,?,UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)")) {
                        ps.setBytes(1, bytes(UUID.randomUUID()));
                        ps.setString(2, "No Org Workshop");
                        ps.setString(3, "ACTIVE");
                        ps.setString(4, "Asia/Dubai");
                        ps.executeUpdate();
                    }
                });
                assertThrows(java.sql.SQLException.class, () -> job(sql, "job-no-org", WS_A));
            }
        });
    }

    @Test
    void enforceGuardAbortsAndListsOrphanJobs() throws Exception {
        isolated(url -> {
            flyway(url, "160").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                seed(sql);
                seedJobTemplates(sql);
            }
            flyway(url, "163").migrate();
            try (Connection conn = DriverManager.getConnection(url, user, password);
                    Statement sql = conn.createStatement()) {
                job(sql, "job-orphan", UUID.fromString("99999999-9999-7999-8999-999999999999"));
            }
            var ex = assertThrows(org.flywaydb.core.api.FlywayException.class,
                    () -> flyway(url, null).migrate());
            StringBuilder chain = new StringBuilder();
            for (Throwable t = ex; t != null; t = t.getCause()) {
                chain.append(t.getMessage()).append(" | ");
            }
            assertTrue(chain.toString().contains("job-orphan"),
                    "guard must list the orphan job id, was: " + chain);
            assertTrue(chain.toString().contains("orphan platform_jobs"),
                    "guard must name the violation, was: " + chain);
        });
    }

    private void seedJobTemplates(Statement sql) throws Exception {
        sql.executeUpdate(
                "INSERT INTO platform_templates(id,code,name,status,scope,created_at,updated_at) VALUES ('template','MIGRATION-QA','Migration QA','ACTIVE','PLATFORM',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
        sql.executeUpdate(
                "INSERT INTO platform_template_versions(id,template_id,version_no,status,created_at,updated_at) VALUES ('template-version','template',1,'PUBLISHED',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
    }

    private static String hex(UUID id) {
        StringBuilder sb = new StringBuilder();
        for (byte b : bytes(id)) sb.append(String.format("%02x", b));
        return sb.toString();
    }

    private int count(Statement sql, String query) throws Exception {
        try (ResultSet rs = sql.executeQuery(query)) {
            assertTrue(rs.next());
            return rs.getInt(1);
        }
    }

    private String orgField(Connection conn, UUID workshopId, String column) throws Exception {
        try (var ps = conn.prepareStatement(
                "SELECT o." + column + " FROM organisations o JOIN workshops w ON w.organisation_id=o.id WHERE w.id=?")) {
            ps.setBytes(1, bytes(workshopId));
            try (ResultSet rs = ps.executeQuery()) {
                assertTrue(rs.next(), "no org for workshop " + workshopId);
                return rs.getString(1);
            }
        }
    }

    private String slugFor(Connection conn, UUID workshopId) throws Exception {
        return orgField(conn, workshopId, "slug");
    }

    private String orgUuid(Connection conn, UUID workshopId) throws Exception {
        try (var ps = conn.prepareStatement(
                "SELECT HEX(o.id) FROM organisations o JOIN workshops w ON w.organisation_id=o.id WHERE w.id=?")) {
            ps.setBytes(1, bytes(workshopId));
            try (ResultSet rs = ps.executeQuery()) {
                assertTrue(rs.next());
                String h = rs.getString(1).toLowerCase();
                return h.substring(0, 8) + "-" + h.substring(8, 12) + "-" + h.substring(12, 16)
                        + "-" + h.substring(16, 20) + "-" + h.substring(20);
            }
        }
    }

    private boolean warningsContain(Statement sql, UUID workshopId, String needle) throws Exception {
        try (var ps = sql.getConnection().prepareStatement(
                "SELECT warnings FROM org_backfill_report WHERE workshop_id=?")) {
            ps.setBytes(1, bytes(workshopId));
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() && rs.getString(1) != null
                        && rs.getString(1).toLowerCase().contains(needle.toLowerCase());
            }
        }
    }
}
