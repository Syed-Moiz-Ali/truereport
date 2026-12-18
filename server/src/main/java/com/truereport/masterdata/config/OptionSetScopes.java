package com.truereport.masterdata.config;

/**
 * O3-02: field-specific option sets reuse the existing {@code domain_key}
 * column with the convention {@code FIELD:{issueFieldId}} - no new tables.
 * This is the single owner of that convention on the server.
 */
final class OptionSetScopes {

    static final String FIELD_PREFIX = "FIELD:";

    /** The scoped issue-field id, or null when the domain key is not field-specific. */
    static String fieldId(String domainKey) {
        if (domainKey == null) {
            return null;
        }
        String key = domainKey.trim();
        if (!key.regionMatches(true, 0, FIELD_PREFIX, 0, FIELD_PREFIX.length())) {
            return null;
        }
        return key.substring(FIELD_PREFIX.length()).trim();
    }

    /** Canonical field scope for storage: {@code FIELD:{id}} with an upper-case prefix. */
    static String forField(String fieldId) {
        return FIELD_PREFIX + fieldId.trim();
    }

    private OptionSetScopes() {
    }
}
