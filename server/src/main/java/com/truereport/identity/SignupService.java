package com.truereport.identity;

import com.truereport.identity.api.AuthResponse;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.mail.MailService;
import com.truereport.shared.ratelimit.RateLimitStore;
import com.truereport.tenancy.OrganisationService;
import com.truereport.tenancy.api.OrganisationDtos.OrganisationCreatedDto;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.Map;
import java.util.UUID;

/**
 * M7-01: public self-signup backend (M7-go-to-market §E/§F/§G/§J).
 *
 * <p>Three steps, nothing tenant-visible before the email is proven:
 * <ol>
 *   <li>{@link #requestVerification} - neutral 202 always: per-email budget
 *       (hashed key, shared {@link RateLimitStore}; the per-IP budget is the
 *       auth filter's {@code signup} bucket), an existing account is answered
 *       exactly like a new one (no mail, no enumeration), otherwise a
 *       24h single-use token row is stored (SHA-256 hash only) and the link
 *       {@code {PUBLIC_BASE_URL}/signup/verify?token=...} is mailed via the
 *       M3-05 {@link MailService}.</li>
 *   <li>{@link #verify} - exchanges the emailed token for a short-lived
 *       completion credential by rotating the stored hash (the emailed link
 *       dies on use; §D's table needs no extra column).</li>
 *   <li>{@link #complete} - single transaction: password policy, one org +
 *       first branch + ORG_OWNER via the M1-05 core
 *       ({@link OrganisationService#provision}), the M3-01 trial hook, the
 *       token consumed, {@code SIGNUP_COMPLETED} audited, then auto-login.
 *       A token is single-use (§G.2: no second trial); a policy failure
 *       leaves it live for a retry.</li>
 * </ol>
 *
 * <p>M7-02 abuse controls layer on top: when captcha is enabled (Q95 keeps it
 * default off) the request step first redeems the token through
 * {@link SignupCaptchaVerifier} and refuses blank/rejected tokens (400) or an
 * unreachable provider (503, fail closed); disposable domains from
 * {@link DisposableEmailDomains} are answered with the same neutral 202 and no
 * mail. The per-IP bucket and per-email budget stay the primary limits, and
 * the 32-byte token keeps guessing out of reach.
 */
@Service
public class SignupService {

    static final Duration REQUEST_TTL = Duration.ofHours(24);
    static final Duration COMPLETION_TTL = Duration.ofMinutes(15);

    private final SignupVerificationRepository verifications;
    private final UserRepository users;
    private final OrganisationService organisations;
    private final AuthService authService;
    private final MailService mailService;
    private final RateLimitStore rateLimitStore;
    private final SignupCaptchaVerifier captchaVerifier;
    private final DisposableEmailDomains disposableDomains;
    private final TransactionTemplate transactionTemplate;
    private final MeterRegistry meterRegistry;
    private final FieldAuditService auditService;
    private final String publicBaseUrl;
    private final boolean enabled;
    private final Duration emailWindow;
    private final int emailMax;
    private final SecureRandom random = new SecureRandom();

    public SignupService(SignupVerificationRepository verifications, UserRepository users,
                         OrganisationService organisations, AuthService authService,
                         MailService mailService, RateLimitStore rateLimitStore,
                         MeterRegistry meterRegistry, FieldAuditService auditService,
                         SignupCaptchaVerifier captchaVerifier,
                         DisposableEmailDomains disposableDomains,
                         TransactionTemplate transactionTemplate,
                         @Value("${truereport.report.public-base-url:}") String publicBaseUrl,
                         @Value("${truereport.signup.enabled:false}") boolean enabled,
                         @Value("${truereport.signup.rate-limit.email-window:PT24H}")
                         Duration emailWindow,
                         @Value("${truereport.signup.rate-limit.email-max:3}") int emailMax) {
        this.verifications = verifications;
        this.users = users;
        this.organisations = organisations;
        this.authService = authService;
        this.mailService = mailService;
        this.rateLimitStore = rateLimitStore;
        this.meterRegistry = meterRegistry;
        this.auditService = auditService;
        this.captchaVerifier = captchaVerifier;
        this.disposableDomains = disposableDomains;
        this.transactionTemplate = transactionTemplate;
        String base = publicBaseUrl == null ? "" : publicBaseUrl.trim();
        this.publicBaseUrl = base.endsWith("/") ? base.substring(0, base.length() - 1) : base;
        this.enabled = enabled;
        this.emailWindow = emailWindow;
        this.emailMax = emailMax;
    }

    /**
     * §G.1/§J: starts nothing but a verification row. Neutral from the
     * caller's perspective - the controller answers 202 whether the mail was
     * sent, the account already exists, the email budget is spent or the
     * domain is a known disposable one. Captcha is the one deliberate
     * exception: it runs only when enabled (Q95 default off) and gates the
     * request before any email work.
     *
     * <p>Deliberately not {@code @Transactional} as a whole: the captcha
     * provider call is outbound HTTP and must never hold a database
     * connection (a slow provider under a bot flood would starve the pool).
     * Only the row work runs in {@link TransactionTemplate}.
     */
    public void requestVerification(String email, String captchaToken, String remoteIp) {
        requireEnabled();
        if (captchaVerifier.enabled()) {
            SignupCaptchaVerifier.Outcome outcome = captchaVerifier.verify(captchaToken, remoteIp);
            if (outcome == SignupCaptchaVerifier.Outcome.UNAVAILABLE) {
                meterRegistry.counter("truereport.signup.request", "result", "captcha_unavailable")
                        .increment();
                throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "SIGNUP_CAPTCHA_UNAVAILABLE",
                        "error.signup.captchaUnavailable",
                        "Captcha verification is temporarily unavailable");
            }
            if (outcome != SignupCaptchaVerifier.Outcome.PASSED) {
                meterRegistry.counter("truereport.signup.request", "result", "captcha_rejected")
                        .increment();
                throw new ApiException(HttpStatus.BAD_REQUEST, "SIGNUP_CAPTCHA_INVALID",
                        "error.signup.captcha", "Captcha verification failed");
            }
        }
        String normalized = User.normalizeEmail(email);
        if (normalized == null || normalized.isBlank()) {
            return;
        }
        if (disposableDomains.isDisposable(normalized)) {
            // Same neutral 202 as every other refusal: no mail, no row, and no
            // hint that the address was recognised.
            meterRegistry.counter("truereport.signup.request", "result", "disposable_domain")
                    .increment();
            return;
        }
        transactionTemplate.executeWithoutResult(status -> sendVerification(email, normalized));
    }

    /** The M7-01 request body, unchanged, in its own transaction. */
    private void sendVerification(String email, String normalized) {
        RateLimitStore.Decision decision = rateLimitStore.hit(
                "signup:email|" + sha256Hex(normalized), emailWindow, emailMax);
        if (!decision.allowed()) {
            // Neutral: same 202, no mail. The counters differ, the response cannot.
            meterRegistry.counter("truereport.signup.request", "result", "rate_limited")
                    .increment();
            return;
        }
        if (users.findByEmailNormalized(normalized).isPresent()) {
            // No enumeration and no second trial (§G.2): identical 202, no mail.
            meterRegistry.counter("truereport.signup.request", "result", "existing_account")
                    .increment();
            return;
        }
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        for (SignupVerification prior :
                verifications.findByEmailNormalizedAndConsumedAtIsNull(normalized)) {
            prior.consume(now);
            verifications.save(prior);
        }
        String rawToken = randomToken();
        verifications.save(new SignupVerification(normalized, hash(rawToken), now,
                now.plus(REQUEST_TTL)));
        meterRegistry.counter("truereport.signup.request", "result", "sent").increment();
        sendVerificationMail(email.trim(), rawToken);
    }

    /** Exchanges the emailed token for the short-lived completion credential. */
    @Transactional
    public VerifyResult verify(String rawToken) {
        requireEnabled();
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        SignupVerification stored = lookup(rawToken);
        if (stored == null || !stored.getExpiresAt().isAfter(now)) {
            meterRegistry.counter("truereport.signup.verify", "result", "invalid").increment();
            throw tokenInvalid();
        }
        if (stored.getConsumedAt() != null) {
            meterRegistry.counter("truereport.signup.verify", "result", "used").increment();
            throw tokenUsed();
        }
        String completionToken = randomToken();
        stored.rotate(hash(completionToken), now.plus(COMPLETION_TTL));
        verifications.save(stored);
        meterRegistry.counter("truereport.signup.verify", "result", "verified").increment();
        return new VerifyResult(completionToken, COMPLETION_TTL.toSeconds());
    }

    /**
     * One transaction: everything below is all-or-nothing. The returned
     * session is the ordinary login session of the just-created ORG_OWNER
     * (the M1-03 selection rules apply unchanged).
     */
    @Transactional
    public AuthResponse complete(String completionToken, String orgName, String branchName,
                                 String ownerName, String password, HttpServletRequest http) {
        requireEnabled();
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        SignupVerification stored = lookup(completionToken);
        if (stored == null || stored.getConsumedAt() != null
                || !stored.getExpiresAt().isAfter(now)) {
            meterRegistry.counter("truereport.signup.complete", "result", "invalid").increment();
            throw tokenInvalid();
        }
        PasswordPolicy.requireValid(password);
        String email = stored.getEmailNormalized();
        if (users.findByEmailNormalized(email).isPresent()) {
            // Revealed only after the mailbox was proven (§G.2) - never before.
            meterRegistry.counter("truereport.signup.complete", "result", "email_exists")
                    .increment();
            throw ApiException.conflict("USER_EMAIL_EXISTS",
                    "An account with this email already exists");
        }
        OrganisationCreatedDto created = organisations.provision(
                new OrganisationService.ProvisionInput(orgName.trim(), null, null, null, null,
                        branchName.trim(), email, ownerName.trim(), password),
                null, http);
        stored.consume(now);
        verifications.save(stored);
        UUID organisationId = created.organisation().id();
        UUID branchId = created.branch().id();
        UUID ownerUserId = users.findByEmailNormalized(email).orElseThrow().getId();
        auditService.recordActor(ownerUserId, "ORG_OWNER", "SIGNUP_COMPLETED", "ORGANISATION",
                organisationId,
                Map.of("organisationId", organisationId.toString(),
                        "branchId", branchId.toString(),
                        "slug", created.organisation().slug()),
                null, organisationId, branchId);
        meterRegistry.counter("truereport.signup.complete", "result", "completed").increment();
        return authService.login(email, password);
    }

    /**
     * Retention hook for a later scheduler (§H): rows expired over 7 days ago.
     * No scheduler here - registering the class with the M6-09 retention
     * registry is a follow-up, mirroring {@code PasswordResetService}.
     */
    @Transactional
    public int purgeExpired() {
        return verifications.deleteByExpiresAtBefore(
                LocalDateTime.now(ZoneOffset.UTC).minusDays(7));
    }

    /** Short-lived completion credential returned by {@link #verify}. */
    public record VerifyResult(String completionToken, long expiresInSeconds) {
    }

    private SignupVerification lookup(String rawToken) {
        if (rawToken == null || rawToken.isBlank()) {
            return null;
        }
        return verifications.findByTokenHash(hash(rawToken)).orElse(null);
    }

    private void requireEnabled() {
        if (!enabled) {
            // §M: dark until the pilot gate flips SIGNUP_ENABLED. 404 keeps the
            // unlaunched surface invisible.
            throw ApiException.notFound();
        }
    }

    private static ApiException tokenInvalid() {
        return new ApiException(HttpStatus.BAD_REQUEST, "SIGNUP_TOKEN_INVALID",
                "error.signup.invalid", "Signup link is invalid or expired");
    }

    private static ApiException tokenUsed() {
        return new ApiException(HttpStatus.BAD_REQUEST, "SIGNUP_TOKEN_USED",
                "error.signup.used", "Signup link has already been used");
    }

    private void sendVerificationMail(String to, String rawToken) {
        String link = publicBaseUrl + "/signup/verify?token=" + rawToken;
        String body = "Hello,\n"
                + "\n"
                + "You (or someone using this address) asked to create a TrueReport workshop account.\n"
                + "\n"
                + "Continue signup here (the link expires in 24 hours):\n"
                + link + "\n"
                + "\n"
                + "If you did not request this, ignore this email - no account will be created.\n";
        // MailService logs only the exception type; recipient, link and token
        // are never logged here.
        mailService.send(to, "Create your TrueReport account", body);
    }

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

    private String sha256Hex(String value) {
        return java.util.HexFormat.of().formatHex(hash(value));
    }
}
