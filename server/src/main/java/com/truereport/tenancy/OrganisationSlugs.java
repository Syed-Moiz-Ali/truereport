package com.truereport.tenancy;

import db.migration.V163__Org_backfill;

import java.util.function.Predicate;

/**
 * M1-05: the single organisation slug rule. The base algorithm is the V163
 * backfill's {@link V163__Org_backfill#slugify(String)} (kept there because an
 * applied migration must never be edited); the collision suffix loop that
 * previously lived in {@code PlatformWorkshopService} and
 * {@code DevDataInitializer} lives here once.
 */
public final class OrganisationSlugs {

    /** organisations.slug column length. */
    public static final int MAX_LENGTH = 120;

    private OrganisationSlugs() {
    }

    public static String slugify(String name) {
        return V163__Org_backfill.slugify(name);
    }

    /** {@code base} shortened to fit {@link #MAX_LENGTH} with a numeric suffix appended. */
    public static String withSuffix(String base, int suffix) {
        String tail = "-" + suffix;
        int maxBase = MAX_LENGTH - tail.length();
        String head = base.length() > maxBase
                ? base.substring(0, maxBase).replaceAll("-+$", "")
                : base;
        return head + tail;
    }

    /** First free slug for {@code name}: the plain slug, else {@code -2}, {@code -3}, ... */
    public static String unique(String name, Predicate<String> exists) {
        String base = slugify(name);
        String slug = base;
        int suffix = 2;
        while (exists.test(slug)) {
            slug = withSuffix(base, suffix++);
        }
        return slug;
    }

    /** The slug itself when free, else the first free {@code -N} variant (422 suggestion). */
    public static String suggestion(String slug, Predicate<String> exists) {
        if (!exists.test(slug)) {
            return slug;
        }
        int suffix = 2;
        while (exists.test(withSuffix(slug, suffix))) {
            suffix++;
        }
        return withSuffix(slug, suffix);
    }
}
