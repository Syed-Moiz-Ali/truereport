package com.truereport.billing;

import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * M3-02: usage meter increments target the current UTC month row (lazy period
 * rollover) and reads default to zero without a row.
 */
class UsageServiceTest {

    private static final Instant NOW = Instant.parse("2026-12-17T09:30:00Z");

    private final UUID orgId = UUID.randomUUID();

    private UsageCounterRepository counters;
    private OrganisationRepository organisations;
    private UsageService service;

    @BeforeEach
    void setUp() {
        counters = mock(UsageCounterRepository.class);
        organisations = mock(OrganisationRepository.class);
        service = new UsageService(counters, organisations, Clock.fixed(NOW, ZoneOffset.UTC));
    }

    @Test
    void currentPeriodIsTheUtcMonthStart() {
        assertEquals(LocalDate.of(2026, 12, 1), service.currentPeriodStart());
    }

    @Test
    void incrementJobsUpsertsThenAddsOneJobToTheCurrentPeriod() {
        service.incrementJobs(orgId);

        verify(counters).insertIfAbsent(eq(orgId), eq(LocalDate.of(2026, 12, 1)),
                eq(LocalDateTime.ofInstant(NOW, ZoneOffset.UTC)));
        verify(counters).increment(eq(orgId), eq(LocalDate.of(2026, 12, 1)), eq(1), eq(0),
                eq(0L), eq(LocalDateTime.ofInstant(NOW, ZoneOffset.UTC)));
    }

    @Test
    void incrementDeliveriesAddsOneDeliveryOnly() {
        service.incrementDeliveries(orgId);

        verify(counters).increment(orgId, LocalDate.of(2026, 12, 1), 0, 1, 0L,
                LocalDateTime.ofInstant(NOW, ZoneOffset.UTC));
    }

    @Test
    void addStorageBytesAddsBytesAndIgnoresNonPositiveValues() {
        service.addStorageBytes(orgId, 2048);
        verify(counters).insertIfAbsent(eq(orgId), eq(LocalDate.of(2026, 12, 1)), any());
        verify(counters).increment(eq(orgId), eq(LocalDate.of(2026, 12, 1)), eq(0), eq(0),
                eq(2048L), any());

        service.addStorageBytes(orgId, 0);
        service.addStorageBytes(orgId, -5);
        org.mockito.Mockito.verifyNoMoreInteractions(counters);
    }

    @Test
    void aNewMonthIsANewPeriodKeySoTheMeterResetsLazily() {
        // January's row is full; the service never reads it for a February clock.
        LocalDate january = LocalDate.of(2026, 1, 1);
        when(counters.findJobsCreated(orgId, january)).thenReturn(Optional.of(50));

        UsageService february = new UsageService(counters, organisations,
                Clock.fixed(Instant.parse("2026-02-03T00:00:00Z"), ZoneOffset.UTC));
        when(counters.findJobsCreated(orgId, LocalDate.of(2026, 2, 1))).thenReturn(Optional.empty());
        when(counters.findDeliveriesSent(orgId, LocalDate.of(2026, 2, 1))).thenReturn(Optional.empty());
        when(counters.findStorageBytes(orgId, LocalDate.of(2026, 2, 1))).thenReturn(Optional.empty());

        assertEquals(0, february.jobsCreated(orgId));
        assertEquals(0, february.deliveriesSent(orgId));
        assertEquals(0L, february.storageBytes(orgId));

        february.incrementJobs(orgId);
        verify(counters).insertIfAbsent(eq(orgId), eq(LocalDate.of(2026, 2, 1)), any());
        verify(counters, never()).findJobsCreated(orgId, january);
    }

    @Test
    void readsReturnStoredValuesOrZero() {
        when(counters.findJobsCreated(orgId, LocalDate.of(2026, 12, 1)))
                .thenReturn(Optional.of(7));
        when(counters.findDeliveriesSent(orgId, LocalDate.of(2026, 12, 1)))
                .thenReturn(Optional.of(3));
        when(counters.findStorageBytes(orgId, LocalDate.of(2026, 12, 1)))
                .thenReturn(Optional.of(99L));

        assertEquals(7, service.jobsCreated(orgId));
        assertEquals(3, service.deliveriesSent(orgId));
        assertEquals(99L, service.storageBytes(orgId));

        when(counters.findJobsCreated(orgId, LocalDate.of(2026, 12, 1))).thenReturn(Optional.empty());
        when(counters.findDeliveriesSent(orgId, LocalDate.of(2026, 12, 1))).thenReturn(Optional.empty());
        when(counters.findStorageBytes(orgId, LocalDate.of(2026, 12, 1))).thenReturn(Optional.empty());
        assertEquals(0, service.jobsCreated(orgId));
        assertEquals(0, service.deliveriesSent(orgId));
        assertEquals(0L, service.storageBytes(orgId));
    }

    @Test
    void theDemoTenantIsExcludedFromEveryMeter() {
        // M7-04 §G.5: the is_demo flag - not the slug - excludes the tenant.
        when(organisations.existsByIdAndIsDemoTrue(orgId)).thenReturn(true);

        service.incrementJobs(orgId);
        service.incrementDeliveries(orgId);
        service.addStorageBytes(orgId, 4096);

        verify(counters, never()).insertIfAbsent(any(), any(), any());
        verify(counters, never()).increment(any(), any(), org.mockito.ArgumentMatchers.anyInt(),
                org.mockito.ArgumentMatchers.anyInt(), org.mockito.ArgumentMatchers.anyLong(),
                any());
    }
}
