package com.truereport.reports;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Fails fast at startup when no public base URL is configured.
 *
 * <p>Public links, QR payloads and PDF links are built from this host. A silent
 * {@code localhost} default once shipped customer-facing URLs that pointed at
 * a dead/hijacked port (QA-E1), so production must set
 * {@code PUBLIC_BASE_URL} explicitly (local development uses
 * {@code http://localhost:8090}).
 */
@Component
public class PublicBaseUrlGuard {

    private final String publicBaseUrl;

    public PublicBaseUrlGuard(
            @Value("${truereport.report.public-base-url:}") String publicBaseUrl) {
        this.publicBaseUrl = publicBaseUrl == null ? "" : publicBaseUrl.trim();
        if (this.publicBaseUrl.isBlank()) {
            throw new IllegalStateException(
                    "PUBLIC_BASE_URL is not configured: set the truereport.report.public-base-url "
                            + "property (PUBLIC_BASE_URL env) to the public API host, "
                            + "e.g. http://localhost:8090 for local development");
        }
    }

    public String baseUrl() {
        return publicBaseUrl;
    }
}
