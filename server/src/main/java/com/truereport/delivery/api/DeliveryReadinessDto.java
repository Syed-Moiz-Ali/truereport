package com.truereport.delivery.api;

/**
 * FIX.4/IMP-47 readiness snapshot for the workshop UI. Counts only — never
 * allowlist values or recipient addresses. The per-job verdicts
 * ({@code emailRecipientAllowed}/{@code phoneRecipientAllowed}) are null
 * unless a {@code jobId} was supplied, and null when the job has no
 * recorded recipient for that channel.
 */
public record DeliveryReadinessDto(
        boolean emailEnabled,
        boolean smsEnabled,
        boolean whatsappEnabled,
        boolean allowlistEnforced,
        int emailRecipientCount,
        int phoneRecipientCount,
        LastOutcomeDto lastOutcome,
        Boolean emailRecipientAllowed,
        Boolean phoneRecipientAllowed
) {

    public record LastOutcomeDto(String status, String channel, String createdAt) {
    }
}
