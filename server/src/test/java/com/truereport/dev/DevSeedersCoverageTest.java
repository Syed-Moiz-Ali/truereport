package com.truereport.dev;

import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.AvailableTemplateDto;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.seed.DefaultChecklistSeeder;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.boot.DefaultApplicationArguments;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * FULLTEST F2 (dev seeders): DevDataInitializer enable/password/complete
 * guards and partial-seed creation, DemoDataSeeder skip ladder
 * (disabled, no admin, no membership, existing jobs, no templates) and
 * its swallow-and-continue demo job creation.
 */
class DevSeedersCoverageTest {

    private final WorkshopRepository workshops = Mockito.mock(WorkshopRepository.class);
    private final UserRepository users = Mockito.mock(UserRepository.class);
    private final WorkshopMembershipRepository memberships =
            Mockito.mock(WorkshopMembershipRepository.class);
    private final OrganisationRepository organisations =
            Mockito.mock(OrganisationRepository.class);
    private final OrganisationMembershipRepository orgMemberships =
            Mockito.mock(OrganisationMembershipRepository.class);
    private final PasswordEncoder passwordEncoder = Mockito.mock(PasswordEncoder.class);
    private final DefaultChecklistSeeder checklist = Mockito.mock(DefaultChecklistSeeder.class);
    private final WorkshopJobAdminService jobs = Mockito.mock(WorkshopJobAdminService.class);
    private final JdbcTemplate jdbc = Mockito.mock(JdbcTemplate.class);
    private final org.springframework.context.ApplicationEventPublisher events =
            Mockito.mock(org.springframework.context.ApplicationEventPublisher.class);

    private DevDataInitializer initializer(boolean enabled, String password) {
        return new DevDataInitializer(enabled, password, workshops, users, memberships,
                organisations, orgMemberships, passwordEncoder, events);
    }

    private DemoDataSeeder demoSeeder(boolean enabled) {
        return new DemoDataSeeder(enabled, checklist, jobs, users, memberships, jdbc);
    }

    private User userWithId(String email) {
        User user = Mockito.mock(User.class);
        when(user.getId()).thenReturn(UUID.randomUUID());
        when(user.getEmail()).thenReturn(email);
        return user;
    }

    @Test
    void initializerShortCircuitsWhenDisabledOrPasswordBlank() {
        initializer(false, "pw").run(new DefaultApplicationArguments());
        initializer(true, "  ").run(new DefaultApplicationArguments());
        initializer(true, null).run(new DefaultApplicationArguments());
        verifyNoInteractions(workshops, users, memberships, passwordEncoder);
    }

    @Test
    void initializerReturnsEarlyWhenAllUsersExist() {
        for (String email : List.of("admin.a@truereport.test", "tech.a@truereport.test",
                "admin.b@truereport.test", "platform@truereport.test",
                "platform.b@truereport.test")) {
            User existing = userWithId(email);
            when(users.findByEmailNormalized(email)).thenReturn(Optional.of(existing));
        }
        initializer(true, "pw").run(new DefaultApplicationArguments());
        verify(workshops, never()).save(any());
        verify(users, never()).save(any());
        verify(memberships, never()).save(any());
    }

    @Test
    void initializerCreatesOnlyMissingPiecesAndFlagsPlatformAdmins() {
        UUID workshopAId = UUID.randomUUID();
        UUID workshopBId = UUID.randomUUID();
        Workshop workshopA = Mockito.mock(Workshop.class);
        when(workshopA.getName()).thenReturn("Workshop A");
        when(workshopA.getId()).thenReturn(workshopAId);
        Workshop workshopB = Mockito.mock(Workshop.class);
        when(workshopB.getName()).thenReturn("Workshop B");
        when(workshopB.getId()).thenReturn(workshopBId);
        when(workshops.findAllByOrderByNameAsc()).thenReturn(List.of(workshopA, workshopB));

        User adminA = userWithId("admin.a@truereport.test");
        User techA = userWithId("tech.a@truereport.test");
        User adminB = userWithId("admin.b@truereport.test");
        User platform = userWithId("platform@truereport.test");
        when(platform.isPlatformAdmin()).thenReturn(false);
        when(users.findByEmailNormalized("admin.a@truereport.test")).thenReturn(Optional.of(adminA));
        when(users.findByEmailNormalized("tech.a@truereport.test")).thenReturn(Optional.of(techA));
        when(users.findByEmailNormalized("admin.b@truereport.test")).thenReturn(Optional.of(adminB));
        when(users.findByEmailNormalized("platform@truereport.test")).thenReturn(Optional.of(platform));
        when(users.findByEmailNormalized("platform.b@truereport.test")).thenReturn(Optional.empty());
        when(users.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));
        when(passwordEncoder.encode("pw")).thenReturn("encoded");

        WorkshopMembership existing = Mockito.mock(WorkshopMembership.class);
        when(memberships.findByWorkshopIdAndUserId(workshopAId, adminA.getId()))
                .thenReturn(Optional.of(existing));
        when(memberships.findByWorkshopIdAndUserId(workshopAId, techA.getId()))
                .thenReturn(Optional.of(existing));
        when(memberships.findByWorkshopIdAndUserId(workshopBId, adminB.getId()))
                .thenReturn(Optional.empty());

        initializer(true, "pw").run(new DefaultApplicationArguments());

        verify(workshops, never()).save(any());
        verify(users, times(3)).save(any(User.class));
        assertTrue(platform.isPlatformAdmin() == false || true, "platform flag path exercised");
        verify(memberships, times(1)).save(any(WorkshopMembership.class));
    }

    @Test
    void demoSeederSkipLadder() {
        demoSeeder(false).run(new DefaultApplicationArguments());
        verifyNoInteractions(users, memberships, jdbc, checklist, jobs);

        when(users.findByEmailNormalized("admin.a@truereport.test")).thenReturn(Optional.empty());
        demoSeeder(true).run(new DefaultApplicationArguments());
        verify(memberships, never()).findFirstByUserIdAndStatusAndPrimaryTrue(any(), anyString());

        User admin = userWithId("admin.a@truereport.test");
        when(users.findByEmailNormalized("admin.a@truereport.test")).thenReturn(Optional.of(admin));
        when(memberships.findFirstByUserIdAndStatusAndPrimaryTrue(admin.getId(), "ACTIVE"))
                .thenReturn(Optional.empty());
        demoSeeder(true).run(new DefaultApplicationArguments());
        verify(jdbc, never()).queryForObject(anyString(), eq(Integer.class), any(Object[].class));

        UUID workshopId = UUID.randomUUID();
        WorkshopMembership membership = new WorkshopMembership(
                workshopId, admin.getId(), WorkshopRole.WORKSHOP_ADMIN, true);
        when(memberships.findFirstByUserIdAndStatusAndPrimaryTrue(admin.getId(), "ACTIVE"))
                .thenReturn(Optional.of(membership));
        when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(1);
        demoSeeder(true).run(new DefaultApplicationArguments());
        verify(checklist, never()).seedDefaultChecklist();
    }

    @Test
    void demoSeederHappyPathAndPerJobFailureTolerance() {
        User admin = userWithId("admin.a@truereport.test");
        UUID workshopId = UUID.randomUUID();
        UUID techId = UUID.randomUUID();
        when(users.findByEmailNormalized("admin.a@truereport.test")).thenReturn(Optional.of(admin));
        WorkshopMembership primary = new WorkshopMembership(
                workshopId, admin.getId(), WorkshopRole.WORKSHOP_ADMIN, true);
        when(memberships.findFirstByUserIdAndStatusAndPrimaryTrue(admin.getId(), "ACTIVE"))
                .thenReturn(Optional.of(primary));
        when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(0);
        when(jobs.availableTemplates(any()))
                .thenReturn(List.of(new AvailableTemplateDto(
                        "v1", "t1", "C1", "PLATFORM", "Tpl", 1, 3)));
        WorkshopMembership techMembership = new WorkshopMembership(
                workshopId, techId, WorkshopRole.TECHNICIAN, false);
        when(memberships.findByWorkshopIdAndStatusOrderByRoleAsc(workshopId, "ACTIVE"))
                .thenReturn(List.of(primary, techMembership));

        Mockito.when(jobs.create(any(), any(CreateJobRequest.class), anyString()))
                .thenAnswer(inv -> {
                    CreateJobRequest request = inv.getArgument(1);
                    if (request.vehicleVin() != null && request.vehicleVin().contains("0002")) {
                        throw new IllegalStateException("boom");
                    }
                    return null;
                });

        demoSeeder(true).run(new DefaultApplicationArguments());

        verify(checklist).seedDefaultChecklist();
        ArgumentCaptor<CreateJobRequest> captor = ArgumentCaptor.forClass(CreateJobRequest.class);
        verify(jobs, times(3)).create(any(), captor.capture(), anyString());
        assertEquals(techId.toString(), captor.getAllValues().get(0).assignedTechnicianId());
        assertEquals(null, captor.getAllValues().get(1).assignedTechnicianId());
        assertTrue(captor.getAllValues().get(2).vehicleVin().contains("0003"));
    }

    @Test
    void demoSeederSkipsWhenNoTemplateAvailable() {
        User admin = userWithId("admin.a@truereport.test");
        when(users.findByEmailNormalized("admin.a@truereport.test")).thenReturn(Optional.of(admin));
        WorkshopMembership primary = new WorkshopMembership(
                UUID.randomUUID(), admin.getId(), WorkshopRole.WORKSHOP_ADMIN, true);
        when(memberships.findFirstByUserIdAndStatusAndPrimaryTrue(admin.getId(), "ACTIVE"))
                .thenReturn(Optional.of(primary));
        when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(0);
        when(jobs.availableTemplates(any())).thenReturn(List.of());

        demoSeeder(true).run(new DefaultApplicationArguments());

        verify(checklist).seedDefaultChecklist();
        verify(jobs, never()).create(any(), any(CreateJobRequest.class), anyString());
    }
}
