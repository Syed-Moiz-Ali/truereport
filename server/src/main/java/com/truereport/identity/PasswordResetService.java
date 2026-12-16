package com.truereport.identity;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.mail.MailException;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.Optional;
import java.util.UUID;

/**
 * Forgot-password backend (M0-06, spec §D/§E/§G/§H/§K).
 *
 * <p>Request is existence-neutral: found ACTIVE users get a single-use
 * token (SHA-256 hash stored, raw token only in the emailed link);
 * unknown/disabled emails get the identical 202 with no mail. Reset
 * mirrors {@code AuthService.changePassword}: policy check, new hash,
 * stamp consumed, revoke every refresh session (old access tokens die
 * with their session via CurrentUserService). No token, email or
 * password value is ever logged or written to audit metadata — audit
 * rows carry only user id, action and a fixed reason code.
 *
 * <p>The emailed link targets {@code {PUBLIC_BASE_URL}/reset-password}
 * — the API-served web page M0-08 will build. This card builds no page.
 */
@Service
public class PasswordResetService {

    private static final Logger log = LoggerFactory.getLogger(PasswordResetService.class);
    private static final int TOKEN_TTL_MINUTES = 30;

    private final UserRepository users;
    private final PasswordResetTokenRepository resetTokens;
    private final RefreshTokenRepository refreshTokens;
    private final PasswordEncoder passwordEncoder;
    private final FieldAuditService auditService;
    private final MeterRegistry meterRegistry;
    private final JavaMailSender mailSender;
    private final String publicBaseUrl;
    private final String fromAddress;
    private final SecureRandom random = new SecureRandom();

    public PasswordResetService(UserRepository users,
                                PasswordResetTokenRepository resetTokens,
                                RefreshTokenRepository refreshTokens,
                                PasswordEncoder passwordEncoder,
                                FieldAuditService auditService,
                                MeterRegistry meterRegistry,
                                JavaMailSender mailSender,
                                @Value("${truereport.report.public-base-url:}") String publicBaseUrl,
                                @Value("${truereport.delivery.from-address:reports@truereport.local}")
                                String fromAddress) {
        this.users = users;
        this.resetTokens = resetTokens;
        this.refreshTokens = refreshTokens;
        this.passwordEncoder = passwordEncoder;
        this.auditService = auditService;
        this.meterRegistry = meterRegistry;
        this.mailSender = mailSender;
        String base = publicBaseUrl == null ? "" : publicBaseUrl.trim();
        this.publicBaseUrl = base.endsWith("/") ? base.substring(0, base.length() - 1) : base;
        this.fromAddress = fromAddress;
    }

    /**
     * Always neutral from the caller's perspective (spec rule 2): the
     * controller answers 202 {} whether or not a token was created.
     * Eligible = found by normalised email with status ACTIVE (locked
     * accounts may reset; lockout state is left untouched, mirroring
     * changePassword). At most one live token per user (rule 4).
     */
    @Transactional
    public void request(String email, byte[] ipHash) {
        Optional<User> found = (email == null || email.isBlank())
                ? Optional.empty()
                : users.findByEmailNormalized(User.normalizeEmail(email))
                        .filter(user -> user.getStatus() == UserStatus.ACTIVE);
        if (found.isEmpty()) {
            meterRegistry.counter("truereport.auth.password_reset", "outcome", "requested_unknown")
                    .increment();
            return;
        }
        User user = found.get();
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        for (PasswordResetToken prior : resetTokens.findByUserIdAndConsumedAtIsNull(user.getId())) {
            prior.consume(now);
            resetTokens.save(prior);
        }
        String rawToken = randomToken();
        resetTokens.save(new PasswordResetToken(user.getId(), hash(rawToken), ipHash,
                now, now.plusMinutes(TOKEN_TTL_MINUTES)));
        auditService.recordAuth(user.getId(), "PASSWORD_RESET_REQUESTED", null);
        meterRegistry.counter("truereport.auth.password_reset", "outcome", "requested").increment();
        sendResetMail(user, rawToken);
    }

    /**
     * Single transaction (spec §E order): hash lookup, consumed/expiry
     * checks, policy, set hash, stamp consumed, revoke all sessions.
     * A policy failure leaves the token live so the user can retry with
     * a compliant password while it remains valid.
     */
    @Transactional
    public void reset(String rawToken, String newPassword) {
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        Optional<PasswordResetToken> found = (rawToken == null || rawToken.isBlank())
                ? Optional.empty()
                : resetTokens.findByTokenHash(hash(rawToken));
        if (found.isEmpty()) {
            throw failure(null, "TOKEN_INVALID", "PASSWORD_RESET_TOKEN_INVALID",
                    "error.passwordReset.invalid", "Password reset token is invalid or expired");
        }
        PasswordResetToken stored = found.get();
        if (stored.getConsumedAt() != null) {
            throw failure(stored.getUserId(), "TOKEN_USED", "PASSWORD_RESET_TOKEN_USED",
                    "error.passwordReset.used", "Password reset token has already been used");
        }
        if (!stored.getExpiresAt().isAfter(now)) {
            throw failure(stored.getUserId(), "TOKEN_INVALID", "PASSWORD_RESET_TOKEN_INVALID",
                    "error.passwordReset.invalid", "Password reset token is invalid or expired");
        }
        try {
            PasswordPolicy.requireValid(newPassword);
        } catch (ApiException policy) {
            meterRegistry.counter("truereport.auth.password_reset", "outcome", "policy_failed")
                    .increment();
            throw policy;
        }
        User user = users.findById(stored.getUserId())
                .orElseThrow(() -> failure(stored.getUserId(), "TOKEN_INVALID",
                        "PASSWORD_RESET_TOKEN_INVALID", "error.passwordReset.invalid",
                        "Password reset token is invalid or expired"));
        user.setPasswordHash(passwordEncoder.encode(newPassword));
        users.save(user);
        stored.consume(now);
        resetTokens.save(stored);
        for (RefreshToken session : refreshTokens.findByUserIdAndRevokedAtIsNull(user.getId())) {
            session.revoke(now, null);
            refreshTokens.save(session);
        }
        auditService.recordAuth(user.getId(), "PASSWORD_RESET_COMPLETED", null);
        meterRegistry.counter("truereport.auth.password_reset", "outcome", "completed").increment();
    }

    /** Retention hook for a later scheduler (M6): rows expired over 7 days ago. No scheduler here. */
    @Transactional
    public int purgeExpired() {
        return resetTokens.deleteByExpiresAtBefore(
                LocalDateTime.now(ZoneOffset.UTC).minusDays(7));
    }

    private ApiException failure(UUID userId, String reason, String code, String messageKey, String message) {
        auditService.recordAuth(userId, "PASSWORD_RESET_FAILED", reason);
        meterRegistry.counter("truereport.auth.password_reset", "outcome",
                "TOKEN_USED".equals(reason) ? "used" : "invalid").increment();
        return new ApiException(HttpStatus.BAD_REQUEST, code, messageKey, message);
    }

    private void sendResetMail(User user, String rawToken) {
        String link = publicBaseUrl + "/reset-password?token=" + rawToken;
        String body = "Hello,\n"
                + "\n"
                + "We received a request to reset your TrueReport password.\n"
                + "\n"
                + "Reset it here (the link expires in 30 minutes):\n"
                + link + "\n"
                + "\n"
                + "If you did not request this, ignore this email — your password stays unchanged.\n";
        try {
            MimeMessage mime = mailSender.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(mime, true, "UTF-8");
            helper.setFrom(fromAddress);
            helper.setTo(user.getEmail());
            helper.setSubject("Reset your TrueReport password");
            helper.setText(body, false);
            mailSender.send(mime);
        } catch (MailException | MessagingException exception) {
            // Never log recipient, link or token — action only.
            log.warn("Password reset mail delivery failed");
        }
    }

    // Mirrors AuthService.randomToken/hash exactly (32 bytes, base64url, SHA-256).
    private String randomToken() {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private byte[] hash(String raw) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(raw.getBytes(StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }
}
