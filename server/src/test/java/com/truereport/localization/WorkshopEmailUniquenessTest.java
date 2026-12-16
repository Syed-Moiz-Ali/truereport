package com.truereport.localization;

import com.truereport.identity.UserRepository;
import com.truereport.localization.api.WorkshopDtos;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QB-5 / D3: workshop contact email is unique (409 on collision) while the
 * name may repeat. Grandfathered duplicates in the fixture DB are untouched.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.MOCK)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev"
})
class WorkshopEmailUniquenessTest {

    @Autowired
    private PlatformWorkshopService workshops;
    @Autowired
    private com.truereport.tenancy.WorkshopRepository workshopRepository;
    @Autowired
    private com.truereport.tenancy.OrganisationRepository organisationRepository;

    private final List<UUID> created = new ArrayList<>();
    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    private String uniqueEmail(String local) {
        return local + "." + RUN + "@truereport.test";
    }

    private CurrentUser platformAdmin() {
        return new CurrentUser(UUID.randomUUID(), "owner@test", "PLATFORM_ADMIN", null, null);
    }

    @AfterEach
    void cleanup() {
        for (UUID id : created) {
            workshopRepository.findById(id).ifPresent(workshopRepository::delete);
        }
        created.clear();
    }

    @Test
    void duplicateContactEmailIsRejected() {
        PlatformWorkshopService.WorkshopCreateRequest first =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Alpha", null, "B5 Branch", uniqueEmail("qb5.dup"), "Asia/Dubai");
        WorkshopDtos.WorkshopDto createdWorkshop = workshops.create(platformAdmin(), first, null);
        created.add(createdWorkshop.id());

        PlatformWorkshopService.WorkshopCreateRequest clash =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Beta", null, "Other Branch", uniqueEmail("qb5.dup").toUpperCase(), "Asia/Dubai");
        ApiException thrown = assertThrows(ApiException.class,
                () -> workshops.create(platformAdmin(), clash, null));
        assertEquals(HttpStatus.CONFLICT, thrown.status());
        assertEquals("WORKSHOP_EMAIL_EXISTS", thrown.code());
    }

    @Test
    void repeatedNameWithDifferentEmailIsAllowed() {
        PlatformWorkshopService.WorkshopCreateRequest first =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Shared Name", null, "Branch One", uniqueEmail("qb5.one"), "Asia/Dubai");
        created.add(workshops.create(platformAdmin(), first, null).id());

        PlatformWorkshopService.WorkshopCreateRequest second =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Shared Name", null, "Branch Two", uniqueEmail("qb5.two"), "Asia/Dubai");
        created.add(workshops.create(platformAdmin(), second, null).id());
    }

    @Test
    void createMakesLinkedOrganisationWithSlugTimezoneAndContact() {
        String name = "M1-04B " + RUN + " Motors";
        String email = uniqueEmail("org.create");
        WorkshopDtos.WorkshopDto createdWorkshop = workshops.create(platformAdmin(),
                new PlatformWorkshopService.WorkshopCreateRequest(
                        name, null, "Main Branch", email, "Europe/Berlin"), null);
        created.add(createdWorkshop.id());

        var workshop = workshopRepository.findById(createdWorkshop.id()).orElseThrow();
        assertNotNull(workshop.getOrganisationId(), "created workshop must link an organisation");
        var organisation = organisationRepository.findById(workshop.getOrganisationId()).orElseThrow();
        assertEquals("m1-04b-" + RUN + "-motors", organisation.getSlug());
        assertEquals("ACTIVE", organisation.getStatus());
        assertEquals("Europe/Berlin", organisation.getTimezone());
        assertEquals(email, organisation.getContactEmail());

        // Same name again -> suffixed slug, distinct organisation.
        WorkshopDtos.WorkshopDto second = workshops.create(platformAdmin(),
                new PlatformWorkshopService.WorkshopCreateRequest(
                        name, null, "Second Branch", uniqueEmail("org.create2"), "Europe/Berlin"), null);
        created.add(second.id());
        var secondWorkshop = workshopRepository.findById(second.id()).orElseThrow();
        var secondOrg = organisationRepository.findById(secondWorkshop.getOrganisationId()).orElseThrow();
        assertEquals("m1-04b-" + RUN + "-motors-2", secondOrg.getSlug());
    }

    @Test
    void updateToTakenEmailIsRejected() {
        PlatformWorkshopService.WorkshopCreateRequest first =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Gamma", null, null, uniqueEmail("qb5.gamma"), "Asia/Dubai");
        created.add(workshops.create(platformAdmin(), first, null).id());
        PlatformWorkshopService.WorkshopCreateRequest second =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Delta", null, null, uniqueEmail("qb5.delta"), "Asia/Dubai");
        UUID secondId = workshops.create(platformAdmin(), second, null).id();
        created.add(secondId);

        PlatformWorkshopService.WorkshopUpdateRequest clash =
                new PlatformWorkshopService.WorkshopUpdateRequest(
                        null, null, null, uniqueEmail("qb5.gamma"), null);
        ApiException thrown = assertThrows(ApiException.class,
                () -> workshops.update(platformAdmin(), secondId, clash, null));
        assertEquals("WORKSHOP_EMAIL_EXISTS", thrown.code());
    }
}
