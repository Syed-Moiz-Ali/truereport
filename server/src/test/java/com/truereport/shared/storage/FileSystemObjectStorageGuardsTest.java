package com.truereport.shared.storage;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Comparator;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (shared/storage): FileSystemObjectStorage fault branches not
 * reachable through the happy-path suite — filesystem-root refusal, put
 * blocked by a regular file in the key path, free-space probe and usage
 * scan against a vanished root, and delete blocked by a non-empty checksum
 * directory. Fault-injection-free branches (atomic-move refusal, checksum
 * mismatch on write, SHA-256 unavailability) cannot be triggered without
 * OS-level fault injection and stay documented gaps.
 */
class FileSystemObjectStorageGuardsTest {

    @TempDir
    private Path tempRoot;

    private FileSystemObjectStorage storageAt(Path root) {
        return new FileSystemObjectStorage(root.toString(), 1024, 1_000_000, 0, false);
    }

    private static void deleteTree(Path root) throws Exception {
        if (root == null || !Files.exists(root)) {
            return;
        }
        try (Stream<Path> walk = Files.walk(root)) {
            for (Path path : walk.sorted(Comparator.reverseOrder()).toList()) {
                Files.deleteIfExists(path);
            }
        }
    }

    @Test
    void constructorRejectsFilesystemRoot() {
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> new FileSystemObjectStorage("/", 10, 10, 0, false));
        assertTrue(error.getMessage().contains("cannot be the filesystem root"));
    }

    @Test
    void putBlockedByRegularFileInKeyPath() throws Exception {
        Path root = Files.createDirectories(tempRoot.resolve("blocked"));
        Files.writeString(root.resolve("segment"), "not a directory");
        FileSystemObjectStorage storage = storageAt(root);

        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> storage.put("segment/nested/object.bin", new byte[]{1}, "application/octet-stream"));
        assertTrue(error.getMessage().contains("Unable to store object"));
    }

    @Test
    void putAgainstVanishedRootReportsFreeSpaceProbeFailure() throws Exception {
        Path root = Files.createDirectories(tempRoot.resolve("vanished-put"));
        FileSystemObjectStorage storage = storageAt(root);
        deleteTree(root);

        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> storage.put("object.bin", new byte[]{1}, "application/octet-stream"));
        assertTrue(error.getMessage().contains("Unable to read filesystem free space"),
                "getFileStore on a missing root must surface as an IO failure: " + error.getMessage());
    }

    @Test
    void deleteAgainstVanishedRootReportsUsageScanFailure() throws Exception {
        Path root = Files.createDirectories(tempRoot.resolve("vanished-delete"));
        FileSystemObjectStorage storage = storageAt(root);
        deleteTree(root);

        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> storage.delete("object.bin"));
        assertTrue(error.getMessage().contains("Unable to calculate storage usage"),
                "usage scan over a missing root must fail contained: " + error.getMessage());
    }

    @Test
    void deleteBlockedByNonEmptyChecksumDirectory() throws Exception {
        Path root = Files.createDirectories(tempRoot.resolve("blocked-delete"));
        FileSystemObjectStorage storage = storageAt(root);
        storage.put("object.bin", new byte[]{1, 2, 3}, "application/octet-stream");

        // Replace the checksum file with a non-empty directory so the
        // checksum cleanup inside delete() fails with an IOException.
        Path checksum = root.resolve("object.bin.sha256");
        Files.delete(checksum);
        Files.createDirectories(checksum);
        Files.writeString(checksum.resolve("occupant"), "x");

        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> storage.delete("object.bin"));
        assertTrue(error.getMessage().contains("Unable to delete object"));
    }

    @Test
    void accessorsReflectRootAndFreeSpace() throws Exception {
        Path root = Files.createDirectories(tempRoot.resolve("accessors"));
        FileSystemObjectStorage storage = storageAt(root);
        assertEquals(root.toAbsolutePath().normalize(), storage.root());
        assertEquals(0, storage.usedBytes());
        assertTrue(storage.freeBytes() >= 0);

        storage.put("a.bin", new byte[]{1, 2}, "application/octet-stream");
        assertEquals(2, storage.usedBytes());
    }
}
