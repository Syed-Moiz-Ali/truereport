package com.truereport.demo;

import com.truereport.shared.leases.WorkerLeaseService;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * M7-04: the weekly demo refresh is opt-in, runs under the M6-05 worker lease
 * and never lets a failure escape the scheduler thread.
 */
class DemoRefreshSchedulerTest {

    private final DemoOrgService demo = mock(DemoOrgService.class);
    private final WorkerLeaseService leases = mock(WorkerLeaseService.class);

    @Test
    void refreshIsDisabledByDefault() {
        DemoRefreshScheduler scheduler = new DemoRefreshScheduler(demo, leases, false);

        scheduler.scheduled();

        verifyNoInteractions(demo, leases);
    }

    @Test
    void anotherInstancesLeaseSkipsTheTick() {
        when(leases.tryAcquire(anyString(), any(java.time.Duration.class))).thenReturn(false);
        DemoRefreshScheduler scheduler = new DemoRefreshScheduler(demo, leases, true);

        scheduler.scheduled();

        verify(demo, never()).refresh();
        verify(leases, never()).release(anyString());
    }

    @Test
    void anAcquiredLeaseRefreshesAndReleases() {
        when(leases.tryAcquire(anyString(), any(java.time.Duration.class))).thenReturn(true);
        when(demo.refresh()).thenReturn(new DemoOrgService.DemoRefreshResult(
                "org", "branch", 4, 1, 1));
        DemoRefreshScheduler scheduler = new DemoRefreshScheduler(demo, leases, true);

        scheduler.scheduled();

        verify(demo).refresh();
        verify(leases).release(DemoRefreshScheduler.WORKER_LEASE);
    }

    @Test
    void aFailedRefreshIsLoggedAndTheLeaseReleased() {
        when(leases.tryAcquire(anyString(), any(java.time.Duration.class))).thenReturn(true);
        when(demo.refresh()).thenThrow(new IllegalStateException("boom"));
        DemoRefreshScheduler scheduler = new DemoRefreshScheduler(demo, leases, true);

        assertDoesNotThrow(scheduler::scheduled);

        verify(leases).release(DemoRefreshScheduler.WORKER_LEASE);
    }
}
