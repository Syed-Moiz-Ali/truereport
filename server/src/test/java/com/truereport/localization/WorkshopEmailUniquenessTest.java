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
        "DB_URL=jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8",
        "DB_USER=truereport",
        "DB_PASSWORD=${DB_PASSWORD}",
        "JWT_SECRET=${JWT_SECRET}",
        "APP_ENCRYPTION_KEY=${APP_ENCRYPTION_KEY}",
        "APP_ENCRYPTION_KEY_PREVIOUS=${APP_ENCRYPTION_KEY_PREVIOUS:}",
        "APP_PII_KEYS=${APP_PII_KEYS:}",
        "APP_PII_ACTIVE_KEY_ID=${APP_PII_ACTIVE_KEY_ID:v1}",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev"
})
class WorkshopEmailUniquenessTest {

    @Autowired
    private PlatformWorkshopService workshops;
    @Autowired
    private com.truereport.tenancy.WorkshopRepository workshopRepository;

    private final List<UUID> created = new ArrayList<>();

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
                        "B5 Alpha", null, "B5 Branch", "qb5.dup@truereport.test", "Asia/Dubai");
        WorkshopDtos.WorkshopDto createdWorkshop = workshops.create(platformAdmin(), first, null);
        created.add(createdWorkshop.id());

        PlatformWorkshopService.WorkshopCreateRequest clash =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Beta", null, "Other Branch", "QB5.DUP@truereport.test", "Asia/Dubai");
        ApiException thrown = assertThrows(ApiException.class,
                () -> workshops.create(platformAdmin(), clash, null));
        assertEquals(HttpStatus.CONFLICT, thrown.status());
        assertEquals("WORKSHOP_EMAIL_EXISTS", thrown.code());
    }

    @Test
    void repeatedNameWithDifferentEmailIsAllowed() {
        PlatformWorkshopService.WorkshopCreateRequest first =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Shared Name", null, "Branch One", "qb5.one@truereport.test", "Asia/Dubai");
        created.add(workshops.create(platformAdmin(), first, null).id());

        PlatformWorkshopService.WorkshopCreateRequest second =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Shared Name", null, "Branch Two", "qb5.two@truereport.test", "Asia/Dubai");
        created.add(workshops.create(platformAdmin(), second, null).id());
    }

    @Test
    void updateToTakenEmailIsRejected() {
        PlatformWorkshopService.WorkshopCreateRequest first =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Gamma", null, null, "qb5.gamma@truereport.test", "Asia/Dubai");
        created.add(workshops.create(platformAdmin(), first, null).id());
        PlatformWorkshopService.WorkshopCreateRequest second =
                new PlatformWorkshopService.WorkshopCreateRequest(
                        "B5 Delta", null, null, "qb5.delta@truereport.test", "Asia/Dubai");
        UUID secondId = workshops.create(platformAdmin(), second, null).id();
        created.add(secondId);

        PlatformWorkshopService.WorkshopUpdateRequest clash =
                new PlatformWorkshopService.WorkshopUpdateRequest(
                        null, null, null, "qb5.gamma@truereport.test", null);
        ApiException thrown = assertThrows(ApiException.class,
                () -> workshops.update(platformAdmin(), secondId, clash, null));
        assertEquals("WORKSHOP_EMAIL_EXISTS", thrown.code());
    }
}
