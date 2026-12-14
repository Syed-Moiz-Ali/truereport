package com.truereport.localization;

import com.truereport.localization.api.LanguageDtos.LanguageDto;
import com.truereport.localization.api.LanguageDtos.UpsertTranslationRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;

import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2 (localization): TranslationBacklogService per-entity-type
 * resolution (entityExists / sourceText / entityCode / contentStatus
 * switch arms for ITEM, OPTION_VALUE, TEMPLATE, DOCUMENT_TYPE and
 * ISSUE_FIELD, which the HTTP suite only exercises for CATEGORY), the
 * missing-entity 404, blank-language validation, and the empty-world
 * coverage percent. JdbcTemplate is doubled with SQL-shape stubs.
 *
 * <p>Documented unreachable defensive branches (not forced): the
 * {@code sql == null} defaults in entityExists/contentStatus/entityCode
 * (entity types are validated against ENTITY_TYPES before those switches,
 * whose arms cover the registry exactly) and itemFor's default-language
 * branch (upsert rejects the default language before itemFor runs).</p>
 */
class TranslationBacklogServiceBranchesTest {

    private JdbcTemplate jdbc;
    private LanguageRepository languages;
    private TranslationRepository translations;
    private FieldAuditService audit;
    private CurrentUser actor;
    private HttpServletRequest http;
    private TranslationBacklogService service;

    @BeforeEach
    void setUp() {
        jdbc = Mockito.mock(JdbcTemplate.class);
        languages = Mockito.mock(LanguageRepository.class);
        translations = Mockito.mock(TranslationRepository.class);
        audit = Mockito.mock(FieldAuditService.class);
        actor = Mockito.mock(CurrentUser.class);
        http = Mockito.mock(HttpServletRequest.class);
        Mockito.when(languages.defaultCode()).thenReturn("en");
        Mockito.when(languages.find("es")).thenReturn(Optional.of(
                new LanguageDto("es", "Español", "ltr", true, false, 1, "LIVE")));
        Mockito.when(translations.find(anyString(), anyString(), anyString(), anyString()))
                .thenReturn(null);
        // requiredItems() now preloads overlays in one batch query; the
        // real repository never returns null here.
        Mockito.when(translations.overlaysForLanguage(anyString())).thenReturn(Map.of());
        service = new TranslationBacklogService(jdbc, languages, translations, audit);
    }

    @SuppressWarnings("unchecked")
    private void stubEntityExistsAndRawReads() {
        Mockito.when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(1);
        Mockito.doReturn(List.of("RAW")).when(jdbc)
                .query(anyString(), any(RowMapper.class), any(Object[].class));
    }

    @Test
    void upsertResolvesEveryEntityTypeThroughSourceCodeAndStatus() {
        stubEntityExistsAndRawReads();
        Map<String, String> fieldByType = Map.of(
                "CATEGORY", "name",
                "ITEM", "label",
                "OPTION_SET", "name",
                "OPTION_VALUE", "label",
                "TEMPLATE", "name",
                "DOCUMENT_TYPE", "name",
                "ISSUE_FIELD", "label");

        for (Map.Entry<String, String> entry : fieldByType.entrySet()) {
            var request = new UpsertTranslationRequest(entry.getKey(), "entity-1",
                    entry.getValue(), "es", "  Hola  ", null);
            var item = service.upsert(actor, request, http);
            assertEquals(entry.getKey(), item.entityType());
            assertEquals("RAW", item.defaultText(), entry.getKey() + " source text");
            assertEquals("RAW", item.entityCode(), entry.getKey() + " entity code");
            assertEquals("RAW", item.contentStatus(), entry.getKey() + " content status");
            assertEquals("MISSING", item.status(), entry.getKey() + " has no overlay yet");
        }

        Mockito.verify(translations, Mockito.times(fieldByType.size()))
                .upsert(anyString(), eq("entity-1"), anyString(), eq("es"), eq("Hola"), eq("DRAFT"));
        Mockito.verify(audit, Mockito.times(fieldByType.size())).record(eq(actor),
                eq("TRANSLATION_UPSERTED"), anyString(), eq("entity-1"), eq(null), any(), eq(null), eq(http));
    }

    @Test
    void upsertItemStandardSpecFieldSelectsStandardSpecColumn() {
        stubEntityExistsAndRawReads();
        var request = new UpsertTranslationRequest("ITEM", "entity-1", "standardSpec", "es", "Mín", "DRAFT");
        var item = service.upsert(actor, request, http);
        assertEquals("standardSpec", item.field());
        assertEquals("RAW", item.defaultText());
    }

    @Test
    void upsertTemplateDescriptionFieldSelectsDescriptionColumn() {
        stubEntityExistsAndRawReads();
        var request = new UpsertTranslationRequest("TEMPLATE", "entity-1", "description", "es", "Desc", "DRAFT");
        var item = service.upsert(actor, request, http);
        assertEquals("description", item.field());
    }

    @Test
    void upsertMissingEntityIsNotFound() {
        Mockito.when(jdbc.queryForObject(anyString(), eq(Integer.class), any(Object[].class)))
                .thenReturn(0);
        var request = new UpsertTranslationRequest("ITEM", "ghost", "label", "es", "Hola", null);
        ApiException error = assertThrows(ApiException.class, () -> service.upsert(actor, request, http));
        assertEquals(404, error.status().value());
        Mockito.verify(translations, Mockito.never()).upsert(anyString(), anyString(), anyString(),
                anyString(), anyString(), anyString());
    }

    @Test
    void backlogAndCoverageRejectBlankLanguage() {
        ApiException backlogError = assertThrows(ApiException.class, () -> service.backlog("  "));
        assertEquals("LANGUAGE_REQUIRED", backlogError.code());
        ApiException coverageError = assertThrows(ApiException.class, () -> service.coverage(null));
        assertEquals("LANGUAGE_REQUIRED", coverageError.code());
    }

    @Test
    void backlogOfEmptyWorldReportsFullPercent() {
        Mockito.when(languages.find("qq")).thenReturn(Optional.of(
                new LanguageDto("qq", "Qq", "ltr", true, false, 9, "DRAFT")));
        Mockito.doReturn(List.of()).when(jdbc).query(anyString(), any(RowMapper.class));
        Mockito.doReturn(List.of()).when(jdbc)
                .query(anyString(), any(RowMapper.class), any(Object[].class));

        var backlog = service.backlog("qq");
        assertEquals(0, backlog.totalRequired());
        assertEquals(100, backlog.coveragePercent(), "empty world reads as fully covered");
        assertEquals(7, backlog.groups().size(), "registry groups stay present and empty");
    }
}
