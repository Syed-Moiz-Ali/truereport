package com.truereport.shared.taxonomy;

import java.util.List;

/**
 * M2-02 canonical template statuses: union of the two clean axes —
 * {@code platform_templates.status} (ACTIVE, RETIRED) and
 * {@code platform_template_versions.status} (DRAFT, PENDING_APPROVAL,
 * PUBLISHED, RETIRED), both CHECK-constrained in V100 (harvested).
 */
public final class TemplateStatuses {

    public static final String ACTIVE = "ACTIVE";
    public static final String DRAFT = "DRAFT";
    public static final String PENDING_APPROVAL = "PENDING_APPROVAL";
    public static final String PUBLISHED = "PUBLISHED";
    public static final String RETIRED = "RETIRED";

    public static final List<String> ALL = List.of(
            ACTIVE, DRAFT, PENDING_APPROVAL, PUBLISHED, RETIRED);

    private TemplateStatuses() {
    }
}
