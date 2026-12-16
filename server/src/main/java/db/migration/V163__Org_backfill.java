package db.migration;

import com.truereport.shared.uuid.UuidV7;
import org.flywaydb.core.api.migration.BaseJavaMigration;
import org.flywaydb.core.api.migration.Context;

import java.nio.ByteBuffer;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.sql.Timestamp;
import java.text.Normalizer;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

/**
 * M1-04 §G.8 backfill (spec §D V163): exactly one organisation per pre-existing
 * workshop. Slug = slugified workshop NAME (deterministic seed; -2/-3 suffix on
 * collision). Primary ACTIVE WORKSHOP_ADMIN membership (non-platform-admin)
 * becomes ORG_OWNER; technicians and platform admins get no org membership.
 * DISABLED workshop -> DISABLED org. Invalid timezone -> Asia/Dubai + warning.
 * Writes one org_backfill_report row per org (founder review gate before V164 enforce).
 * Idempotent: workshops already carrying organisation_id are skipped, so calling
 * {@link #backfill(Connection)} again outside Flyway creates nothing new.
 */
public class V163__Org_backfill extends BaseJavaMigration {

    @Override
    public void migrate(Context context) throws Exception {
        backfill(context.getConnection());
    }

    public static void backfill(Connection conn) throws Exception {
        // Explicit demarcation for direct (non-Flyway) calls: own the tx when the
        // connection is in autocommit mode; participate silently when Flyway owns it.
        boolean ownTx = conn.getAutoCommit();
        if (ownTx) {
            conn.setAutoCommit(false);
        }
        try {
            doBackfill(conn);
            if (ownTx) {
                conn.commit();
            }
        } catch (Exception e) {
            if (ownTx) {
                conn.rollback();
            }
            throw e;
        } finally {
            if (ownTx) {
                conn.setAutoCommit(true);
            }
        }
    }

    private static void doBackfill(Connection conn) throws Exception {
        Set<String> takenSlugs = new HashSet<>();
        try (Statement stmt = conn.createStatement();
                ResultSet rs = stmt.executeQuery("SELECT slug FROM organisations")) {
            while (rs.next()) {
                takenSlugs.add(rs.getString(1).toLowerCase(Locale.ROOT));
            }
        }

        record WorkshopRow(UUID id, String name, String status, String timezone, String contactEmail) {}
        List<WorkshopRow> workshops = new ArrayList<>();
        try (Statement stmt = conn.createStatement();
                ResultSet rs = stmt.executeQuery(
                        "SELECT id, name, status, timezone, contact_email FROM workshops"
                                + " WHERE organisation_id IS NULL ORDER BY created_at ASC, id ASC")) {
            while (rs.next()) {
                workshops.add(new WorkshopRow(
                        uuid(rs.getBytes(1)), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5)));
            }
        }

        for (WorkshopRow ws : workshops) {
            List<String> warnings = new ArrayList<>();

            String baseSlug = slugify(ws.name());
            String slug = baseSlug;
            int suffix = 2;
            while (takenSlugs.contains(slug.toLowerCase(Locale.ROOT))) {
                String suf = "-" + suffix++;
                // Keep the suffixed slug within VARCHAR(120): truncate the base
                // (and re-strip a trailing '-') before appending the suffix.
                int maxBase = 120 - suf.length();
                String b = baseSlug.length() > maxBase
                        ? baseSlug.substring(0, maxBase).replaceAll("-+$", "")
                        : baseSlug;
                slug = b + suf;
            }
            if (!slug.equals(baseSlug)) {
                warnings.add("slug collision: '" + baseSlug + "' taken, used '" + slug + "'");
            }
            takenSlugs.add(slug.toLowerCase(Locale.ROOT));

            String timezone = ws.timezone();
            try {
                ZoneId.of(timezone);
            } catch (RuntimeException e) {
                warnings.add("invalid timezone '" + timezone + "' -> Asia/Dubai");
                timezone = "Asia/Dubai";
            }

            String orgStatus = "DISABLED".equals(ws.status()) ? "DISABLED" : "ACTIVE";
            UUID orgId = UuidV7.generate();

            Owner owner = selectOwner(conn, ws.id(), warnings);

            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO organisations(id,name,slug,status,timezone,contact_email,billing_email,created_at,updated_at,version)"
                            + " VALUES (?,?,?,?,?,?,NULL,UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)")) {
                ps.setBytes(1, bytes(orgId));
                ps.setString(2, ws.name());
                ps.setString(3, slug);
                ps.setString(4, orgStatus);
                ps.setString(5, timezone);
                ps.setString(6, ws.contactEmail());
                ps.executeUpdate();
            }

            if (owner != null) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO organisation_memberships(id,organisation_id,user_id,org_role,status,is_primary,created_at,updated_at,version)"
                                + " VALUES (?,?,?,'ORG_OWNER','ACTIVE',1,UTC_TIMESTAMP(),UTC_TIMESTAMP(),0)")) {
                    ps.setBytes(1, bytes(UuidV7.generate()));
                    ps.setBytes(2, bytes(orgId));
                    ps.setBytes(3, bytes(owner.userId()));
                    ps.executeUpdate();
                }
            }

            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE workshops SET organisation_id=? WHERE id=? AND organisation_id IS NULL")) {
                ps.setBytes(1, bytes(orgId));
                ps.setBytes(2, bytes(ws.id()));
                ps.executeUpdate();
            }

            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE platform_jobs SET organisation_id=? WHERE workshop_id=?")) {
                ps.setString(1, orgId.toString());
                ps.setString(2, ws.id().toString());
                ps.executeUpdate();
            }

            String joinedWarnings = warnings.isEmpty() ? null : String.join("; ", warnings);
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO org_backfill_report(organisation_id,workshop_id,name,slug,status,owner_user_id,owner_email,timezone,contact_email,warnings,created_at)"
                            + " VALUES (?,?,?,?,?,?,?,?,?,?,UTC_TIMESTAMP())")) {
                ps.setBytes(1, bytes(orgId));
                ps.setBytes(2, bytes(ws.id()));
                ps.setString(3, ws.name());
                ps.setString(4, slug);
                ps.setString(5, orgStatus);
                if (owner != null) {
                    ps.setBytes(6, bytes(owner.userId()));
                    ps.setString(7, owner.email());
                } else {
                    ps.setNull(6, java.sql.Types.BINARY);
                    ps.setNull(7, java.sql.Types.VARCHAR);
                }
                ps.setString(8, timezone);
                ps.setString(9, ws.contactEmail());
                ps.setString(10, joinedWarnings);
                ps.executeUpdate();
            }

            System.out.println("ORG_BACKFILL slug=" + slug + " status=" + orgStatus
                    + " owner=" + (owner != null ? owner.email() : "(none)")
                    + " timezone=" + timezone
                    + " warnings=" + (joinedWarnings == null ? "-" : joinedWarnings));
        }
    }

    private record Owner(UUID userId, String email) {}

    private static Owner selectOwner(Connection conn, UUID workshopId, List<String> warnings) throws Exception {
        record Candidate(UUID userId, String status, boolean platformAdmin, String email) {}
        List<Candidate> primaries = new ArrayList<>();
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT m.user_id, m.status, u.platform_admin, u.email"
                        + " FROM workshop_memberships m JOIN users u ON u.id = m.user_id"
                        + " WHERE m.workshop_id=? AND m.is_primary=1 AND m.member_role='WORKSHOP_ADMIN'"
                        + " ORDER BY m.created_at ASC, m.id ASC")) {
            ps.setBytes(1, bytes(workshopId));
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    primaries.add(new Candidate(
                            uuid(rs.getBytes(1)), rs.getString(2), rs.getBoolean(3), rs.getString(4)));
                }
            }
        }
        if (primaries.isEmpty()) {
            warnings.add("no primary WORKSHOP_ADMIN membership; no owner membership created");
            return null;
        }
        for (Candidate c : primaries) {
            if ("ACTIVE".equals(c.status()) && !c.platformAdmin()) {
                return new Owner(c.userId(), c.email());
            }
        }
        Candidate first = primaries.get(0);
        if (first.platformAdmin()) {
            warnings.add("primary admin is platform_admin (excluded); no owner membership created");
        } else {
            warnings.add("primary WORKSHOP_ADMIN membership deactivated; no owner membership created");
        }
        return null;
    }

    public static String slugify(String name) {
        String stripped = Normalizer.normalize(name, Normalizer.Form.NFD)
                .replaceAll("\\p{Mn}+", "");
        String slug = stripped.toLowerCase(Locale.ROOT)
                .replaceAll("[^a-z0-9]+", "-")
                .replaceAll("^-+|-+$", "");
        if (slug.isEmpty()) {
            slug = "workshop";
        }
        if (slug.length() > 120) {
            slug = slug.substring(0, 120).replaceAll("-+$", "");
        }
        return slug;
    }

    static byte[] bytes(UUID id) {
        ByteBuffer buf = ByteBuffer.allocate(16);
        buf.putLong(id.getMostSignificantBits());
        buf.putLong(id.getLeastSignificantBits());
        return buf.array();
    }

    static UUID uuid(byte[] bytes) {
        ByteBuffer buf = ByteBuffer.wrap(bytes);
        return new UUID(buf.getLong(), buf.getLong());
    }
}
