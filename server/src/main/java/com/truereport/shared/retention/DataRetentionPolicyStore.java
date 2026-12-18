package com.truereport.shared.retention;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * M6-09: reads the {@code data_retention_policy} registry (V187). The table
 * documents every data class once - day count, whether it may ever be
 * purged, legal basis placeholder - and is the default the purge worker uses
 * when no env override is set. Audit events are {@code purgeable = FALSE}:
 * they are archived, never deleted.
 */
@Service
public class DataRetentionPolicyStore {

    public record PolicyRow(String dataClass, Integer retentionDays, boolean purgeable,
                            String legalBasis) {
    }

    private final JdbcTemplate jdbc;

    public DataRetentionPolicyStore(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Map<String, PolicyRow> all() {
        Map<String, PolicyRow> rows = new LinkedHashMap<>();
        jdbc.query("""
                SELECT data_class, retention_days, purgeable, legal_basis
                FROM data_retention_policy ORDER BY data_class
                """, rs -> {
            rows.put(rs.getString("data_class"), new PolicyRow(
                    rs.getString("data_class"),
                    rs.getObject("retention_days", Integer.class),
                    rs.getBoolean("purgeable"),
                    rs.getString("legal_basis")));
        });
        return rows;
    }

    /** For tests and callers that pin their own day counts (no table defaults). */
    public static Map<String, PolicyRow> none() {
        return Map.of();
    }
}
