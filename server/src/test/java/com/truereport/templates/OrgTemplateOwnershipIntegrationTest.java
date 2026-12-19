package com.truereport.templates;

import com.truereport.jobs.PlatformJobStore;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.templates.api.TemplateCategoryRequest;
import com.truereport.templates.api.TemplateCreateRequest;
import com.truereport.templates.api.TemplateDetailDto;
import com.truereport.templates.api.TemplateDraftRequest;
import com.truereport.templates.api.TemplateItemRequest;
import com.truereport.templates.api.TemplateSummaryDto;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL2-01 organisation ownership end-to-end: an ORG_ADMIN creates, drafts and
 * publishes an ORGANISATION template; the single availability predicate then
 * exposes it to every branch of that organisation (including the technician
 * self-service list) and to no other organisation (cross-org pin is a neutral
 * not-found). Branch roles never create org templates.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
})
class OrgTemplateOwnershipIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private WorkshopTemplateService templates;
    @Autowired
    private PlatformJobStore jobStore;

    private final List<String> createdTemplateIds = new ArrayList<>();

    @AfterEach
    void cleanup() {
        for (String templateId : createdTemplateIds) {
            List<String> versionIds = jdbc.queryForList(
                    "SELECT id FROM platform_template_versions WHERE template_id = ?",
                    String.class, templateId);
            for (String versionId : versionIds) {
                jdbc.update("DELETE FROM platform_change_requests WHERE entity_type = 'TEMPLATE_VERSION' AND entity_id = ?", versionId);
                jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?", versionId);
                jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?", versionId);
            }
            jdbc.update("UPDATE platform_templates SET current_published_version_id = NULL WHERE id = ?", templateId);
            jdbc.update("DELETE FROM platform_template_versions WHERE template_id = ?", templateId);
            jdbc.update("DELETE FROM content_translation WHERE entity_type = 'TEMPLATE' AND entity_id = ?", templateId);
            jdbc.update("DELETE FROM platform_templates WHERE id = ?", templateId);
        }
    }

    @Test
    void orgAdminOwnsTemplateThatEveryBranchOfTheOrgCanUseAndNobodyElse() {
        Map<String, Object> orgAdmin = jdbc.queryForMap("""
                SELECT LOWER(BIN_TO_UUID(m.organisation_id)) AS org_id,
                       LOWER(BIN_TO_UUID(m.user_id)) AS user_id,
                       m.org_role AS role
                FROM organisation_memberships m
                WHERE m.status = 'ACTIVE' AND m.org_role IN ('ORG_OWNER', 'ORG_ADMIN')
                ORDER BY m.org_role, m.organisation_id
                LIMIT 1
                """);
        UUID orgId = UUID.fromString(orgAdmin.get("org_id").toString());
        UUID userId = UUID.fromString(orgAdmin.get("user_id").toString());

        String branchId = jdbc.queryForObject("""
                SELECT LOWER(BIN_TO_UUID(w.id)) FROM workshops w
                WHERE w.status = 'ACTIVE' AND w.organisation_id = UNHEX(REPLACE(?, '-', ''))
                LIMIT 1
                """, String.class, orgId.toString());
        Map<String, Object> otherBranch = jdbc.queryForMap("""
                SELECT LOWER(BIN_TO_UUID(w.id)) AS branch_id,
                       LOWER(BIN_TO_UUID(w.organisation_id)) AS org_id
                FROM workshops w
                WHERE w.status = 'ACTIVE' AND w.organisation_id <> UNHEX(REPLACE(?, '-', ''))
                LIMIT 1
                """, orgId.toString());
        UUID otherOrgId = UUID.fromString(otherBranch.get("org_id").toString());
        String otherBranchId = otherBranch.get("branch_id").toString();

        Map<String, Object> item = jdbc.queryForMap("""
                SELECT LOWER(piv.id) AS item_version_id,
                       LOWER(pi.category_id) AS category_id
                FROM platform_item_versions piv
                JOIN platform_items pi ON pi.id = piv.item_id
                WHERE piv.status = 'PUBLISHED' AND pi.status = 'PUBLISHED'
                  AND pi.organisation_id IS NULL
                ORDER BY piv.id
                LIMIT 1
                """);
        UUID itemVersionId = UUID.fromString(item.get("item_version_id").toString());
        UUID categoryId = UUID.fromString(item.get("category_id").toString());

        CurrentUser orgAdminUser = new CurrentUser(userId, "org.admin@test", "ORG_ADMIN",
                null, null, orgId, "ORG", "ORG_ADMIN", Set.of());
        CurrentUser branchAdmin = new CurrentUser(UUID.randomUUID(), "branch.admin@test",
                "WORKSHOP_ADMIN", UUID.fromString(branchId), null, orgId, "WORKSHOP", null,
                Set.of(UUID.fromString(branchId)));
        CurrentUser areaManager = new CurrentUser(UUID.randomUUID(), "area.manager@test",
                "AREA_MANAGER", null, null, orgId, "ORG", "AREA_MANAGER", Set.of());

        // Only org OWNER/ADMIN create org templates; branch and area roles never do.
        assertEquals(403, assertThrows(ApiException.class, () -> templates.createForOrg(
                branchAdmin, new TemplateCreateRequest("TPL2 branch", null, "INSPECTION", "CAR")))
                .status().value());
        assertEquals(403, assertThrows(ApiException.class, () -> templates.createForOrg(
                areaManager, new TemplateCreateRequest("TPL2 area", null, "INSPECTION", "CAR")))
                .status().value());

        String name = "TPL2-01 Org Template " + RUN;
        TemplateDetailDto created = templates.createForOrg(orgAdminUser,
                new TemplateCreateRequest(name, "org owned", "INSPECTION", "CAR"));
        createdTemplateIds.add(created.id().toString());
        assertEquals(TemplateAvailability.ORGANISATION, created.scope());

        templates.saveDraftForOrg(orgAdminUser, created.id(), new TemplateDraftRequest(
                name, "org owned", "INSPECTION", "CAR",
                List.of(new TemplateCategoryRequest(categoryId, 0, true)),
                List.of(new TemplateItemRequest(itemVersionId, 0))));
        TemplateDetailDto published = templates.publishForOrg(orgAdminUser, created.id());
        assertEquals("PUBLISHED", published.status());
        String versionId = published.currentPublishedVersionId().toString();
        jdbc.update("UPDATE platform_template_versions SET self_service_enabled = TRUE WHERE id = ?",
                versionId);

        // The org manager sees its own template in the org list.
        List<TemplateSummaryDto> orgList = templates.listForOrg(orgAdminUser);
        assertTrue(orgList.stream().anyMatch(t -> t.id().equals(created.id())));

        // Availability: every branch of the owning org, never another org.
        assertTrue(jobStore.availableTemplates(branchId, orgId).stream()
                        .anyMatch(row -> row.versionId().equals(versionId)),
                "own-org branch sees the org template");
        assertFalse(jobStore.availableTemplates(otherBranchId, otherOrgId).stream()
                        .anyMatch(row -> row.versionId().equals(versionId)),
                "another organisation's branch never sees it");
        assertTrue(jobStore.availableSelfServiceTemplates(branchId, orgId).stream()
                        .anyMatch(row -> row.versionId().equals(versionId)),
                "the technician self-service list uses the same availability rule");
        assertFalse(jobStore.availableSelfServiceTemplates(otherBranchId, otherOrgId).stream()
                        .anyMatch(row -> row.versionId().equals(versionId)));

        // Job template pin: readable inside the org, neutral empty outside.
        assertTrue(jobStore.templateVersion(versionId, branchId, orgId).isPresent());
        assertTrue(jobStore.templateVersion(versionId, otherBranchId, otherOrgId).isEmpty(),
                "cross-org pin is a neutral not-found");
    }
}
