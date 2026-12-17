package com.truereport.tenancy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.support.TestCredentials;
import com.truereport.tenancy.api.OrgBrandingDtos.UpdateBrandingRequest;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M4-02 organisation branding API over HTTP (M4-white-label §F/§J/§L):
 * the ORG permission matrix (OWNER/ADMIN write, AREA_MANAGER read-only,
 * technician 403), contrast validation (422 with ratios), logo lifecycle and
 * cross-organisation isolation.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class OrgBrandingApiIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();

    @Autowired
    private UserRepository users;
    @Autowired
    private PasswordEncoder encoder;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private WorkshopMembershipRepository workshopMemberships;
    @Autowired
    private OrganisationMembershipRepository orgMemberships;
    @Autowired
    private OrganisationMembershipBranchRepository orgBranches;
    @Autowired
    private ObjectStorage storage;

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();
    private UUID orgA;
    private UUID orgB;
    private UUID workshopA;
    private UUID workshopB;

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    private record BinaryResult(int status, byte[] body, String contentType, String nosniff) {
    }

    @BeforeEach
    void setUp() {
        Organisation a = organisations.save(new Organisation("M402 Org A " + RUN, "m402-a-" + RUN));
        orgA = a.getId();
        Workshop branchA = new Workshop("M402 Branch A " + RUN);
        branchA.setOrganisationId(orgA);
        workshopA = workshops.save(branchA).getId();

        Organisation b = organisations.save(new Organisation("M402 Org B " + RUN, "m402-b-" + RUN));
        orgB = b.getId();
        Workshop branchB = new Workshop("M402 Branch B " + RUN);
        branchB.setOrganisationId(orgB);
        workshopB = workshops.save(branchB).getId();
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String token, Object body) {
        try {
            var req = client().method(HttpMethod.valueOf(method)).uri(path);
            if (token != null) {
                req.header("Authorization", "Bearer " + token);
            }
            ResponseEntity<String> resp;
            if (body != null) {
                resp = req.contentType(MediaType.APPLICATION_JSON).body(body)
                        .retrieve().toEntity(String.class);
            } else {
                resp = req.retrieve().toEntity(String.class);
            }
            return new HttpResult(resp.getStatusCode().value(), parse(resp.getBody()),
                    resp.getBody());
        } catch (HttpStatusCodeException e) {
            return new HttpResult(e.getStatusCode().value(),
                    parse(e.getResponseBodyAsString()), e.getResponseBodyAsString());
        }
    }

    private BinaryResult upload(String token, String contentType, byte[] content) {
        try {
            ResponseEntity<byte[]> resp = client().post().uri("/api/v1/org/branding/logo")
                    .header("Authorization", "Bearer " + token)
                    .contentType(MediaType.parseMediaType(contentType))
                    .body(content)
                    .retrieve().toEntity(byte[].class);
            return new BinaryResult(resp.getStatusCode().value(), resp.getBody(),
                    String.valueOf(resp.getHeaders().getContentType()),
                    resp.getHeaders().getFirst("X-Content-Type-Options"));
        } catch (HttpStatusCodeException e) {
            return new BinaryResult(e.getStatusCode().value(),
                    e.getResponseBodyAsString().getBytes(java.nio.charset.StandardCharsets.UTF_8),
                    String.valueOf(e.getResponseHeaders().getContentType()), null);
        }
    }

    private BinaryResult download(String token) {
        try {
            ResponseEntity<byte[]> resp = client().get().uri("/api/v1/org/branding/logo")
                    .header("Authorization", "Bearer " + token)
                    .retrieve().toEntity(byte[].class);
            return new BinaryResult(resp.getStatusCode().value(), resp.getBody(),
                    String.valueOf(resp.getHeaders().getContentType()),
                    resp.getHeaders().getFirst("X-Content-Type-Options"));
        } catch (HttpStatusCodeException e) {
            return new BinaryResult(e.getStatusCode().value(), null,
                    String.valueOf(e.getResponseHeaders().getContentType()), null);
        }
    }

    private JsonNode parse(String body) {
        if (body == null || body.isBlank()) {
            return null;
        }
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            return null;
        }
    }

    private User fixtureUser(String label) {
        User user = new User("m402." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M4-02 " + label);
        user.setStatus(UserStatus.ACTIVE);
        userIds.add(users.save(user).getId());
        return user;
    }

    private OrganisationMembership orgMember(UUID orgId, UUID userId, String orgRole) {
        return orgMemberships.save(new OrganisationMembership(orgId, userId, orgRole, true));
    }

    private String tokenOf(String email) {
        try {
            var req = client().post().uri("/api/v1/auth/login")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("email", email, "password", PASSWORD));
            ResponseEntity<String> resp = req.retrieve().toEntity(String.class);
            assertEquals(200, resp.getStatusCode().value(), resp.getBody());
            return parse(resp.getBody()).get("accessToken").asText();
        } catch (HttpStatusCodeException e) {
            throw new AssertionError("login failed for " + email + ": " + e.getResponseBodyAsString());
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

    // ------------------------------------------------------------ the tests

    @Test
    void roleMatrixProfileRoundtripAndContrastValidation() {
        User owner = fixtureUser("owner");
        orgMember(orgA, owner.getId(), "ORG_OWNER");
        User admin = fixtureUser("admin");
        orgMember(orgA, admin.getId(), "ORG_ADMIN");
        User area = fixtureUser("area");
        OrganisationMembership areaMembership = orgMember(orgA, area.getId(), "AREA_MANAGER");
        orgBranches.save(new OrganisationMembershipBranch(areaMembership.getId(), workshopA));
        User technician = fixtureUser("tech");
        workshopMemberships.save(new WorkshopMembership(workshopA, technician.getId(),
                WorkshopRole.TECHNICIAN, true));

        String ownerToken = tokenOf(owner.getEmail());
        String adminToken = tokenOf(admin.getEmail());

        // Reads: OWNER, ADMIN and AREA_MANAGER; defaults for the unbranded org.
        HttpResult initial = call("GET", "/api/v1/org/branding", ownerToken, null);
        assertEquals(200, initial.status(), initial.raw());
        assertEquals(orgA.toString(), initial.body().get("organisationId").asText());
        assertFalse(initial.body().has("brandName"));
        assertFalse(initial.body().get("hasLogo").asBoolean());
        assertEquals("TrueReport", initial.body().get("effective").get("brandName").asText());
        assertEquals("#006C49", initial.body().get("effective").get("primaryColor").asText());
        assertEquals(200, call("GET", "/api/v1/org/branding", adminToken, null).status());
        assertEquals(200, call("GET", "/api/v1/org/branding",
                tokenOf(area.getEmail()), null).status());

        // Writes: OWNER and ADMIN only (§F); AREA_MANAGER and technician 403.
        HttpResult updated = call("PUT", "/api/v1/org/branding", ownerToken,
                new UpdateBrandingRequest("Acme Inspections", "#006c49", null,
                        "support@acme.test"));
        assertEquals(200, updated.status(), updated.raw());
        assertEquals("Acme Inspections", updated.body().get("brandName").asText());
        assertEquals("#006C49", updated.body().get("primaryColor").asText());
        assertEquals("Acme Inspections",
                updated.body().get("effective").get("brandName").asText());
        assertEquals(200, call("PUT", "/api/v1/org/branding", adminToken,
                new UpdateBrandingRequest("Acme Admin", null, null, null)).status());

        HttpResult areaWrite = call("PUT", "/api/v1/org/branding", tokenOf(area.getEmail()),
                new UpdateBrandingRequest("Nope", null, null, null));
        assertEquals(403, areaWrite.status(), areaWrite.raw());
        assertEquals(403, call("GET", "/api/v1/org/branding",
                tokenOf(technician.getEmail()), null).status());
        assertEquals(403, call("PUT", "/api/v1/org/branding",
                tokenOf(technician.getEmail()),
                new UpdateBrandingRequest("Nope", null, null, null)).status());
        assertEquals(401, call("GET", "/api/v1/org/branding", null, null).status());

        // Format validation: one 422 listing every bad field.
        HttpResult badFormat = call("PUT", "/api/v1/org/branding", ownerToken,
                new UpdateBrandingRequest(null, "#12345", "red", "not-an-email"));
        assertEquals(422, badFormat.status(), badFormat.raw());
        assertEquals("BRAND_INVALID", badFormat.body().get("code").asText());
        assertEquals(3, badFormat.body().get("errors").size());

        // Contrast: #10B981 against white is ~2.54:1, below 4.5 for text.
        HttpResult lowPrimary = call("PUT", "/api/v1/org/branding", ownerToken,
                new UpdateBrandingRequest(null, "#10B981", null, null));
        assertEquals(422, lowPrimary.status(), lowPrimary.raw());
        assertEquals("primaryColor", lowPrimary.body().get("errors").get(0).get("field").asText());
        assertEquals("BRAND_CONTRAST_INSUFFICIENT",
                lowPrimary.body().get("errors").get(0).get("code").asText());
        assertEquals(2.54, lowPrimary.body().get("contrastRatios")
                .get("primaryColor").get("#FFFFFF").asDouble(), 0.01);
        // Accent must stay visible on both white and black surfaces (§E 3.0).
        assertEquals(422, call("PUT", "/api/v1/org/branding", ownerToken,
                new UpdateBrandingRequest(null, null, "#FFD700", null)).status());
        assertEquals(422, call("PUT", "/api/v1/org/branding", ownerToken,
                new UpdateBrandingRequest(null, null, "#0A0A0A", null)).status());

        // Blank clears back to inherit; effective values fall back to defaults.
        HttpResult cleared = call("PUT", "/api/v1/org/branding", ownerToken,
                new UpdateBrandingRequest("", "", "", ""));
        assertEquals(200, cleared.status());
        assertFalse(cleared.body().has("brandName"));
        assertEquals("#006C49", cleared.body().get("effective").get("primaryColor").asText());
        assertEquals("TrueReport", cleared.body().get("effective").get("brandName").asText());
    }

    @Test
    void logoLifecycleIsOrgScopedAndValidated() {
        User ownerA = fixtureUser("logo-owner-a");
        orgMember(orgA, ownerA.getId(), "ORG_OWNER");
        User ownerB = fixtureUser("logo-owner-b");
        orgMember(orgB, ownerB.getId(), "ORG_OWNER");
        User area = fixtureUser("logo-area");
        OrganisationMembership areaMembership = orgMember(orgA, area.getId(), "AREA_MANAGER");
        orgBranches.save(new OrganisationMembershipBranch(areaMembership.getId(), workshopA));
        User technician = fixtureUser("logo-tech");
        workshopMemberships.save(new WorkshopMembership(workshopA, technician.getId(),
                WorkshopRole.TECHNICIAN, true));

        String tokenA = tokenOf(ownerA.getEmail());
        String tokenB = tokenOf(ownerB.getEmail());

        assertEquals(404, download(tokenA).status(), "no logo yet is a neutral 404");

        byte[] png = image("png", 16, 16);
        BinaryResult uploaded = upload(tokenA, "image/png", png);
        assertEquals(200, uploaded.status(), new String(uploaded.body()));
        JsonNode body = parse(new String(uploaded.body()));
        assertTrue(body.get("hasLogo").asBoolean());
        assertEquals(OrgBrandingService.LOGO_URL, body.get("logoUrl").asText());

        BinaryResult downloaded = download(tokenA);
        assertEquals(200, downloaded.status());
        assertEquals("image/png", downloaded.contentType());
        assertEquals("nosniff", downloaded.nosniff());
        assertArrayEquals(png, downloaded.body());
        assertEquals(200, download(tokenOf(area.getEmail())).status(), "area manager reads");
        assertEquals(403, download(tokenOf(technician.getEmail())).status());
        assertEquals(404, download(tokenB).status(), "another org never sees this logo");
        assertFalse(call("GET", "/api/v1/org/branding", tokenB, null)
                .body().get("hasLogo").asBoolean());

        // Upload validation: mime, then the 2 MB cap; AREA_MANAGER cannot upload.
        BinaryResult badMime = upload(tokenA, "text/html", "<html></html>".getBytes());
        assertEquals(422, badMime.status());
        assertEquals("LOGO_INVALID", parse(new String(badMime.body())).get("code").asText());
        byte[] oversized = new byte[(int) BrandAssetService.MAX_BYTES + 1];
        assertEquals(422, upload(tokenA, "image/png", oversized).status());
        assertEquals(403, upload(tokenOf(area.getEmail()), "image/png", png).status());
        assertEquals(403, call("DELETE", "/api/v1/org/branding/logo",
                tokenOf(area.getEmail()), null).status());

        // Delete clears it; a second delete is a neutral 404.
        assertEquals(204, call("DELETE", "/api/v1/org/branding/logo", tokenA, null).status());
        assertEquals(404, download(tokenA).status());
        assertEquals(404, call("DELETE", "/api/v1/org/branding/logo", tokenA, null).status());
    }

    @Test
    void oneOrganisationUpdateNeverTouchesAnother() {
        User ownerA = fixtureUser("iso-owner-a");
        orgMember(orgA, ownerA.getId(), "ORG_OWNER");
        User ownerB = fixtureUser("iso-owner-b");
        orgMember(orgB, ownerB.getId(), "ORG_OWNER");
        String tokenA = tokenOf(ownerA.getEmail());
        String tokenB = tokenOf(ownerB.getEmail());

        assertEquals(200, call("PUT", "/api/v1/org/branding", tokenA,
                new UpdateBrandingRequest("Brand A", "#006C49", null, null)).status());
        assertEquals(200, call("PUT", "/api/v1/org/branding", tokenB,
                new UpdateBrandingRequest("Brand B", "#006C49", null, null)).status());

        HttpResult a = call("GET", "/api/v1/org/branding", tokenA, null);
        HttpResult b = call("GET", "/api/v1/org/branding", tokenB, null);
        assertEquals("Brand A", a.body().get("brandName").asText());
        assertEquals("Brand B", b.body().get("brandName").asText());
        assertEquals(orgA.toString(), a.body().get("organisationId").asText());
        assertEquals(orgB.toString(), b.body().get("organisationId").asText());
    }

    @AfterEach
    void cleanup() {
        try {
            for (UUID org : List.of(orgA, orgB)) {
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
                for (UUID org : List.of(orgA, orgB)) {
                    String orgId = org.toString();
                    jdbc.update("DELETE FROM platform_audit_events WHERE organisation_id = ?", orgId);
                    jdbc.update("DELETE FROM organisation_membership_branches WHERE organisation_membership_id IN"
                            + " (SELECT id FROM organisation_memberships WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM organisation_memberships WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM workshop_memberships WHERE workshop_id IN"
                            + " (SELECT id FROM workshops WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM workshops WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)", orgId);
                }
                for (UUID userId : userIds) {
                    jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                    jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
            // Best-effort cleanup mirrors the other platform API suites.
        }
    }
}
