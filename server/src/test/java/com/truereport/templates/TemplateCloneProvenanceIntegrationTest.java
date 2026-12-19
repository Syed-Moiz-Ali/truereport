package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.templates.api.TemplateCategoryRequest;
import com.truereport.templates.api.TemplateCreateRequest;
import com.truereport.templates.api.TemplateDetailDto;
import com.truereport.templates.api.TemplateDraftRequest;
import com.truereport.templates.api.TemplateItemRequest;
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
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL2-02 clone into permitted scope with provenance:
 * <ul>
 *   <li>org admin clones a global template into an ORGANISATION copy, edits it
 *       independently and the source stays untouched;</li>
 *   <li>branch admin clones an org template into a WORKSHOP copy of its own
 *       branch;</li>
 *   <li>another tenant's template is a neutral 404 for both;</li>
 *   <li>a platform owner has no tenant clone surface;</li>
 *   <li>provenance (source template/version + cloned_at) is recorded and
 *       served additively on the detail read.</li>
 * </ul>
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
})
class TemplateCloneProvenanceIntegrationTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private WorkshopTemplateService templates;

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
    void orgAdminClonesGlobalTemplateWithProvenanceAndEditsIndependently() {
        Callers callers = callers();
        GlobalSource source = globalSource();
        int sourceVisibleItems = visibleItemCount(source.versionId());

        TemplateDetailDto cloned = templates.cloneForOrg(callers.orgAdmin(), source.templateId());
        createdTemplateIds.add(cloned.id().toString());

        assertEquals(TemplateAvailability.ORGANISATION, cloned.scope());
        assertEquals("DRAFT", cloned.status());
        assertEquals(source.templateId(), cloned.sourceTemplateId());
        assertEquals(UUID.fromString(source.versionId()), cloned.sourceTemplateVersionId());
        assertNotNull(cloned.clonedAt());
        assertFalse(cloned.clonedAt().isBlank());
        assertNotNull(cloned.draft());
        assertEquals(sourceVisibleItems, cloned.draft().items().size(),
                "pinned item inclusion rows are copied");
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_template_versions WHERE template_id = ?",
                Integer.class, cloned.id().toString()),
                "only one draft version is copied - no history");

        // Provenance is served additively on the detail read too.
        TemplateDetailDto served = templates.detailForOrg(callers.orgAdmin(), cloned.id());
        assertEquals(source.templateId(), served.sourceTemplateId());
        assertEquals(UUID.fromString(source.versionId()), served.sourceTemplateVersionId());
        assertEquals(cloned.clonedAt(), served.clonedAt());

        // Editing the copy is independent: the source version keeps its rows.
        templates.saveDraftForOrg(callers.orgAdmin(), cloned.id(), new TemplateDraftRequest(
                cloned.name(), "edited copy", "INSPECTION", "CAR", List.of(), List.of()));
        assertEquals(0, templates.detailForOrg(callers.orgAdmin(), cloned.id())
                .draft().items().size());
        assertEquals(sourceVisibleItems, visibleItemCount(source.versionId()),
                "source version items unchanged");
        assertEquals(source.name(), jdbc.queryForObject(
                "SELECT name FROM platform_templates WHERE id = ?", String.class,
                source.templateId().toString()));
    }

    @Test
    void orgAdminCannotCloneAnotherOrganisationsTemplate() {
        Callers callers = callers();
        String foreignId = insertTemplate("ORGANISATION", null, callers.otherOrgId());

        ApiException denied = assertThrows(ApiException.class,
                () -> templates.cloneForOrg(callers.orgAdmin(), UUID.fromString(foreignId)));
        assertEquals(404, denied.status().value(), "cross-tenant id is a neutral not-found");
    }

    @Test
    void branchAdminClonesOrgTemplateIntoOwnBranchWithProvenance() {
        Callers callers = callers();
        Map<String, Object> item = firstGlobalPublishedItem();
        UUID itemVersionId = UUID.fromString(item.get("item_version_id").toString());
        UUID categoryId = UUID.fromString(item.get("category_id").toString());

        String name = "TPL2-02 Org Source " + UuidV7.generate();
        TemplateDetailDto orgTemplate = templates.createForOrg(callers.orgAdmin(),
                new TemplateCreateRequest(name, "clone source", "INSPECTION", "CAR"));
        createdTemplateIds.add(orgTemplate.id().toString());
        templates.saveDraftForOrg(callers.orgAdmin(), orgTemplate.id(), new TemplateDraftRequest(
                name, "clone source", "INSPECTION", "CAR",
                List.of(new TemplateCategoryRequest(categoryId, 0, true)),
                List.of(new TemplateItemRequest(itemVersionId, 0))));
        TemplateDetailDto published = templates.publishForOrg(callers.orgAdmin(), orgTemplate.id());
        UUID publishedVersionId = published.currentPublishedVersionId();
        assertNotNull(publishedVersionId);

        TemplateDetailDto cloned = templates.cloneTemplate(callers.branchAdmin(),
                orgTemplate.id());
        createdTemplateIds.add(cloned.id().toString());

        assertEquals(TemplateAvailability.WORKSHOP, cloned.scope());
        assertEquals(orgTemplate.id(), cloned.sourceTemplateId());
        assertEquals(publishedVersionId, cloned.sourceTemplateVersionId());
        assertNotNull(cloned.clonedAt());
        assertEquals(callers.branchId().toString(), jdbc.queryForObject(
                "SELECT workshop_id FROM platform_templates WHERE id = ?", String.class,
                cloned.id().toString()));
        assertEquals(1, cloned.draft().items().size());
    }

    @Test
    void branchAdminCannotCloneAnotherBranchsTemplate() {
        Callers callers = callers();
        String foreignId = insertTemplate("WORKSHOP", callers.otherBranchId(),
                callers.otherOrgId());

        ApiException denied = assertThrows(ApiException.class,
                () -> templates.cloneTemplate(callers.branchAdmin(), UUID.fromString(foreignId)));
        assertEquals(404, denied.status().value(), "another branch's template is invisible");
    }

    @Test
    void platformOwnerHasNoTenantCloneSurface() {
        Callers callers = callers();
        GlobalSource source = globalSource();

        // Platform scope only owns global templates; there is no tenant scope to
        // clone into, so both tenant clone surfaces reject a platform caller.
        ApiException orgDenied = assertThrows(ApiException.class,
                () -> templates.cloneForOrg(callers.platformOwner(), source.templateId()));
        assertEquals(403, orgDenied.status().value());
        ApiException branchDenied = assertThrows(ApiException.class,
                () -> templates.cloneTemplate(callers.platformOwner(), source.templateId()));
        assertEquals(404, branchDenied.status().value());
    }

    // ----------------------------------------------------------------- helpers

    private Callers callers() {
        Map<String, Object> orgAdminRow = jdbc.queryForMap("""
                SELECT LOWER(BIN_TO_UUID(m.organisation_id)) AS org_id,
                       LOWER(BIN_TO_UUID(m.user_id)) AS user_id
                FROM organisation_memberships m
                WHERE m.status = 'ACTIVE' AND m.org_role IN ('ORG_OWNER', 'ORG_ADMIN')
                ORDER BY m.org_role, m.organisation_id
                LIMIT 1
                """);
        UUID orgId = UUID.fromString(orgAdminRow.get("org_id").toString());
        UUID orgUserId = UUID.fromString(orgAdminRow.get("user_id").toString());

        String branchId = jdbc.queryForObject("""
                SELECT LOWER(BIN_TO_UUID(w.id)) FROM workshops w
                WHERE w.status = 'ACTIVE' AND w.organisation_id = UNHEX(REPLACE(?, '-', ''))
                LIMIT 1
                """, String.class, orgId.toString());
        Map<String, Object> other = jdbc.queryForMap("""
                SELECT LOWER(BIN_TO_UUID(w.id)) AS branch_id,
                       LOWER(BIN_TO_UUID(w.organisation_id)) AS org_id
                FROM workshops w
                WHERE w.status = 'ACTIVE' AND w.organisation_id <> UNHEX(REPLACE(?, '-', ''))
                LIMIT 1
                """, orgId.toString());

        CurrentUser orgAdmin = new CurrentUser(orgUserId, "org.admin@test", "ORG_ADMIN",
                null, null, orgId, "ORG", "ORG_ADMIN", Set.of());
        CurrentUser branchAdmin = new CurrentUser(UUID.randomUUID(), "branch.admin@test",
                "WORKSHOP_ADMIN", UUID.fromString(branchId), null, orgId, "WORKSHOP", null,
                Set.of(UUID.fromString(branchId)));
        CurrentUser platformOwner = new CurrentUser(UUID.randomUUID(), "platform.owner@test",
                "PLATFORM_OWNER", null, null, null, "PLATFORM", null, Set.of());
        return new Callers(orgAdmin, orgId, branchAdmin, UUID.fromString(branchId),
                platformOwner, UUID.fromString(other.get("org_id").toString()),
                UUID.fromString(other.get("branch_id").toString()));
    }

    /** Any global template with a published version and at least one item row. */
    private GlobalSource globalSource() {
        Map<String, Object> row = jdbc.queryForMap("""
                SELECT t.id, t.current_published_version_id AS version_id, t.name
                FROM platform_templates t
                JOIN platform_template_versions v ON v.id = t.current_published_version_id
                WHERE t.scope = 'PLATFORM' AND t.status = 'ACTIVE' AND v.status = 'PUBLISHED'
                  AND EXISTS (SELECT 1 FROM platform_template_items i
                              WHERE i.template_version_id = v.id)
                ORDER BY t.code
                LIMIT 1
                """);
        return new GlobalSource(UUID.fromString(row.get("id").toString()),
                row.get("version_id").toString(), row.get("name").toString());
    }

    private int visibleItemCount(String versionId) {
        return jdbc.queryForObject("""
                SELECT COUNT(*)
                FROM platform_template_items ti
                LEFT JOIN platform_template_categories tc
                       ON tc.template_version_id = ti.template_version_id
                      AND tc.category_id = ti.category_id
                WHERE ti.template_version_id = ? AND ti.included = TRUE
                  AND (tc.id IS NULL OR tc.included = TRUE)
                """, Integer.class, versionId);
    }

    private Map<String, Object> firstGlobalPublishedItem() {
        return jdbc.queryForMap("""
                SELECT LOWER(piv.id) AS item_version_id, LOWER(pi.category_id) AS category_id
                FROM platform_item_versions piv
                JOIN platform_items pi ON pi.id = piv.item_id
                WHERE piv.status = 'PUBLISHED' AND pi.status = 'PUBLISHED'
                  AND pi.organisation_id IS NULL
                ORDER BY piv.id
                LIMIT 1
                """);
    }

    /** A foreign-tenant row (no version needed): visibility is decided before any version read. */
    private String insertTemplate(String scope, UUID workshopId, UUID organisationId) {
        String id = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_templates
                    (id, code, name, status, scope, workshop_id, organisation_id,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, 'DRAFT', ?, ?, ?, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, id, "QA-" + id, "Foreign " + scope, scope,
                workshopId == null ? null : workshopId.toString(),
                organisationId == null ? null
                        : com.truereport.shared.uuid.UuidBinaryConverter.toBytes(organisationId));
        createdTemplateIds.add(id);
        return id;
    }

    private record Callers(CurrentUser orgAdmin, UUID orgId, CurrentUser branchAdmin, UUID branchId,
                           CurrentUser platformOwner, UUID otherOrgId, UUID otherBranchId) {
    }

    private record GlobalSource(UUID templateId, String versionId, String name) {
    }
}
