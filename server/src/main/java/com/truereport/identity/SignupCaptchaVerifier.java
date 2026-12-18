package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Locale;

/**
 * M7-02: optional signup captcha verification seam (M7-go-to-market §E/§J).
 *
 * <p>Q95 keeps captcha <strong>off by default</strong>: email verification and
 * the IP/email rate limits are the primary abuse controls, and this is enabled
 * only if abuse is observed. The contract is the canonical server-side
 * siteverify call shared by Turnstile and hCaptcha: one form-encoded POST with
 * {@code secret}, {@code response} and (when known) {@code remoteip}, answered
 * with {@code {"success": true|false}}. The secret is env-only
 * ({@code SIGNUP_CAPTCHA_SECRET}) and is never logged; the token is never
 * logged either.
 *
 * <p>Failure policy is fail-closed: a blank/oversized token is
 * {@link Outcome#REJECTED} without any network call, a transport error,
 * non-2xx answer or unparseable body is {@link Outcome#UNAVAILABLE} (the
 * caller refuses the request), and only an explicit {@code success:true} is
 * {@link Outcome#PASSED}. Redirects are never followed. When disabled,
 * {@link #verify} returns {@link Outcome#PASSED} without touching the network,
 * so M7-01 behaviour is unchanged.
 */
@Component
public class SignupCaptchaVerifier {

    public static final String TURNSTILE_SITEVERIFY_URL =
            "https://challenges.cloudflare.com/turnstile/v0/siteverify";
    public static final String HCAPTCHA_SITEVERIFY_URL = "https://hcaptcha.com/siteverify";

    /** Provider token bound (the widget token is never a free-form document). */
    static final int MAX_TOKEN_LENGTH = 2048;

    /** What the provider answered (or could not answer). */
    public enum Outcome {
        PASSED, REJECTED, UNAVAILABLE
    }

    private final boolean enabled;
    private final String secret;
    private final URI verifyUri;
    private final ObjectMapper objectMapper;
    private final HttpClient http;
    private final Duration requestTimeout;

    public SignupCaptchaVerifier(
            @Value("${truereport.signup.captcha.enabled:false}") boolean enabled,
            @Value("${truereport.signup.captcha.provider:turnstile}") String provider,
            @Value("${truereport.signup.captcha.secret:}") String secret,
            @Value("${truereport.signup.captcha.verify-url:}") String verifyUrl,
            @Value("${truereport.signup.captcha.connect-timeout-ms:5000}") long connectTimeoutMs,
            @Value("${truereport.signup.captcha.request-timeout-ms:5000}") long requestTimeoutMs,
            ObjectMapper objectMapper) {
        this.enabled = enabled;
        this.secret = secret == null ? "" : secret.trim();
        this.objectMapper = objectMapper;
        this.requestTimeout = Duration.ofMillis(Math.max(1, requestTimeoutMs));
        this.http = HttpClient.newBuilder()
                .connectTimeout(Duration.ofMillis(Math.max(1, connectTimeoutMs)))
                .build();
        if (!enabled) {
            this.verifyUri = null;
            return;
        }
        if (this.secret.isEmpty()) {
            throw new IllegalStateException(
                    "Signup captcha is enabled but SIGNUP_CAPTCHA_SECRET is empty");
        }
        String override = verifyUrl == null ? "" : verifyUrl.trim();
        if (!override.isEmpty()) {
            this.verifyUri = URI.create(override);
            return;
        }
        String normalized = provider == null ? "" : provider.trim().toLowerCase(Locale.ROOT);
        this.verifyUri = switch (normalized) {
            case "turnstile" -> URI.create(TURNSTILE_SITEVERIFY_URL);
            case "hcaptcha" -> URI.create(HCAPTCHA_SITEVERIFY_URL);
            default -> throw new IllegalStateException(
                    "Unknown signup captcha provider (expected turnstile or hcaptcha)");
        };
    }

    public boolean enabled() {
        return enabled;
    }

    /**
     * Redeems one provider token. Never throws: every failure mode maps to an
     * {@link Outcome} the caller turns into a response.
     */
    public Outcome verify(String token, String remoteIp) {
        if (!enabled) {
            return Outcome.PASSED;
        }
        if (token == null || token.isBlank() || token.length() > MAX_TOKEN_LENGTH) {
            return Outcome.REJECTED;
        }
        StringBuilder form = new StringBuilder()
                .append("secret=").append(encode(secret))
                .append("&response=").append(encode(token.trim()));
        if (remoteIp != null && !remoteIp.isBlank()) {
            form.append("&remoteip=").append(encode(remoteIp));
        }
        HttpRequest request = HttpRequest.newBuilder(verifyUri)
                .timeout(requestTimeout)
                .header("Content-Type", "application/x-www-form-urlencoded")
                .POST(HttpRequest.BodyPublishers.ofString(form.toString(), StandardCharsets.UTF_8))
                .build();
        try {
            HttpResponse<String> response =
                    http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                return Outcome.UNAVAILABLE;
            }
            JsonNode body = objectMapper.readTree(response.body());
            return body.path("success").asBoolean(false) ? Outcome.PASSED : Outcome.REJECTED;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return Outcome.UNAVAILABLE;
        } catch (IOException | RuntimeException exception) {
            // Fail closed. The exception type is enough for a log line; the
            // URL, secret and token never appear in it.
            return Outcome.UNAVAILABLE;
        }
    }

    private static String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
    }
}
