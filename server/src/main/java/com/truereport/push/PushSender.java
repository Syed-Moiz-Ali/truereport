package com.truereport.push;

import com.truereport.billing.EntitlementService;
import com.truereport.shared.ratelimit.RateLimitStore;
import com.truereport.shared.security.SecretCipher;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopRepository;
import io.micrometer.core.instrument.MeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * M5-07: fan-out from an in-app notification to every active device token of
 * the recipient (M5-enterprise §C.4/§E/§G.7/§K).
 *
 * <p>Called next to the existing {@code platform_notifications} inserts. It
 * never blocks or breaks the business flow: inside a transaction the send is
 * registered for AFTER COMMIT (a rolled-back job sends nothing), and it runs in
 * its own {@code REQUIRES_NEW} transaction so the committed business
 * transaction's resources are never reused. Failures are logged and counted,
 * never thrown.
 *
 * <p>Gates: the plan's {@code push_enabled} feature (all tiers by default) and
 * an in-memory per-user rate limit. Tokens are USER-scoped - a send selects the
 * user's active tokens only, across organisations, because a device belongs to
 * the person, not the tenant. A provider UNREGISTERED answer deactivates that
 * row; other failures leave it active for the next event.
 */
@Service
public class PushSender {

    /** Same wire code as the delivery plan gates (§G.6). */
    public static final String BLOCK_FEATURE = "PLAN_FEATURE_DISABLED";

    private static final Logger log = LoggerFactory.getLogger(PushSender.class);

    private final DeviceTokenRepository tokens;
    private final SecretCipher cipher;
    private final ObjectProvider<PushProvider> providers;
    private final EntitlementService entitlements;
    private final WorkshopRepository workshops;
    private final MeterRegistry meters;
    private final Clock clock;
    private final TransactionTemplate newTransaction;
    private final PushRateLimiter rateLimiter;

    public PushSender(DeviceTokenRepository tokens,
                      SecretCipher cipher,
                      ObjectProvider<PushProvider> providers,
                      EntitlementService entitlements,
                      WorkshopRepository workshops,
                      MeterRegistry meters,
                      Clock clock,
                      PlatformTransactionManager transactionManager,
                      RateLimitStore rateLimitStore,
                      @Value("${truereport.push.rate-per-user-per-minute:30}")
                      int ratePerUserPerMinute) {
        this.tokens = tokens;
        this.cipher = cipher;
        this.providers = providers;
        this.entitlements = entitlements;
        this.workshops = workshops;
        this.meters = meters;
        this.clock = clock;
        this.newTransaction = new TransactionTemplate(transactionManager);
        this.newTransaction.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        this.rateLimiter = new PushRateLimiter(ratePerUserPerMinute, rateLimitStore);
    }

    /**
     * Pushes a nudge for an in-app notification. {@code workshopId} supplies
     * the organisation for the plan gate; {@code payload} is the notification
     * payload (only an allow-list of keys reaches the device).
     */
    public void sendToUser(UUID userId, UUID workshopId, String type, Map<String, ?> payload) {
        if (userId == null) {
            return;
        }
        Map<String, String> data = dataOf(type, payload);
        String body = PushMessages.body(type, data.get("reference"));
        afterCommit(() -> deliver(userId, workshopId, PushMessages.TITLE, body, data));
    }

    /** String-id overload for the existing notification helpers (malformed ids are ignored). */
    public void sendToUser(String userId, String workshopId, String type,
                           Map<String, ?> payload) {
        UUID user = uuid(userId);
        if (user == null) {
            return;
        }
        sendToUser(user, uuid(workshopId), type, payload);
    }

    static UUID uuid(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return UUID.fromString(value.trim());
        } catch (IllegalArgumentException exception) {
            return null;
        }
    }

    /** After-commit entry (also the direct entry for tests outside a transaction). */
    void deliver(UUID userId, UUID workshopId, String title, String body,
                 Map<String, String> data) {
        PushProvider provider = providers.getIfAvailable();
        if (provider == null) {
            return;
        }
        UUID organisationId = organisationOf(workshopId);
        if (entitlements.pushBlockReason(organisationId) != null) {
            meters.counter("truereport.push.skipped", "reason", BLOCK_FEATURE).increment();
            return;
        }
        if (!rateLimiter.allows(userId)) {
            meters.counter("truereport.push.skipped", "reason", "RATE_LIMITED").increment();
            return;
        }
        List<DeviceToken> active = tokens.findByUserIdAndActiveTrueOrderByCreatedAtAsc(userId);
        for (DeviceToken token : active) {
            send(provider, token, title, body, data);
        }
    }

    private void send(PushProvider provider, DeviceToken token, String title, String body,
                      Map<String, String> data) {
        String raw;
        try {
            raw = cipher.decrypt(token.getTokenEnc());
        } catch (RuntimeException exception) {
            // Unreadable ciphertext (lost/rotated key): the row can never send.
            token.deactivate(java.time.LocalDateTime.now(clock));
            tokens.save(token);
            meters.counter("truereport.push.failed", "reason", "TOKEN_UNREADABLE").increment();
            return;
        }
        PushProvider.PushResult result;
        try {
            result = provider.send(
                    new PushProvider.PushMessage(raw, token.getPlatform(), title, body, data));
        } catch (RuntimeException exception) {
            meters.counter("truereport.push.failed", "reason", "PROVIDER_FAILURE").increment();
            return;
        }
        if (result.accepted()) {
            meters.counter("truereport.push.sent", "platform", token.getPlatform()).increment();
            return;
        }
        if (result.invalidToken()) {
            token.deactivate(java.time.LocalDateTime.now(clock));
            tokens.save(token);
            meters.counter("truereport.push.invalidated", "platform", token.getPlatform())
                    .increment();
            return;
        }
        meters.counter("truereport.push.failed", "reason",
                result.errorCode() == null ? "PUSH_FAILED" : result.errorCode()).increment();
    }

    private UUID organisationOf(UUID workshopId) {
        if (workshopId == null) {
            return null;
        }
        return workshops.findById(workshopId).map(Workshop::getOrganisationId).orElse(null);
    }

    /**
     * Runs the action after the current transaction commits; without a
     * transaction it runs now. The action always gets a fresh transaction so a
     * JPA repository call never joins the already-committed one.
     */
    private void afterCommit(Runnable action) {
        Runnable guarded = () -> {
            try {
                newTransaction.executeWithoutResult(status -> action.run());
            } catch (RuntimeException exception) {
                log.warn("Push fan-out failed: {}", exception.getMessage());
            }
        };
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(
                    new TransactionSynchronization() {
                        @Override
                        public void afterCommit() {
                            guarded.run();
                        }
                    });
        } else {
            guarded.run();
        }
    }

    /**
     * Only an allow-list of notification keys reaches the device: ids and
     * references for the deep link, never customer PII from the payload.
     */
    static Map<String, String> dataOf(String type, Map<String, ?> payload) {
        Map<String, String> data = new LinkedHashMap<>();
        if (type != null && !type.isBlank()) {
            data.put("type", type);
        }
        if (payload != null) {
            for (String key : List.of("jobId", "reference", "reason")) {
                Object value = payload.get(key);
                if (value != null && !String.valueOf(value).isBlank()) {
                    data.put(key, String.valueOf(value));
                }
            }
        }
        return data;
    }
}
