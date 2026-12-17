package com.truereport.tenancy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.storage.ObjectStorage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M4-05 public branding surface over HTTP (M4-white-label §F/§J, Q81):
 * slug resolution without a subdomain, platform defaults for unknown slugs
 * (200, never 404), ETag/cache headers, the public logo with one-day caching,
 * and no leakage of a logo that does not exist.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PublicBrandingApiIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String BRANDED_SLUG = "m405-branded-" + RUN;
    private static final String PLAIN_SLUG = "m405-plain-" + RUN;

    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private BrandAssetService brandAssets;
    @Autowired
    private ObjectStorage storage;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private UUID brandedOrg;
    private UUID plainOrg;
    private byte[] png;

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode branding(String query) {
        ResponseEntity<String> response = client().get()
                .uri("/api/v1/public/branding" + query)
                .retrieve().toEntity(String.class);
        assertEquals(200, response.getStatusCode().value());
        String cacheControl = response.getHeaders().getFirst(HttpHeaders.CACHE_CONTROL);
        assertTrue(cacheControl != null && cacheControl.contains("max-age=86400")
                && cacheControl.contains("public"), "Q81 one-day public cache: " + cacheControl);
        assertTrue(response.getHeaders().getETag() != null, "ETag present");
        try {
            return objectMapper.readTree(response.getBody());
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    @BeforeEach
    void setUp() {
        png = image("png", 12, 12);
        Organisation branded = new Organisation("M405 Branded " + RUN, BRANDED_SLUG);
        branded.setBrandName("Acme Inspections");
        branded.setPrimaryColor("#123456");
        branded.setAccentColor("#654321");
        branded.setSupportEmail("help@acme.test");
        brandedOrg = organisations.save(branded).getId();
        brandAssets.saveLogo(brandedOrg, "image/png", png);
        plainOrg = organisations.save(new Organisation("M405 Plain " + RUN, PLAIN_SLUG)).getId();
    }

    @Test
    void brandedSlugReturnsTheOrganisationPresentation() {
        JsonNode body = branding("?slug=" + BRANDED_SLUG);
        assertEquals("Acme Inspections", body.get("brandName").asText());
        assertEquals("#123456", body.get("primaryColor").asText());
        assertEquals("#654321", body.get("accentColor").asText());
        assertEquals("help@acme.test", body.get("supportEmail").asText());
        assertEquals("/api/v1/public/branding/logo?slug=" + BRANDED_SLUG,
                body.get("logoUrl").asText());
    }

    @Test
    void unknownOrMissingSlugReturnsThePlatformDefaultsWith200() {
        for (String query : List.of("?slug=does-not-exist-" + RUN, "")) {
            JsonNode body = branding(query);
            assertEquals("TrueReport", body.get("brandName").asText());
            assertEquals("#006C49", body.get("primaryColor").asText());
            assertEquals("#006C49", body.get("accentColor").asText());
            assertTrue(body.get("logoUrl") == null || body.get("logoUrl").isNull(),
                    "no logo for an unknown slug");
        }
    }

    @Test
    void etagRevalidatesTo304() {
        ResponseEntity<String> first = client().get().uri("/api/v1/public/branding?slug=" + BRANDED_SLUG)
                .retrieve().toEntity(String.class);
        String etag = first.getHeaders().getETag();
        ResponseEntity<String> second = client().get().uri("/api/v1/public/branding?slug=" + BRANDED_SLUG)
                .header(HttpHeaders.IF_NONE_MATCH, etag)
                .retrieve().toEntity(String.class);
        assertEquals(304, second.getStatusCode().value());
    }

    @Test
    void publicLogoIsServedWithSniffedTypeAndCache() {
        ResponseEntity<byte[]> logo = client().get()
                .uri("/api/v1/public/branding/logo?slug=" + BRANDED_SLUG)
                .retrieve().toEntity(byte[].class);
        assertEquals(200, logo.getStatusCode().value());
        assertEquals("image/png", String.valueOf(logo.getHeaders().getContentType()));
        assertEquals("nosniff", logo.getHeaders().getFirst("X-Content-Type-Options"));
        String cacheControl = logo.getHeaders().getFirst(HttpHeaders.CACHE_CONTROL);
        assertTrue(cacheControl != null && cacheControl.contains("max-age=86400")
                && cacheControl.contains("public"), cacheControl);
        assertArrayEquals(png, logo.getBody());

        ResponseEntity<byte[]> revalidated = client().get()
                .uri("/api/v1/public/branding/logo?slug=" + BRANDED_SLUG)
                .header(HttpHeaders.IF_NONE_MATCH, logo.getHeaders().getETag())
                .retrieve().toEntity(byte[].class);
        assertEquals(304, revalidated.getStatusCode().value());
    }

    @Test
    void logoEndpointIsNeutralWhenThereIsNothingToServe() {
        for (String slug : List.of(PLAIN_SLUG, "nobody-" + RUN)) {
            try {
                client().get().uri("/api/v1/public/branding/logo?slug=" + slug)
                        .retrieve().toBodilessEntity();
                org.junit.jupiter.api.Assertions.fail("slug " + slug + " must not serve a logo");
            } catch (org.springframework.web.client.HttpClientErrorException.NotFound expected) {
                // Neutral 404 for both "no logo" and "unknown organisation".
            }
        }
    }

    private static byte[] image(String format, int width, int height) {
        try {
            BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            assertTrue(ImageIO.write(image, format, out), "JDK writer for " + format);
            return out.toByteArray();
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    @AfterEach
    void cleanup() {
        try {
            for (UUID org : List.of(brandedOrg, plainOrg)) {
                if (org == null) {
                    continue;
                }
                for (String extension : List.of("png", "jpg")) {
                    try {
                        storage.delete(BrandAssetService.logoKey(org, extension));
                    } catch (RuntimeException ignored) {
                        // No such object.
                    }
                }
            }
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (UUID org : List.of(brandedOrg, plainOrg)) {
                    if (org != null) {
                        jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)",
                                org.toString());
                    }
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
            // Best-effort cleanup mirrors the other platform API suites.
        }
    }
}
