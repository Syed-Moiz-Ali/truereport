package com.truereport.masterdata.api;

import java.util.Map;
import java.util.UUID;

/**
 * Platform content category. The source language is a plain {@code name};
 * other languages are returned in {@code translations.name}.
 * {@code nameEn}/{@code nameAr} are derived compatibility fields for older
 * clients and must not be treated as storage.
 *
 * <p>C1-01: {@code draft} carries the pending revision when one exists. It is
 * only populated in admin edit contexts (category list/detail); the live
 * values above stay the ACTIVE row until activation promotes the draft.</p>
 */
public record CategoryDto(UUID id, String slug, String status, int sortOrder,
                          String name, long itemCount, String code, boolean active,
                          Map<String, Map<String, String>> translations,
                          String nameEn, String nameAr, String description,
                          String translationStatus, CategoryVersionDto draft,
                          String organisationId) {

    /** Pre-C6-01 shape: platform-global content, no owning organisation. */
    public CategoryDto(UUID id, String slug, String status, int sortOrder,
                       String name, long itemCount, String code, boolean active,
                       Map<String, Map<String, String>> translations,
                       String nameEn, String nameAr, String description,
                       String translationStatus, CategoryVersionDto draft) {
        this(id, slug, status, sortOrder, name, itemCount, code, active, translations,
                nameEn, nameAr, description, translationStatus, draft, null);
    }

    /** Pre-C1-01 shape: no draft attached. */
    public CategoryDto(UUID id, String slug, String status, int sortOrder,
                       String name, long itemCount, String code, boolean active,
                       Map<String, Map<String, String>> translations,
                       String nameEn, String nameAr, String description,
                       String translationStatus) {
        this(id, slug, status, sortOrder, name, itemCount, code, active, translations,
                nameEn, nameAr, description, translationStatus, null, null);
    }

    /** C6-01: recount items for a tenant so foreign-owned rows never leak in the count. */
    public CategoryDto withItemCount(long count) {
        return new CategoryDto(id, slug, status, sortOrder, name, count, code, active,
                translations, nameEn, nameAr, description, translationStatus, draft,
                organisationId);
    }
}
