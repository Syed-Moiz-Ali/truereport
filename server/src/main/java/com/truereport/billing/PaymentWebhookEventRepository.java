package com.truereport.billing;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface PaymentWebhookEventRepository extends JpaRepository<PaymentWebhookEvent, UUID> {

    /** Idempotency key: a redelivered (provider, event) pair must never pay twice. */
    boolean existsByProviderAndProviderEventId(String provider, String providerEventId);
}
