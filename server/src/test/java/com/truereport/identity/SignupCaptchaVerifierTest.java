package com.truereport.identity;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M7-02: the captcha seam against a real in-process HTTP server (loopback
 * only - no provider, no external network). Pins the canonical form POST
 * (secret + response + remoteip), the success/failure mapping, fail-closed
 * transport handling, the no-call-when-disabled default and the loud
 * misconfiguration failures.
 */
class SignupCaptchaVerifierTest {

    private HttpServer server;
    private final List<String> requestBodies = new CopyOnWriteArrayList<>();
    private final List<String> contentTypes = new CopyOnWriteArrayList<>();
    private final AtomicInteger status = new AtomicInteger(200);
    private volatile String responseBody = "{\"success\":true}";

    @BeforeEach
    void startServer() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/siteverify", exchange -> {
            requestBodies.add(new String(exchange.getRequestBody().readAllBytes(),
                    StandardCharsets.UTF_8));
            contentTypes.add(exchange.getRequestHeaders().getFirst("Content-Type"));
            byte[] out = responseBody.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(status.get(), out.length);
            exchange.getResponseBody().write(out);
            exchange.close();
        });
        server.start();
    }

    @AfterEach
    void stopServer() {
        server.stop(0);
    }

    private String url() {
        return "http://127.0.0.1:" + server.getAddress().getPort() + "/siteverify";
    }

    private SignupCaptchaVerifier verifier(boolean enabled, String provider, String secret,
                                           String verifyUrl) {
        return new SignupCaptchaVerifier(enabled, provider, secret, verifyUrl, 2000, 2000,
                new ObjectMapper());
    }

    @Test
    void disabledMakesNoNetworkCallAndAlwaysPasses() {
        SignupCaptchaVerifier verifier = verifier(false, "turnstile", "", url());

        assertFalse(verifier.enabled());
        assertEquals(SignupCaptchaVerifier.Outcome.PASSED, verifier.verify(null, null));
        assertEquals(SignupCaptchaVerifier.Outcome.PASSED, verifier.verify("any", "127.0.0.1"));
        assertTrue(requestBodies.isEmpty(), "disabled captcha must never call the provider");
    }

    @Test
    void postsTheCanonicalFormAndAcceptsSuccess() {
        SignupCaptchaVerifier verifier = verifier(true, "turnstile", "s3cret", url());

        assertEquals(SignupCaptchaVerifier.Outcome.PASSED, verifier.verify("token-abc", "203.0.113.7"));

        assertEquals(1, requestBodies.size());
        String body = requestBodies.get(0);
        assertTrue(body.contains("secret=s3cret"), body);
        assertTrue(body.contains("response=token-abc"), body);
        assertTrue(body.contains("remoteip=203.0.113.7"), body);
        assertTrue(contentTypes.get(0).startsWith("application/x-www-form-urlencoded"));
    }

    @Test
    void remoteIpIsOptional() {
        SignupCaptchaVerifier verifier = verifier(true, "turnstile", "s3cret", url());

        assertEquals(SignupCaptchaVerifier.Outcome.PASSED, verifier.verify("token-abc", " "));

        assertFalse(requestBodies.get(0).contains("remoteip="), requestBodies.get(0));
    }

    @Test
    void explicitSuccessFalseIsRejected() {
        responseBody = "{\"success\":false,\"error-codes\":[\"invalid-input-response\"]}";
        SignupCaptchaVerifier verifier = verifier(true, "turnstile", "s3cret", url());

        assertEquals(SignupCaptchaVerifier.Outcome.REJECTED, verifier.verify("bad", null));
    }

    @Test
    void blankOrOversizedTokenIsRejectedWithoutACall() {
        SignupCaptchaVerifier verifier = verifier(true, "turnstile", "s3cret", url());

        assertEquals(SignupCaptchaVerifier.Outcome.REJECTED, verifier.verify(null, null));
        assertEquals(SignupCaptchaVerifier.Outcome.REJECTED, verifier.verify("  ", null));
        assertEquals(SignupCaptchaVerifier.Outcome.REJECTED,
                verifier.verify("x".repeat(SignupCaptchaVerifier.MAX_TOKEN_LENGTH + 1), null));
        assertTrue(requestBodies.isEmpty());
    }

    @Test
    void providerErrorsFailClosed() {
        SignupCaptchaVerifier verifier = verifier(true, "turnstile", "s3cret", url());

        status.set(500);
        assertEquals(SignupCaptchaVerifier.Outcome.UNAVAILABLE, verifier.verify("token", null));

        status.set(200);
        responseBody = "not-json";
        assertEquals(SignupCaptchaVerifier.Outcome.UNAVAILABLE, verifier.verify("token", null));

        responseBody = "{\"success\":true}";
        SignupCaptchaVerifier unreachable =
                verifier(true, "turnstile", "s3cret", "http://127.0.0.1:1/siteverify");
        assertEquals(SignupCaptchaVerifier.Outcome.UNAVAILABLE, unreachable.verify("token", null));
    }

    @Test
    void enabledWithoutSecretFailsFast() {
        assertThrows(IllegalStateException.class,
                () -> verifier(true, "turnstile", " ", url()));
    }

    @Test
    void unknownProviderFailsFast() {
        assertThrows(IllegalStateException.class,
                () -> verifier(true, "recaptcha", "s3cret", ""));
    }

    @Test
    void hcaptchaIsAnAcceptedProviderName() {
        SignupCaptchaVerifier verifier = verifier(true, "hcaptcha", "s3cret", "");

        assertTrue(verifier.enabled());
        assertEquals(SignupCaptchaVerifier.Outcome.REJECTED, verifier.verify(" ", null));
    }
}
