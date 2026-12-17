package com.truereport.tenancy;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * M4-01 entity roundtrip against the real schema (Hibernate validates the
 * CHAR(7) colour mapping at startup): brand fields default to NULL - inherit
 * the platform default - and persist per organisation without cross-talk.
 * Every mutation rolls back with the test transaction.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
@Transactional
class OrganisationBrandPersistenceTest {

    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private jakarta.persistence.EntityManager entityManager;

    @Test
    void brandFieldsAreNullableAndRoundtripPerOrganisation() {
        String run = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        Organisation first = organisations.save(
                new Organisation("Brand Persist A " + run, "brand-persist-a-" + run));
        Organisation second = organisations.save(
                new Organisation("Brand Persist B " + run, "brand-persist-b-" + run));
        entityManager.flush();
        entityManager.clear();

        // Unbranded: every field NULL, i.e. platform defaults.
        Organisation reloaded = organisations.findById(first.getId()).orElseThrow();
        assertNull(reloaded.getBrandName());
        assertNull(reloaded.getLogoKey());
        assertNull(reloaded.getPrimaryColor());
        assertNull(reloaded.getAccentColor());
        assertNull(reloaded.getSupportEmail());

        reloaded.setBrandName("Acme Inspect");
        reloaded.setLogoKey(BrandAssetService.logoKey(reloaded.getId(), "png"));
        reloaded.setPrimaryColor("#006C49");
        reloaded.setAccentColor("#FFB300");
        reloaded.setSupportEmail("support@acme.test");
        organisations.saveAndFlush(reloaded);
        entityManager.clear();

        Organisation a = organisations.findById(first.getId()).orElseThrow();
        Organisation b = organisations.findById(second.getId()).orElseThrow();
        assertEquals("Acme Inspect", a.getBrandName());
        assertEquals(BrandAssetService.logoKey(a.getId(), "png"), a.getLogoKey());
        assertEquals("#006C49", a.getPrimaryColor());
        assertEquals("#FFB300", a.getAccentColor());
        assertEquals("support@acme.test", a.getSupportEmail());
        // Brand belongs to the org row only: the other organisation stays default.
        assertNull(b.getBrandName());
        assertNull(b.getPrimaryColor());
    }
}
