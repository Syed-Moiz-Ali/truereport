package com.truereport.billing;

import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M3-01 foundation against the real schema: the seeded plan catalogue
 * round-trips through the entity, and the trial start is one-per-organisation
 * with its SUBSCRIPTION_STARTED event.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class BillingFoundationIntegrationTest {

    @Autowired
    private PlanRepository plans;
    @Autowired
    private SubscriptionRepository subscriptions;
    @Autowired
    private SubscriptionEventRepository events;
    @Autowired
    private SubscriptionService service;
    @Autowired
    private OrganisationRepository organisations;

    private final List<UUID> orgIds = new ArrayList<>();

    @AfterEach
    void cleanup() {
        for (UUID orgId : orgIds) {
            subscriptions.findByOrganisationId(orgId).ifPresent(subscription -> {
                events.deleteAll(events.findBySubscriptionIdOrderByOccurredAtAsc(
                        subscription.getId()));
                subscriptions.delete(subscription);
            });
            organisations.deleteById(orgId);
        }
        orgIds.clear();
    }

    @Test
    void seededPlansRoundTripThroughTheEntity() {
        List<String> tiers = plans.findByActiveTrueOrderBySortOrderAsc().stream()
                .map(Plan::getCode)
                .filter(code -> List.of("STARTER", "GROWTH", "ENTERPRISE").contains(code))
                .toList();
        assertEquals(List.of("STARTER", "GROWTH", "ENTERPRISE"), tiers,
                "catalogue order follows sort_order");

        Plan starter = plans.findByCode(Plan.STARTER_CODE).orElseThrow();
        assertEquals("Starter", starter.getName());
        assertEquals(14900L, starter.getPriceMinor());
        assertEquals("AED", starter.getCurrency());
        assertEquals(500, starter.getVatRateBps());
        assertEquals(5, starter.getIncludedSeats());
        assertEquals(1, starter.getIncludedBranches());
        assertEquals(200, starter.getIncludedJobsMonthly());
        assertEquals(10737418240L, starter.getStorageSoftBytes());
        assertEquals(500, starter.getDeliveriesSoftMonthly());
        assertTrue(starter.isActive());
        assertEquals(1, starter.getSortOrder());
        assertNotNull(starter.getId());
        assertNotNull(starter.getCreatedAt());
    }

    @Test
    void startTrialCreatesOneSubscriptionAndEventPerOrganisation() {
        Organisation organisation = organisations.save(new Organisation(
                "M301 Org " + UUID.randomUUID(), "m301-" + UUID.randomUUID()));
        orgIds.add(organisation.getId());

        assertTrue(service.findForOrg(organisation.getId()).isEmpty());

        LocalDateTime before = LocalDateTime.now(java.time.ZoneOffset.UTC).minusMinutes(1);
        Subscription created = service.startTrial(organisation.getId());

        assertNotNull(created.getId());
        assertEquals(organisation.getId(), created.getOrganisationId());
        assertEquals(plans.findByCode(Plan.STARTER_CODE).orElseThrow().getId(),
                created.getPlanId());
        assertEquals(SubscriptionStatus.TRIALING, created.getStatus());
        assertEquals("MANUAL", created.getProvider());
        assertNull(created.getGatewayRef());
        assertNull(created.getGraceEndsAt());
        assertNotNull(created.getTrialEndsAt());
        assertEquals(created.getCurrentPeriodEnd(), created.getTrialEndsAt());
        assertEquals(SubscriptionLifecycle.trialEnd(created.getCurrentPeriodStart()),
                created.getTrialEndsAt());
        assertTrue(created.getTrialEndsAt().isAfter(before.plusDays(13)));

        // Round-trip through the repository and the unique org FK.
        Subscription reread = service.findForOrg(organisation.getId()).orElseThrow();
        assertEquals(created.getId(), reread.getId());
        assertEquals(SubscriptionStatus.TRIALING, reread.getStatus());

        // Idempotent: a second start returns the same row, no second event.
        assertEquals(created.getId(), service.startTrial(organisation.getId()).getId());
        List<SubscriptionEvent> trail =
                events.findBySubscriptionIdOrderByOccurredAtAsc(created.getId());
        assertEquals(1, trail.size());
        assertEquals(SubscriptionEvent.SUBSCRIPTION_STARTED, trail.get(0).getEventType());
        assertEquals(created.getId(), trail.get(0).getSubscriptionId());
        assertNotNull(trail.get(0).getOccurredAt());
        assertTrue(trail.get(0).getPayloadJson().contains("\"planCode\":\"STARTER\""));
    }
}
