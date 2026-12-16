package com.truereport.shared.taxonomy;

import java.util.List;

/**
 * M2-02 canonical public-link statuses: union of the clean axis
 * {@code platform_public_links.status} (PENDING, ACTIVE, REVOKED;
 * V105 CHECK) and the legacy {@code public_share_links.status}
 * (PENDING_CONSENT, ACTIVE, REVOKED; V10 CHECK) — harvested union.
 * Legacy PENDING_CONSENT retires with the legacy path in M2-05.
 */
public final class LinkStatuses {

    public static final String PENDING = "PENDING";
    public static final String PENDING_CONSENT = "PENDING_CONSENT";
    public static final String ACTIVE = "ACTIVE";
    public static final String REVOKED = "REVOKED";

    public static final List<String> ALL = List.of(
            PENDING, PENDING_CONSENT, ACTIVE, REVOKED);

    private LinkStatuses() {
    }
}
