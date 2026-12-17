package com.truereport.ops;

import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-02 unit checks for the shell backup tooling (retention pruning,
 * count-map comparison, schema-name safety, help and dry-run). Needs bash;
 * Windows has none on PATH by default, so Git Bash is discovered when
 * installed, otherwise the tests abort with a clear message (CI ubuntu has
 * bash).
 */
class BackupScriptsTest {

    @TempDir
    Path temp;

    private record ExecResult(int exitCode, String output) {}

    private static Path repoRoot() {
        return Path.of("..").toAbsolutePath().normalize();
    }

    private static String findBash() {
        List<String> candidates = new ArrayList<>();
        if (System.getenv("BASH") != null) {
            candidates.add(System.getenv("BASH"));
        }
        candidates.add("bash");
        candidates.add("C:\\Program Files\\Git\\bin\\bash.exe");
        candidates.add("/bin/bash");
        for (String candidate : candidates) {
            try {
                Process process = new ProcessBuilder(candidate, "-c", "printf ok")
                        .redirectErrorStream(true)
                        .start();
                boolean finished = process.waitFor(10, TimeUnit.SECONDS);
                String output = new String(process.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
                if (finished && process.exitValue() == 0 && output.equals("ok")) {
                    return candidate;
                }
                process.destroyForcibly();
            } catch (Exception ignored) {
                // try the next candidate
            }
        }
        return null;
    }

    private String bashOrSkip() {
        String bash = findBash();
        Assumptions.assumeTrue(
                bash != null, "BackupScriptsTest disabled: no usable bash (install Git Bash or run on Linux)");
        return bash;
    }

    private ExecResult runBash(String script) throws Exception {
        Process process = new ProcessBuilder(bashOrSkip(), "-s")
                .directory(repoRoot().toFile())
                .redirectErrorStream(true)
                .start();
        try (var stdin = process.getOutputStream()) {
            stdin.write(script.getBytes(StandardCharsets.UTF_8));
        }
        assertTrue(process.waitFor(60, TimeUnit.SECONDS), "bash script timed out");
        String output = new String(process.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        return new ExecResult(process.exitValue(), output);
    }

    @Test
    void backupAndDrillScriptsPrintHelp() throws Exception {
        ExecResult result = runBash("""
                bash deploy/backup/backup.sh --help; echo "BACKUP-EXIT=$?"
                bash deploy/backup/restore-drill.sh --help; echo "DRILL-EXIT=$?"
                """);
        assertEquals(0, result.exitCode(), result.output());
        assertTrue(result.output().contains("Usage: backup.sh"), result.output());
        assertTrue(result.output().contains("Usage: restore-drill.sh"), result.output());
        assertTrue(result.output().contains("BACKUP-EXIT=0"), result.output());
        assertTrue(result.output().contains("DRILL-EXIT=0"), result.output());
    }

    @Test
    void dryRunPlansWithoutSecretsOrSideEffects() throws Exception {
        ExecResult result = runBash("""
                env -u BACKUP_ENCRYPTION_KEY bash deploy/backup/backup.sh --dry-run; echo "EXIT=$?"
                """);
        assertEquals(0, result.exitCode(), result.output());
        assertTrue(result.output().contains("DRY RUN"), result.output());
        assertTrue(result.output().contains("EXIT=0"), result.output());
    }

    @Test
    void retentionKeepsDailyAndWeeklyPointsAndNeverTheNewest() throws Exception {
        ExecResult result = runBash("""
                set -e
                source deploy/backup/backup-lib.sh
                dir=$(mktemp -d)
                for day in 2026-12-18 2026-12-10 2026-12-01 2026-11-28 2026-11-27 \\
                           2026-11-20 2026-11-10 2026-11-01 2026-10-01; do
                  f="$dir/truereport-$(date -u -d "$day" +%Y%m%d-%H%M%S).sql.gz.enc"
                  echo x > "$f"; touch -d "$day" "$f"
                done
                PRUNE_NOW_EPOCH=$(date -d 2026-12-18 +%s) prune_backups "$dir" 2>/dev/null
                ls "$dir" | sort
                # newest of a kind is kept even when far outside the window
                d2=$(mktemp -d)
                f="$d2/truereport-20200101-000000.sql.gz.enc"; echo x > "$f"; touch -d 2020-01-01 "$f"
                PRUNE_NOW_EPOCH=$(date -d 2026-12-18 +%s) prune_backups "$d2" 2>/dev/null
                [ -f "$f" ] && echo NEWEST-KEPT
                rm -rf "$dir" "$d2"
                """);
        assertEquals(0, result.exitCode(), result.output());
        List<String> survivors = result.output().lines()
                .filter(line -> line.startsWith("truereport-"))
                .toList();
        assertEquals(List.of(
                "truereport-20261110-000000.sql.gz.enc", // weekly, 38d
                "truereport-20261120-000000.sql.gz.enc", // weekly, 28d
                "truereport-20261128-000000.sql.gz.enc", // weekly, 20d
                "truereport-20261201-000000.sql.gz.enc", // weekly, 17d
                "truereport-20261210-000000.sql.gz.enc", // daily, 8d
                "truereport-20261218-000000.sql.gz.enc" // newest / daily
        ), survivors);
        assertTrue(result.output().contains("NEWEST-KEPT"), result.output());
        assertFalse(result.output().contains("truereport-20261127"), "older backup of a kept week must go");
        assertFalse(result.output().contains("truereport-20261001"), "backups beyond both windows must go");
    }

    @Test
    void countComparisonDetectsEveryKindOfDifference() throws Exception {
        ExecResult result = runBash("""
                source deploy/backup/backup-lib.sh
                dir=$(mktemp -d)
                printf 'users 5\\njobs 3\\n' > "$dir/expected"
                printf 'users 5\\njobs 3\\n' > "$dir/equal"
                printf 'users 5\\njobs 4\\n' > "$dir/different"
                printf 'users 5\\n' > "$dir/missing"
                printf 'users 5\\njobs 3\\nextra 1\\n' > "$dir/extra"
                for case in equal different missing extra; do
                  if compare_table_counts "$dir/expected" "$dir/$case" 2>/dev/null; then
                    echo "$case=OK"
                  else
                    echo "$case=FAILED"
                  fi
                done
                rm -rf "$dir"
                """);
        assertEquals(0, result.exitCode(), result.output());
        assertTrue(result.output().contains("equal=OK"), result.output());
        assertTrue(result.output().contains("different=FAILED"), result.output());
        assertTrue(result.output().contains("missing=FAILED"), result.output());
        assertTrue(result.output().contains("extra=FAILED"), result.output());
    }

    @Test
    void drillSchemaNamesAreStrictlyValidated() throws Exception {
        ExecResult result = runBash("""
                source deploy/backup/backup-lib.sh
                is_safe_schema_name truereport_drill_20261218_101010_ab12cd && echo ACCEPT
                is_safe_schema_name truereport && echo BAD
                is_safe_schema_name 'truereport_drill_20261218_101010_ab12cd; DROP DATABASE truereport' && echo BAD
                is_safe_schema_name truereport_drill_2026_ab12cd && echo BAD
                echo DONE
                """);
        assertEquals(0, result.exitCode(), result.output());
        assertTrue(result.output().contains("ACCEPT"), result.output());
        assertFalse(result.output().contains("BAD"), result.output());
    }

    @Test
    void encryptionRoundTripsThroughTheRealOpenssl() throws Exception {
        ExecResult result = runBash("""
                if ! command -v openssl >/dev/null 2>&1; then echo NO-OPENSSL; exit 0; fi
                export BACKUP_ENCRYPTION_KEY="script roundtrip passphrase"
                source deploy/backup/backup-lib.sh
                dir=$(mktemp -d)
                printf 'evidence payload\\n' > "$dir/plain"
                encrypt_file "$dir/plain" "$dir/encrypted"
                decrypt_file "$dir/encrypted" "$dir/restored"
                cmp "$dir/plain" "$dir/restored" && echo ROUNDTRIP-OK
                head -c 8 "$dir/encrypted"; echo
                rm -rf "$dir"
                """);
        assertEquals(0, result.exitCode(), result.output());
        Assumptions.assumeFalse(result.output().contains("NO-OPENSSL"),
                "openssl is not installed - script encryption roundtrip skipped");
        assertTrue(result.output().contains("ROUNDTRIP-OK"), result.output());
        assertTrue(result.output().contains("Salted__"), result.output());
    }
}
