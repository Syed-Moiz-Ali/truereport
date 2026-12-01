package com.truereport.reports;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QA-E1: the application must refuse to start without an explicit public
 * base URL instead of silently serving customer links from localhost.
 */
class PublicBaseUrlGuardTest {

    @Test
    void blankValueFailsFast() {
        assertThrows(IllegalStateException.class, () -> new PublicBaseUrlGuard(""));
        assertThrows(IllegalStateException.class, () -> new PublicBaseUrlGuard("   "));
        assertThrows(IllegalStateException.class, () -> new PublicBaseUrlGuard(null));
    }

    @Test
    void configuredValueIsKept() {
        PublicBaseUrlGuard guard = new PublicBaseUrlGuard("http://localhost:8090");
        assertEquals("http://localhost:8090", guard.baseUrl());
    }
}
