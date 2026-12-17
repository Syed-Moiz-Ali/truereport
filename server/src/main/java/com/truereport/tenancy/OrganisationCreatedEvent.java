package com.truereport.tenancy;

import java.util.UUID;

/**
 * M3-01 hook: an organisation row was created, so billing can start its trial
 * subscription. A plain synchronous Spring event - the listener runs inside
 * the creating transaction, so organisation and subscription commit or roll
 * back together. tenancy never depends on billing; billing listens.
 */
public record OrganisationCreatedEvent(UUID organisationId) {
}
