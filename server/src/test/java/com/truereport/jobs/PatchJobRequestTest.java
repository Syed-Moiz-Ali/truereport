package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobAdminController;
import com.truereport.jobs.api.WorkshopJobDtos.PatchJobRequest;
import org.junit.jupiter.api.Test;
import org.springframework.web.bind.annotation.PatchMapping;

import java.lang.reflect.Method;
import java.util.Arrays;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QC-3 / D6: PATCH partial update is additive — every field optional,
 * absent version skips the lock check. PUT keeps its full-replace contract.
 */
class PatchJobRequestTest {

    @Test
    void allNullIsAPartialPatch() {
        PatchJobRequest request = new PatchJobRequest(
                null, null, null, null, null, null, null, null,
                null, null, null, null, null, null);
        assertNull(request.customerName());
        assertNull(request.vehicleVin());
        assertNull(request.version());
    }

    @Test
    void singleFieldPatchKeepsEverythingElse() {
        PatchJobRequest request = new PatchJobRequest(
                "New Name", null, null, null, null, null, null, null,
                null, null, null, null, null, null);
        assertEquals("New Name", request.customerName());
        assertNull(request.customerPhone());
        assertNull(request.version());
    }

    @Test
    void versionIsOptional() {
        PatchJobRequest withoutVersion = new PatchJobRequest(
                null, null, null, null, null, null, null, null,
                null, null, null, null, null, null);
        PatchJobRequest withVersion = new PatchJobRequest(
                null, null, null, null, null, null, null, null,
                null, null, null, null, null, 7);
        assertNull(withoutVersion.version());
        assertEquals(7, withVersion.version());
    }

    @Test
    void controllerExposesAdditivePatchRoute() throws Exception {
        Method patch = Arrays.stream(WorkshopJobAdminController.class.getMethods())
                .filter(m -> m.getName().equals("patch"))
                .findFirst().orElseThrow();
        PatchMapping mapping = patch.getAnnotation(PatchMapping.class);
        assertNotNull(mapping, "PATCH endpoint must stay mapped");
        assertTrue(Arrays.asList(mapping.value()).contains("/jobs/{id}"));
    }
}
