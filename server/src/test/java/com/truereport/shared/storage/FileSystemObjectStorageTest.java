package com.truereport.shared.storage;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Arrays;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (evidence/storage): FileSystemObjectStorage behaviour —
 * round-trip, checksum integrity, quota/limit guards, key traversal
 * rejection, delete accounting, presigned refusal, checksum backfill.
 */
class FileSystemObjectStorageTest {

    @TempDir
    private Path tempRoot;

    private FileSystemObjectStorage storage(long maxObject, long maxTotal, long minFree,
                                              boolean backfill) throws Exception {
        Path root = Files.createDirectories(tempRoot.resolve("store-" + System.nanoTime()));
        return new FileSystemObjectStorage(root.toString(), maxObject, maxTotal, minFree, backfill);
    }

    private FileSystemObjectStorage storage() throws Exception {
        return storage(1024 * 1024, 64L * 1024 * 1024, 0, false);
    }

    @Test
    void putGetRoundTripsAndTracksUsage() throws Exception {
        FileSystemObjectStorage storage = storage();
        byte[] content = "hello storage".getBytes(StandardCharsets.UTF_8);
        storage.put("jobs/job-1/evidence/photo.jpg", content, "image/jpeg");

        assertArrayEquals(content, storage.get("jobs/job-1/evidence/photo.jpg"));
        assertEquals(content.length, storage.usedBytes());
        Path object = storage.root().resolve("jobs/job-1/evidence/photo.jpg");
        assertTrue(Files.exists(object));
        assertTrue(Files.exists(storage.root().resolve("jobs/job-1/evidence/photo.jpg.sha256")));
        assertTrue(storage.freeBytes() > 0);
    }

    @Test
    void overwriteReplacesContentAndAccounting() throws Exception {
        FileSystemObjectStorage storage = storage();
        storage.put("k.bin", "first".getBytes(StandardCharsets.UTF_8), "application/octet-stream");
        storage.put("k.bin", "second-longer".getBytes(StandardCharsets.UTF_8),
                "application/octet-stream");
        assertArrayEquals("second-longer".getBytes(StandardCharsets.UTF_8), storage.get("k.bin"));
        assertEquals(13, storage.usedBytes());
    }

    @Test
    void getRejectsMissingAndCorruptObjects() throws Exception {
        FileSystemObjectStorage storage = storage();
        IllegalStateException missing = assertThrows(IllegalStateException.class,
                () -> storage.get("nope.bin"));
        assertEquals("Object is missing", missing.getMessage());

        storage.put("x.bin", "payload".getBytes(StandardCharsets.UTF_8), "application/octet-stream");
        Path object = storage.root().resolve("x.bin");
        Path checksum = storage.root().resolve("x.bin.sha256");

        Files.delete(checksum);
        IllegalStateException noMeta = assertThrows(IllegalStateException.class,
                () -> storage.get("x.bin"));
        assertEquals("Object checksum metadata is missing", noMeta.getMessage());

        Files.writeString(checksum, "deadbeef\n");
        IllegalStateException mismatch = assertThrows(IllegalStateException.class,
                () -> storage.get("x.bin"));
        assertEquals("Object checksum mismatch", mismatch.getMessage());

        // Restore a valid checksum, then corrupt the content instead.
        storage.put("x.bin", "payload".getBytes(StandardCharsets.UTF_8), "application/octet-stream");
        Files.write(object, "tampered!".getBytes(StandardCharsets.UTF_8));
        IllegalStateException corrupt = assertThrows(IllegalStateException.class,
                () -> storage.get("x.bin"));
        assertEquals("Object checksum mismatch", corrupt.getMessage());
    }

    @Test
    void putGuardsContentAndLimits() throws Exception {
        FileSystemObjectStorage storage = storage(8, 16, 0, false);
        assertThrows(IllegalArgumentException.class, () -> storage.put("k", null, "text/plain"));
        assertThrows(IllegalArgumentException.class, () -> storage.put("k", new byte[0], "text/plain"));

        IllegalStateException tooBig = assertThrows(IllegalStateException.class,
                () -> storage.put("k", new byte[9], "application/octet-stream"));
        assertTrue(tooBig.getMessage().contains("object limit"), tooBig.getMessage());

        storage.put("a", new byte[8], "application/octet-stream");
        storage.put("b", new byte[8], "application/octet-stream");
        IllegalStateException quota = assertThrows(IllegalStateException.class,
                () -> storage.put("c", new byte[1], "application/octet-stream"));
        assertTrue(quota.getMessage().contains("quota"), quota.getMessage());
        // Rejected puts leave existing objects readable.
        assertEquals(8, storage.get("a").length);
    }

    @Test
    void invalidKeysAreRejectedEverywhere() throws Exception {
        FileSystemObjectStorage storage = storage();
        String[] badKeys = {null, "", "   ", "/absolute", "\\windows", "a\\b", "a//b",
                "a/./b", "a/../b", "..", ".", "a/\0b"};
        for (String key : badKeys) {
            assertThrows(IllegalArgumentException.class,
                    () -> storage.put(key, "x".getBytes(StandardCharsets.UTF_8), "text/plain"),
                    "put(" + key + ")");
            assertThrows(IllegalArgumentException.class, () -> storage.get(key), "get(" + key + ")");
            assertThrows(IllegalArgumentException.class, () -> storage.delete(key),
                    "delete(" + key + ")");
        }
        // Legitimate nested keys still work after the guard barrage.
        storage.put("a/b/c.bin", "ok".getBytes(StandardCharsets.UTF_8), "application/octet-stream");
        assertArrayEquals("ok".getBytes(StandardCharsets.UTF_8), storage.get("a/b/c.bin"));
    }

    @Test
    void deleteRemovesObjectAndChecksumAndIsIdempotent() throws Exception {
        FileSystemObjectStorage storage = storage();
        storage.put("gone.bin", "data".getBytes(StandardCharsets.UTF_8), "application/octet-stream");
        assertEquals(4, storage.usedBytes());
        storage.delete("gone.bin");
        assertEquals(0, storage.usedBytes());
        assertFalse(Files.exists(storage.root().resolve("gone.bin")));
        assertFalse(Files.exists(storage.root().resolve("gone.bin.sha256")));
        storage.delete("gone.bin"); // second delete: no-op, no throw
    }

    @Test
    void presignedUrlsAreRefusedByDesign() throws Exception {
        FileSystemObjectStorage storage = storage();
        assertThrows(UnsupportedOperationException.class,
                () -> storage.presignedGet("k.bin", Duration.ofMinutes(5)));
        assertThrows(UnsupportedOperationException.class,
                () -> storage.presignedPut("k.bin", Duration.ofMinutes(5), "image/jpeg"));
    }

    @Test
    void constructorValidatesRootAndLimits() throws Exception {
        assertTrue(assertThrows(IllegalStateException.class,
                () -> new FileSystemObjectStorage("", 10, 10, 0, false))
                .getMessage().contains("STORAGE_ROOT"));
        assertTrue(assertThrows(IllegalStateException.class,
                () -> new FileSystemObjectStorage(null, 10, 10, 0, false))
                .getMessage().contains("STORAGE_ROOT"));

        Path missing = tempRoot.resolve("does-not-exist");
        assertTrue(assertThrows(IllegalStateException.class,
                () -> new FileSystemObjectStorage(missing.toString(), 10, 10, 0, false))
                .getMessage().contains("missing"));

        Path aFile = Files.writeString(tempRoot.resolve("a-file"), "x");
        assertThrows(IllegalStateException.class,
                () -> new FileSystemObjectStorage(aFile.toString(), 10, 10, 0, false));

        Path root = Files.createDirectories(tempRoot.resolve("limits"));
        assertThrows(IllegalArgumentException.class,
                () -> new FileSystemObjectStorage(root.toString(), 0, 10, 0, false));
        assertThrows(IllegalArgumentException.class,
                () -> new FileSystemObjectStorage(root.toString(), 10, -1, 0, false));

        // Absurd free-space reserve refuses to start.
        IllegalStateException reserve = assertThrows(IllegalStateException.class,
                () -> new FileSystemObjectStorage(root.toString(), 10, 10, Long.MAX_VALUE / 2, false));
        assertTrue(reserve.getMessage().contains("free-space"), reserve.getMessage());
    }

    @Test
    void backfillCreatesMissingChecksumsOnStartup() throws Exception {
        Path root = Files.createDirectories(tempRoot.resolve("backfill"));
        Files.createDirectories(root.resolve("sub"));
        byte[] content = "pre-existing".getBytes(StandardCharsets.UTF_8);
        Files.write(root.resolve("sub/blob.bin"), content);

        FileSystemObjectStorage storage = new FileSystemObjectStorage(
                root.toString(), 1024, 1024 * 1024, 0, true);
        assertArrayEquals(content, storage.get("sub/blob.bin"));
        assertTrue(Files.exists(root.resolve("sub/blob.bin.sha256")));
    }

    @Test
    void concurrentPutsOfDistinctKeysAllLandIntact() throws Exception {
        FileSystemObjectStorage storage = storage();
        int threads = 8;
        Thread[] workers = new Thread[threads];
        for (int i = 0; i < threads; i++) {
            int n = i;
            workers[i] = new Thread(() -> {
                byte[] data = ("payload-" + n).getBytes(StandardCharsets.UTF_8);
                storage.put("bulk/item-" + n + ".bin", data, "application/octet-stream");
            });
        }
        for (Thread t : workers) {
            t.start();
        }
        for (Thread t : workers) {
            t.join();
        }
        for (int i = 0; i < threads; i++) {
            byte[] expected = ("payload-" + i).getBytes(StandardCharsets.UTF_8);
            assertArrayEquals(expected, storage.get("bulk/item-" + i + ".bin"));
        }
        long expectedTotal = Arrays.stream(workers).count() * 0;
        assertTrue(storage.usedBytes() > expectedTotal);
    }
}
