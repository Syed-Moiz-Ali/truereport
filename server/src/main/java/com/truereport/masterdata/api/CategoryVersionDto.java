package com.truereport.masterdata.api;

import java.util.Map;
import java.util.UUID;

/**
 * One revision of a platform content category (C1-01). Category edits write a
 * DRAFT revision; the ACTIVE row in {@code platform_categories} is only
 * changed when activation approves every overlay of the revision. The source
 * language is a plain {@code name}; other languages live in
 * {@code translations.name} keyed by this revision id.
 */
public record CategoryVersionDto(UUID id, UUID categoryId, int versionNo, String status,
                                 String name, int sortOrder,
                                 Map<String, Map<String, String>> translations,
                                 String nameEn, String nameAr,
                                 String publishedAt, String publishedBy) {
}
