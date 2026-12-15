package com.truereport.shared.error;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.nio.charset.StandardCharsets;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FIX.3 / A-FF-04: every multipart failure on the guide-image upload (the
 * only multipart endpoint; evidence/vehicle-photo are binary PUTs) returns
 * the standard ProblemDetail envelope — 400 `BAD_MULTIPART` for malformed
 * bodies (including the audit's `{}` JSON repro), 413 `UPLOAD_TOO_LARGE`
 * for oversized files — never Spring's default 500 shape.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class MultipartErrorContractTest {

    private static final String GUIDE_IMAGES = "/api/v1/platform/master/guide-images";

    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private String platformToken() {
        ResponseEntity<String> resp = client().post()
                .uri("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", "platform@truereport.test",
                        "password", TestCredentials.devSeedPassword()))
                .retrieve().toEntity(String.class);
        try {
            return objectMapper.readTree(resp.getBody()).get("accessToken").asText();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private ResponseEntity<String> postRaw(String token, String contentType, byte[] body) {
        return client().post()
                .uri(GUIDE_IMAGES)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .header(HttpHeaders.CONTENT_TYPE, contentType)
                .body(body)
                .retrieve().toEntity(String.class);
    }

    private JsonNode expectStatus(String token, String contentType, byte[] body,
                                  HttpStatus expected, String expectedCode) {
        try {
            ResponseEntity<String> resp = postRaw(token, contentType, body);
            fail("expected " + expected.value() + " but got " + resp.getStatusCode().value()
                    + ": " + resp.getBody());
            return null;
        } catch (HttpStatusCodeException e) {
            // Numeric compare: Spring 7 renamed PAYLOAD_TOO_LARGE to CONTENT_TOO_LARGE.
            assertEquals(expected.value(), e.getStatusCode().value(),
                    e.getResponseBodyAsString());
            String raw = e.getResponseBodyAsString();
            assertFalse(raw.contains("stackTrace"), "must not leak a stack trace: " + raw);
            assertFalse(raw.contains("\"timestamp\""),
                    "must not use Spring's default error shape: " + raw);
            JsonNode bodyJson;
            try {
                bodyJson = objectMapper.readTree(raw);
            } catch (Exception ex) {
                throw new IllegalStateException(ex);
            }
            assertEquals(expected.value(), bodyJson.get("status").asInt());
            assertEquals(expectedCode, bodyJson.get("code").asText(), raw);
            assertTrue(bodyJson.hasNonNull("messageKey"), raw);
            assertTrue(bodyJson.has("traceId"), raw);
            return bodyJson;
        }
    }

    @Test
    void malformedMultipartReturns400ProblemDetail() {
        String token = platformToken();
        JsonNode body = expectStatus(token, "multipart/form-data",
                "not-a-multipart-body".getBytes(StandardCharsets.UTF_8),
                HttpStatus.BAD_REQUEST, "BAD_MULTIPART");
        assertEquals("error.multipart.badRequest", body.get("messageKey").asText());
    }

    @Test
    void jsonBodyToGuideImagesReturns400ProblemDetail() {
        // The original A-FF-04 repro: POST {} to the multipart endpoint.
        String token = platformToken();
        expectStatus(token, "application/json", "{}".getBytes(StandardCharsets.UTF_8),
                HttpStatus.BAD_REQUEST, "BAD_MULTIPART");
    }

    @Test
    void missingFilePartReturns400ProblemDetail() {
        String token = platformToken();
        String boundary = "----fx3missing";
        String bodyText = "--" + boundary + "--\r\n";
        expectStatus(token, "multipart/form-data; boundary=" + boundary,
                bodyText.getBytes(StandardCharsets.UTF_8),
                HttpStatus.BAD_REQUEST, "BAD_MULTIPART");
    }

    @Test
    void oversizedUploadReturns413ProblemDetail() {
        String token = platformToken();
        String boundary = "----fx3big";
        byte[] payload = new byte[1_500_000];
        java.util.Arrays.fill(payload, (byte) 'a');
        byte[] head = ("--" + boundary + "\r\n"
                + "Content-Disposition: form-data; name=\"file\"; filename=\"big.png\"\r\n"
                + "Content-Type: image/png\r\n\r\n").getBytes(StandardCharsets.UTF_8);
        byte[] tail = ("\r\n--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8);
        byte[] body = new byte[head.length + payload.length + tail.length];
        System.arraycopy(head, 0, body, 0, head.length);
        System.arraycopy(payload, 0, body, head.length, payload.length);
        System.arraycopy(tail, 0, body, head.length + payload.length, tail.length);
        JsonNode json = expectStatus(token, "multipart/form-data; boundary=" + boundary, body,
                HttpStatus.PAYLOAD_TOO_LARGE, "UPLOAD_TOO_LARGE");
        assertEquals("error.multipart.tooLarge", json.get("messageKey").asText());
    }
}
