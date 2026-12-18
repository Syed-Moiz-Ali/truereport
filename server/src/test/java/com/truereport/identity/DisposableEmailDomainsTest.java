package com.truereport.identity;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M7-02: the disposable-domain blocklist - bundled list by default,
 * case-insensitive exact and subdomain matches, env/file override, and a
 * configured-but-missing file failing loudly instead of silently disabling
 * the control.
 */
class DisposableEmailDomainsTest {

    @TempDir
    Path tempDir;

    @Test
    void bundledListBlocksKnownDisposableDomains() {
        DisposableEmailDomains domains = new DisposableEmailDomains("");

        assertTrue(domains.isDisposable("someone@mailinator.com"));
        assertTrue(domains.isDisposable("SOMEONE@Mailinator.COM"), "case-insensitive");
        assertTrue(domains.isDisposable("x@inbox.mailinator.com"), "subdomain");
        assertTrue(domains.isDisposable("a@deep.inbox.yopmail.com"));
        assertFalse(domains.isDisposable("owner@truereport.test"));
        assertFalse(domains.isDisposable("owner@gmail.com"));
    }

    @Test
    void malformedEmailsAreNeverDisposable() {
        DisposableEmailDomains domains = new DisposableEmailDomains("");

        assertFalse(domains.isDisposable(null));
        assertFalse(domains.isDisposable(""));
        assertFalse(domains.isDisposable("no-at-sign"));
        assertFalse(domains.isDisposable("trailing@"));
    }

    @Test
    void configuredFileReplacesTheBundledList() throws IOException {
        Path list = tempDir.resolve("domains.txt");
        Files.writeString(list, "# founder-maintained\n\nThrowaway.Example\nsub.blocked.example\n",
                StandardCharsets.UTF_8);

        DisposableEmailDomains domains = new DisposableEmailDomains(list.toString());

        assertTrue(domains.isDisposable("a@throwaway.example"));
        assertTrue(domains.isDisposable("a@x.sub.blocked.example"), "subdomain of an entry");
        assertFalse(domains.isDisposable("a@mailinator.com"),
                "the override is the list, not an addition to the bundled one");
    }

    @Test
    void missingConfiguredFileFailsLoudly() {
        assertThrows(IllegalStateException.class,
                () -> new DisposableEmailDomains(tempDir.resolve("does-not-exist.txt").toString()));
    }
}
