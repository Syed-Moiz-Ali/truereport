package com.truereport.support;

/**
 * Single source for the dev-seed platform password used by server
 * integration tests.
 *
 * <p>This is a local development seed credential only: it is the
 * password {@code DevDataInitializer} assigns to the seeded dev
 * users (e.g. {@code platform@truereport.test}) when the app boots
 * under the {@code dev} profile. It is not a production secret.
 * CI overrides it via the {@code DEV_SEED_PASSWORD} environment
 * variable (see the boot-to-seed step in {@code .github/workflows/ci.yml});
 * locally the fallback below matches the dev seed default, so tests
 * pass with and without the env var set.
 */
public final class TestCredentials {

    /** Local dev seed default; overridden by {@code DEV_SEED_PASSWORD} in CI. */
    private static final String DEV_SEED_FALLBACK = "Truereport#Local123";

    private TestCredentials() {
    }

    /** Returns {@code DEV_SEED_PASSWORD} when set and non-blank, else the dev default. */
    public static String devSeedPassword() {
        String fromEnv = System.getenv("DEV_SEED_PASSWORD");
        return fromEnv != null && !fromEnv.isBlank() ? fromEnv : DEV_SEED_FALLBACK;
    }
}
