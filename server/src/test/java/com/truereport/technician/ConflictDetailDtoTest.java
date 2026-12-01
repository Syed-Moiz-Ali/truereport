package com.truereport.technician;

import com.truereport.technician.api.TechnicianDtos.ConflictDetailDto;
import com.truereport.technician.api.TechnicianInspectionController;
import org.junit.jupiter.api.Test;
import org.springframework.web.bind.annotation.GetMapping;

import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QD-4: additive conflict-detail endpoints. The local outbox stays
 * authoritative offline; these only confirm the server state while online.
 */
class ConflictDetailDtoTest {

    @Test
    void recordCarriesServerState() {
        ConflictDetailDto dto = new ConflictDetailDto(
                "BRAKES", 3L, 5L, "OPEN", "2026-11-30T10:00:00Z");
        assertEquals("BRAKES", dto.itemCode());
        assertEquals(3L, dto.clientRevision());
        assertEquals(5L, dto.serverRevision());
        assertEquals("OPEN", dto.state());
        assertEquals("2026-11-30T10:00:00Z", dto.createdAt());
    }

    @Test
    void controllerExposesListAndItemRoutes() {
        List<String> paths = Arrays.stream(TechnicianInspectionController.class.getMethods())
                .filter(m -> m.getAnnotation(GetMapping.class) != null)
                .flatMap(m -> Arrays.stream(m.getAnnotation(GetMapping.class).value()))
                .toList();
        assertTrue(paths.contains("/jobs/{id}/sync/conflicts"),
                "list route missing: " + paths);
        assertTrue(paths.contains("/jobs/{id}/sync/conflicts/{itemCode}"),
                "item route missing: " + paths);
    }

    @Test
    void syncConflictsMethodExists() throws Exception {
        Method list = TechnicianInspectionController.class.getMethod(
                "syncConflicts",
                org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken.class,
                String.class);
        assertEquals(List.class, list.getReturnType());
        Method item = TechnicianInspectionController.class.getMethod(
                "syncConflict",
                org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken.class,
                String.class, String.class);
        assertEquals(ConflictDetailDto.class, item.getReturnType());
    }
}
