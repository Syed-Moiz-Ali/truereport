package com.truereport.shared.web;

import com.truereport.shared.error.ApiException;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockHttpServletRequest;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M1-08 (decision #10): the binary evidence cap applies to every octet-stream
 * evidence PUT, passes bodies at the cap, rejects over-cap bodies with 413,
 * and refuses streamed bodies without a Content-Length with 411.
 */
class EvidenceUploadLimitInterceptorTest {

    private static final long CAP = 1024;

    private final EvidenceUploadLimitInterceptor interceptor =
            new EvidenceUploadLimitInterceptor(CAP);

    private MockHttpServletRequest request(String method, String uri, String contentType,
                                           long contentLength) {
        MockHttpServletRequest request = new MockHttpServletRequest(method, uri);
        if (contentType != null) {
            request.setContentType(contentType);
        }
        if (contentLength >= 0) {
            request.setContent(new byte[(int) contentLength]);
        }
        return request;
    }

    private boolean preHandle(MockHttpServletRequest request) {
        return interceptor.preHandle(request, new MockHttpServletResponse(), new Object());
    }

    private ApiException rejected(MockHttpServletRequest request) {
        return assertThrows(ApiException.class, () -> preHandle(request));
    }

    private static final String EVIDENCE_CONTENT =
            "/api/v1/technician/jobs/job-1/items/ENG-OIL-01/evidence/ev-1/content";
    private static final String VEHICLE_PHOTO_CONTENT =
            "/api/v1/technician/jobs/job-1/vehicle-photo/photo-1/content";

    @Test
    void bodyAtTheCapPasses() {
        assertTrue(preHandle(request("PUT", EVIDENCE_CONTENT,
                MediaType.APPLICATION_OCTET_STREAM_VALUE, CAP)));
        assertTrue(preHandle(request("PUT", VEHICLE_PHOTO_CONTENT,
                MediaType.APPLICATION_OCTET_STREAM_VALUE, CAP)));
    }

    @Test
    void overCapEvidenceContentIs413() {
        ApiException exception = rejected(request("PUT", EVIDENCE_CONTENT,
                MediaType.APPLICATION_OCTET_STREAM_VALUE, CAP + 1));
        assertEquals(HttpStatus.PAYLOAD_TOO_LARGE, exception.status());
        assertEquals("EVIDENCE_TOO_LARGE", exception.code());
    }

    @Test
    void overCapVehiclePhotoContentIs413() {
        ApiException exception = rejected(request("PUT", VEHICLE_PHOTO_CONTENT,
                MediaType.APPLICATION_OCTET_STREAM_VALUE, CAP + 1));
        assertEquals(HttpStatus.PAYLOAD_TOO_LARGE, exception.status());
        assertEquals("EVIDENCE_TOO_LARGE", exception.code());
    }

    @Test
    void missingContentLengthIs411() {
        ApiException exception = rejected(request("PUT", EVIDENCE_CONTENT,
                MediaType.APPLICATION_OCTET_STREAM_VALUE, -1));
        assertEquals(HttpStatus.LENGTH_REQUIRED, exception.status());
        assertEquals("EVIDENCE_LENGTH_REQUIRED", exception.code());
    }

    @Test
    void otherRequestsAreNotLimited() {
        // Not a PUT.
        assertTrue(preHandle(request("GET", EVIDENCE_CONTENT,
                MediaType.APPLICATION_OCTET_STREAM_VALUE, CAP + 1)));
        // Not octet-stream.
        assertTrue(preHandle(request("PUT", EVIDENCE_CONTENT,
                MediaType.APPLICATION_JSON_VALUE, CAP + 1)));
        // Not a content path.
        assertTrue(preHandle(request("PUT",
                "/api/v1/technician/jobs/job-1/items/ENG-OIL-01/evidence/init",
                MediaType.APPLICATION_OCTET_STREAM_VALUE, CAP + 1)));
        // Not a technician job path.
        assertTrue(preHandle(request("PUT", "/api/v1/workshop/jobs/job-1/evidence/ev-1/content",
                MediaType.APPLICATION_OCTET_STREAM_VALUE, CAP + 1)));
    }
}
