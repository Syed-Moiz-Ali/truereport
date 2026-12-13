package com.truereport.masterdata;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import static org.junit.jupiter.api.Assertions.*;

/**
 * FIX S2 invariant: no item version that disallows free-text notes may carry
 * an evidence rule demanding note characters. Read-only; safe on any database.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.MOCK)
@TestPropertySource(properties = {
        "DB_URL=jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8",
        "DB_USER=truereport",
        "DB_PASSWORD=${DB_PASSWORD}",
        "JWT_SECRET=${JWT_SECRET}",
        "APP_ENCRYPTION_KEY=${APP_ENCRYPTION_KEY}",
        "APP_ENCRYPTION_KEY_PREVIOUS=${APP_ENCRYPTION_KEY_PREVIOUS:}",
        "APP_PII_KEYS=${APP_PII_KEYS:}",
        "APP_PII_ACTIVE_KEY_ID=${APP_PII_ACTIVE_KEY_ID:v1}",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class EvidenceRuleNotesInvariantTest {

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void disallowedNotesImpliesNoNoteRequirement() {
        Integer bad = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_evidence_rules r "
                        + "JOIN platform_item_versions v ON v.id = r.item_version_id "
                        + "WHERE v.allow_free_text_note = 0 AND r.min_notes_chars > 0",
                Integer.class);
        assertEquals(0, bad,
                "evidence rules must not require notes where notes are disallowed");
    }
}
