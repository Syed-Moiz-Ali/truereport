package com.truereport.reference;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.reference.ReferenceRepository.OptionSetRow;
import com.truereport.reference.ReferenceRepository.OptionValueRow;
import com.truereport.reference.ReferenceRepository.ReferenceRow;
import com.truereport.reference.ReferenceRepository.TransitionRow;
import com.truereport.reference.api.ReferenceWriteDtos.ReferenceWriteRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.uimessages.PlatformUiMessageCatalog;
import com.truereport.uimessages.PlatformUiMessageCatalog.NamespaceCatalog;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2 (reference): ReferenceService branches the HTTP suite misses
 * — dropdowns for a missing option set and catalog-key/parent mapping,
 * the enum update delegate, unknown-enum 404, catalog-label blank
 * fall-through, DTO metadata shapes (JSON-string lists, scalar fallbacks,
 * string booleans, non-object and invalid metadata JSON), unknown-client
 * visibility, transitions guard mapping, and JSON serialization failure.
 *
 * <p>Documented dead-by-design branches (not forced): replaceTransitions'
 * validation/insert body and syncAllowedNext's workflow arms — every
 * entity in TRANSITION_ENTITIES (job/review/publication) is refused by
 * the WORKFLOW_BACKEND_DEFINED guard before those lines, and validate()'s
 * null-request check sits behind update()'s request.code() dereference.</p>
 */
class ReferenceServiceBranchesTest {

    private ReferenceRepository repository;
    private PlatformUiMessageCatalog uiMessages;
    private FieldAuditService audit;
    private ReferenceService service;
    private Map<String, Map<String, String>> catalogByNamespace = Map.of();

    private static ReferenceRow row(String code, String status, String metadataJson) {
        return new ReferenceRow("job-status", code, "k." + code, 1, metadataJson, status, 3);
    }

    private static CurrentUser caller(String role) {
        CurrentUser caller = Mockito.mock(CurrentUser.class);
        Mockito.when(caller.role()).thenReturn(role);
        return caller;
    }

    @BeforeEach
    void setUp() {
        repository = Mockito.mock(ReferenceRepository.class);
        uiMessages = Mockito.mock(PlatformUiMessageCatalog.class);
        audit = Mockito.mock(FieldAuditService.class);
        Mockito.when(uiMessages.namespace(Mockito.anyString(), Mockito.anyString())).thenAnswer(invocation -> {
            String namespace = invocation.getArgument(0);
            return new NamespaceCatalog(namespace, "en",
                    catalogByNamespace.getOrDefault(namespace, Map.of()), 1);
        });
        service = new ReferenceService(repository, uiMessages, audit, new ObjectMapper());
    }

    @Test
    void dropdownsMissingSetReturnsEmptyAndBadSetIsNotFound() {
        Mockito.when(repository.findOptionSet("UNIT")).thenReturn(Optional.empty());
        assertTrue(service.dropdowns("UNIT", caller("TECHNICIAN")).isEmpty());

        ApiException error = assertThrows(ApiException.class,
                () -> service.dropdowns("NOPE", caller("TECHNICIAN")));
        assertEquals(404, error.status().value());
    }

    @Test
    void dropdownsMapCatalogKeysParentsAndInactive() {
        catalogByNamespace = Map.of("common", Map.of("unit.mm", "Millimetre"));
        Mockito.when(repository.findOptionSet("UNIT"))
                .thenReturn(Optional.of(new OptionSetRow("s1", "UNIT", "ACTIVE")));
        Mockito.when(repository.findOptionValues("s1")).thenReturn(List.of(
                new OptionValueRow("MM", "unit.mm", "ACTIVE", 1, "{\"parentCode\":\"LENGTH\"}", 2),
                new OptionValueRow("CUSTOM", "  Custom label ", "DRAFT", 2, "{\"parent\":\"ROOT\"}", 1),
                new OptionValueRow("NONE", null, "ACTIVE", 3, null, 1)));

        var values = service.dropdowns("UNIT", caller("TECHNICIAN"));
        assertEquals(3, values.size());
        assertEquals("unit.mm", values.get(0).labelKey());
        assertNull(values.get(0).label());
        assertTrue(values.get(0).selectable(), "ACTIVE status maps to selectable");
        assertEquals("LENGTH", values.get(0).parentCode());

        assertEquals("", values.get(1).labelKey());
        assertEquals("Custom label", values.get(1).label());
        assertFalse(values.get(1).selectable(), "DRAFT status maps to not selectable");
        assertEquals("ROOT", values.get(1).parentCode());

        assertEquals("", values.get(2).label());
        assertNull(values.get(2).parentCode());
    }

    @Test
    void updateEnumHappyPathAuditsEnumFamily() {
        catalogByNamespace = Map.of("common", Map.of("option.severity.high", "High"));
        ReferenceRow before = new ReferenceRow("severity", "HIGH", "option.severity.high", 1, "{}", "ACTIVE", 2);
        ReferenceRow after = new ReferenceRow("severity", "HIGH", "option.severity.high", 2, "{}", "ACTIVE", 3);
        Mockito.when(repository.find("severity", "HIGH")).thenReturn(Optional.of(before), Optional.of(after));

        var request = new ReferenceWriteRequest(null, "option.severity.high", "danger", "flame", 2,
                true, List.of("technician"), List.of());
        var updated = service.updateEnum("severity", "HIGH", request, caller("PLATFORM_ADMIN"));

        assertEquals(3, updated.version());
        Mockito.verify(repository).updateValue(eq("severity"), eq("HIGH"), eq("High"),
                eq("option.severity.high"), eq(2), Mockito.contains("\"tone\":\"danger\""));
        Mockito.verify(audit).record(Mockito.any(), eq("reference.enum.updated"), eq("REFERENCE_DOMAIN"),
                eq("severity:HIGH"), Mockito.isNull(), Mockito.any(), Mockito.isNull(), Mockito.isNull());
    }

    @Test
    void publishEnumUnknownCodeIsNotFound() {
        ApiException error = assertThrows(ApiException.class,
                () -> service.publishEnum("bogus-enum", "X", caller("PLATFORM_ADMIN")));
        assertEquals(404, error.status().value());
    }

    @Test
    void updateWithBlankCatalogValuesStoresNullLabel() {
        catalogByNamespace = Map.of("common", Map.of("k.blank", " "));
        Mockito.when(repository.find("job-status", "OPEN"))
                .thenReturn(Optional.of(row("OPEN", "ACTIVE", "{}")));

        var request = new ReferenceWriteRequest(null, "k.blank", null, null, null, null,
                List.of("technician"), null);
        service.updateStatus("job", "OPEN", request, caller("PLATFORM_ADMIN"));

        Mockito.verify(repository).updateValue(eq("job-status"), eq("OPEN"), eq(null),
                eq("k.blank"), eq(0), Mockito.anyString());
    }

    @Test
    void dtoMetadataShapesStringsNumbersAndDefaults() {
        Mockito.when(repository.findDomain("job-status", false)).thenReturn(List.of(
                row("R1", "ACTIVE", "{\"visibleFor\":[\"technician\"],\"allowedNext\":\"[\\\"DONE\\\"]\","
                        + "\"selectable\":\"false\",\"tone\":\"warning\",\"icon\":\"wrench\"}"),
                row("R2", "DRAFT", "{\"visibleFor\":\"\",\"allowedNext\":42}"),
                row("R3", "ACTIVE", "{}"),
                row("R4", "ACTIVE", "{\"visibleFor\":[\"platform_admin\"]}")));

        var result = service.statuses("job", caller("TECHNICIAN"), false);
        assertEquals(List.of("R1", "R2", "R3"), result.stream().map(r -> r.code()).toList(),
                "platform-only row is filtered for technicians");

        var first = result.get(0);
        assertEquals("PUBLISHED", first.status(), "ACTIVE maps to the PUBLISHED contract status");
        assertEquals(List.of("DONE"), first.allowedNext(), "JSON-string list is parsed");
        assertFalse(first.selectable(), "string selectable parses as boolean");
        assertEquals("warning", first.tone());
        assertEquals("wrench", first.icon());

        var second = result.get(1);
        assertEquals(List.of(), second.visibleFor(), "blank string list reads empty");
        assertEquals(List.of(), second.allowedNext(), "scalar metadata reads as empty list");
        assertTrue(second.selectable(), "absent selectable defaults true");
        assertEquals("neutral", second.tone());
        assertEquals("circle", second.icon());
    }

    @Test
    void dtoWithNonObjectMetadataFallsBackToDefaults() {
        Mockito.when(repository.findDomain("job-status", false))
                .thenReturn(List.of(row("R1", "ACTIVE", "[]")));
        var result = service.statuses("job", caller("TECHNICIAN"), false);
        assertEquals(1, result.size());
        assertEquals("neutral", result.get(0).tone());
        assertEquals(List.of(), result.get(0).visibleFor());
    }

    @Test
    void dtoWithInvalidMetadataJsonFailsContained() {
        Mockito.when(repository.findDomain("job-status", false))
                .thenReturn(List.of(row("R1", "ACTIVE", "{broken")));
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> service.statuses("job", caller("TECHNICIAN"), false));
        assertTrue(error.getMessage().contains("Invalid reference taxonomy JSON"));
    }

    @Test
    void dtoWithInvalidListJsonFailsContained() {
        Mockito.when(repository.findDomain("job-status", false))
                .thenReturn(List.of(row("R1", "ACTIVE", "{\"visibleFor\":\"not-json\"}")));
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> service.statuses("job", caller("TECHNICIAN"), false));
        assertTrue(error.getMessage().contains("Invalid reference taxonomy JSON"));
    }

    @Test
    void unknownClientRoleSeesOnlyUnrestrictedRows() {
        Mockito.when(repository.findDomain("job-status", false)).thenReturn(List.of(
                row("OPEN", "ACTIVE", "{\"visibleFor\":[\"technician\"]}"),
                row("FREE", "ACTIVE", "{}")));

        var result = service.statuses("job", caller("AUDITOR"), false);
        assertEquals(List.of("FREE"), result.stream().map(r -> r.code()).toList());
    }

    @Test
    void transitionsMapGuardJsonAndNullGuard() {
        Mockito.when(repository.findTransitions("job")).thenReturn(List.of(
                new TransitionRow("job", "ACTIVE", "DONE", "TECHNICIAN", "{\"when\":\"x\"}", 2),
                new TransitionRow("job", "DONE", "REVIEW", "WORKSHOP_ADMIN", null, 1)));

        var transitions = service.transitions("job", caller("TECHNICIAN"));
        assertEquals(2, transitions.size());
        assertEquals(Map.of("when", "x"), transitions.get(0).guard());
        assertEquals(2, transitions.get(0).version());
        assertTrue(transitions.get(1).guard().isEmpty(), "null guard reads as empty map");
    }

    @Test
    void updateJsonFailureIsContained() throws Exception {
        catalogByNamespace = Map.of("common", Map.of("k.open", "Open"));
        ObjectMapper broken = Mockito.mock(ObjectMapper.class);
        Mockito.when(broken.writeValueAsString(Mockito.any())).thenThrow(new JsonProcessingException("boom") {
        });
        Mockito.when(broken.readTree(anyString())).thenReturn(new ObjectMapper().readTree("{}"));
        ReferenceService failing = new ReferenceService(repository, uiMessages, audit, broken);
        Mockito.when(repository.find("job-status", "OPEN"))
                .thenReturn(Optional.of(row("OPEN", "ACTIVE", "{}")));

        var request = new ReferenceWriteRequest(null, "k.open", null, null, null, null,
                List.of("technician"), null);
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> failing.updateStatus("job", "OPEN", request, caller("PLATFORM_ADMIN")));
        assertTrue(error.getMessage().contains("Cannot serialize reference JSON"));
    }
}
