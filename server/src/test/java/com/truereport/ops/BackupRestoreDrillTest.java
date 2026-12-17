package com.truereport.ops;

import com.truereport.support.BackupCrypto;
import com.truereport.support.HermeticMysql;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.testcontainers.containers.MySQLContainer;
import org.testcontainers.utility.MountableFile;

import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.TreeMap;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-02 restore drill: dump the seeded hermetic MySQL, encrypt and decrypt
 * it exactly like {@code deploy/backup/backup-lib.sh}, restore the dump into
 * a fresh isolated schema and require every table's row count to match the
 * source. Needs Docker; without it the test aborts with a clear message (the
 * CI hermetic container covers it - see {@link HermeticMysql}).
 */
class BackupRestoreDrillTest {

    @TempDir
    Path temp;

    @Test
    void encryptedDumpRestoresIntoAnIsolatedSchemaWithMatchingCounts() throws Exception {
        Optional<MySQLContainer<?>> docker = HermeticMysql.container();
        Assumptions.assumeTrue(
                docker.isPresent(),
                "BackupRestoreDrillTest disabled: no Docker (hermetic MySQL container) available");
        MySQLContainer<?> mysql = docker.get();
        String user = mysql.getUsername();
        String password = mysql.getPassword();
        String sourceUrl = HermeticMysql.jdbcUrl(mysql);
        String serverUrl = HermeticMysql.rootJdbcUrl(mysql);

        // --- backup: logical dump from the server container itself
        var dump = mysql.execInContainer("sh", "-c",
                "MYSQL_PWD='" + shellQuote(password) + "' exec mysqldump --single-transaction --quick "
                        + "--no-tablespaces --default-character-set=utf8mb4 truereport > /tmp/truereport-drill.sql");
        assertEquals(0, dump.getExitCode(), () -> "mysqldump failed: " + dump.getStderr());
        Path dumpFile = temp.resolve("truereport-drill.sql");
        mysql.copyFileFromContainer("/tmp/truereport-drill.sql", dumpFile.toString());
        byte[] plaintext = Files.readAllBytes(dumpFile);
        assertTrue(plaintext.length > 0, "dump is empty");

        // --- encrypt / decrypt: same container format as the shell scripts
        char[] key = "m6-02 restore drill key".toCharArray();
        byte[] encrypted = BackupCrypto.encrypt(plaintext, key);
        assertFalse(Arrays.equals(plaintext, encrypted), "backup was not encrypted");
        assertArrayEquals(plaintext, BackupCrypto.decrypt(encrypted, key),
                "decrypt roundtrip changed the dump");

        // --- restore into a fresh isolated schema (never the application one)
        String schema = "truereport_drill_test_" + UUID.randomUUID().toString().replace("-", "");
        try (Connection admin = DriverManager.getConnection(serverUrl, user, password);
                Statement sql = admin.createStatement()) {
            sql.execute("CREATE DATABASE " + schema + " CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
        }
        try {
            Path restoreFile = temp.resolve("truereport-restore.sql");
            Files.write(restoreFile, BackupCrypto.decrypt(encrypted, key));
            mysql.copyFileToContainer(
                    MountableFile.forHostPath(restoreFile), "/tmp/truereport-restore.sql");
            var restore = mysql.execInContainer("sh", "-c",
                    "MYSQL_PWD='" + shellQuote(password) + "' exec mysql " + schema
                            + " < /tmp/truereport-restore.sql");
            assertEquals(0, restore.getExitCode(), () -> "mysql restore failed: " + restore.getStderr());

            long started = System.nanoTime();
            Map<String, Long> source = tableCounts(sourceUrl, user, password);
            Map<String, Long> restored = tableCounts(
                    serverUrl + schema
                            + "?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC",
                    user, password);
            long elapsedSeconds = (System.nanoTime() - started) / 1_000_000_000L;

            assertTrue(elapsedSeconds < 4 * 3600L,
                    "restore validation took " + elapsedSeconds + "s, over the 4h RTO");
            assertFalse(source.isEmpty(), "source database has no tables");
            assertEquals(source.keySet(), restored.keySet(), "table set differs after restore");
            source.forEach((table, count) ->
                    assertEquals(count, restored.get(table), "row count differs for " + table));
            assertTrue(source.getOrDefault("users", 0L) > 0, "seeded users missing");
            assertTrue(source.getOrDefault("workshops", 0L) > 0, "seeded workshops missing");
        } finally {
            try (Connection admin = DriverManager.getConnection(serverUrl, user, password);
                    Statement sql = admin.createStatement()) {
                sql.execute("DROP DATABASE IF EXISTS " + schema);
            }
        }
    }

    private static String shellQuote(String value) {
        return value.replace("'", "'\\''");
    }

    private static Map<String, Long> tableCounts(String url, String user, String password)
            throws SQLException {
        Map<String, Long> counts = new TreeMap<>();
        try (Connection connection = DriverManager.getConnection(url, user, password);
                Statement sql = connection.createStatement()) {
            List<String> tables = new ArrayList<>();
            try (ResultSet rows = sql.executeQuery(
                    "SELECT table_name FROM information_schema.tables "
                            + "WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE'")) {
                while (rows.next()) {
                    tables.add(rows.getString(1));
                }
            }
            for (String table : tables) {
                try (ResultSet rows = sql.executeQuery("SELECT COUNT(*) FROM `" + table + "`")) {
                    assertTrue(rows.next());
                    counts.put(table, rows.getLong(1));
                }
            }
        }
        return counts;
    }
}
