package com.truereport.dataprivacy;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.time.Duration;

/**
 * M6-09 organisation data rights (PDPL/GDPR-shaped export and delete).
 * {@code exportLinkTtl} bounds the single-use download link,
 * {@code exportRetentionDays} bounds how long a bundle stays in storage, and
 * {@code exportPollMs} is the worker cadence. This is an engineering feature,
 * not legal advice - the legal posture is Q92.
 */
@ConfigurationProperties(prefix = "truereport.data-rights")
public record DataRightsProperties(Duration exportLinkTtl, int exportRetentionDays,
                                   long exportPollMs) {

    public DataRightsProperties {
        exportLinkTtl = exportLinkTtl == null || exportLinkTtl.isNegative()
                || exportLinkTtl.isZero() ? Duration.ofMinutes(15) : exportLinkTtl;
        exportRetentionDays = exportRetentionDays <= 0 ? 7 : exportRetentionDays;
        exportPollMs = exportPollMs <= 0 ? 15000 : exportPollMs;
    }
}
