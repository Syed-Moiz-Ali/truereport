package com.truereport.support;

import com.truereport.TrueReportApplication;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;
import org.testcontainers.DockerClientFactory;
import org.testcontainers.containers.MySQLContainer;

import java.util.Optional;

/**
 * M0-09 hermetic MySQL: one singleton Testcontainers MySQL 8.4 for the
 * whole test JVM, started by {@link HermeticMysqlListener} before any
 * Spring context loads, with the dev seed applied via two throwaway
 * boots (mirroring CI's former boot-twice step — the dev seeders are
 * ApplicationRunners and do not fire under {@code @SpringBootTest}).
 *
 * <p>When Docker is unavailable (local dev hosts) this is a no-op and
 * tests fall back to the env-provided datasource
 * ({@code server/.env.local} loaded by the developer shell), exactly as
 * before M0-09. CI runners have Docker, so the container path is the
 * one proven there.
 *
 * <p>Container flags mirror the old CI service fixes: binlog function
 * creators trusted (Flyway V6 triggers as a non-SUPER user) plus an
 * explicit GRANT ALL to the test user for isolated-schema tests
 * (see MigrationIntegrityTest).
 */
public final class HermeticMysql {

    private static final String USERNAME = "truereport";
    private static final String PASSWORD = "truereport-test";
    private static final String DATABASE = "truereport";

    private static MySQLContainer<?> container;
    private static boolean attempted;

    private HermeticMysql() {
    }

    public static boolean isDockerAvailable() {
        try {
            return DockerClientFactory.instance().isDockerAvailable();
        } catch (Throwable ignored) {
            return false;
        }
    }

    /** Starts the singleton container (once) if Docker is present and publishes datasource system properties. */
    public static synchronized Optional<MySQLContainer<?>> container() {
        if (attempted) {
            return Optional.ofNullable(container);
        }
        attempted = true;
        if (!isDockerAvailable()) {
            return Optional.empty();
        }
        MySQLContainer<?> started = new MySQLContainer<>("mysql:8.4")
                .withDatabaseName(DATABASE)
                .withUsername(USERNAME)
                .withPassword(PASSWORD)
                // Entrypoint init files run as root during container init
                // (withInitScript would run over JDBC as the app user and
                // the GRANT ALL ON *.* would be refused — CI-proven).
                .withCopyFileToContainer(
                        org.testcontainers.utility.MountableFile.forClasspathResource("hermetic-grants.sql"),
                        "/docker-entrypoint-initdb.d/10-hermetic-grants.sql")
                .withCommand("--log-bin-trust-function-creators=1");
        started.start();
        seed(started);
        System.setProperty("DB_URL", jdbcUrl(started));
        System.setProperty("TEST_DB_URL", jdbcUrl(started));
        System.setProperty("DB_USER", started.getUsername());
        System.setProperty("DB_PASSWORD", started.getPassword());
        container = started;
        return Optional.of(container);
    }

    public static synchronized void stopQuietly() {
        if (container != null) {
            try {
                container.stop();
            } catch (RuntimeException ignored) {
            }
            container = null;
        }
    }

    public static String jdbcUrl(MySQLContainer<?> mysql) {
        return "jdbc:mysql://" + mysql.getHost() + ":" + mysql.getMappedPort(3306)
                + "/" + DATABASE
                + "?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8";
    }

    /** Server-level URL (no database) for isolated-schema admin work. */
    public static String rootJdbcUrl(MySQLContainer<?> mysql) {
        return "jdbc:mysql://" + mysql.getHost() + ":" + mysql.getMappedPort(3306) + "/";
    }

    private static void seed(MySQLContainer<?> mysql) {
        // Mirrors the old CI boot-twice step: on a fresh DB the dev seed
        // runners need two boots to settle (runner ordering).
        for (int boot = 1; boot <= 2; boot++) {
            ConfigurableApplicationContext context = new SpringApplicationBuilder(TrueReportApplication.class)
                    .web(WebApplicationType.NONE)
                    .profiles("dev")
                    .properties(
                            "spring.datasource.url=" + jdbcUrl(mysql),
                            "spring.datasource.username=" + mysql.getUsername(),
                            "spring.datasource.password=" + mysql.getPassword(),
                            "truereport.report.public-base-url=http://localhost:8090",
                            "management.health.mail.enabled=false")
                    .run();
            context.close();
        }
    }
}
