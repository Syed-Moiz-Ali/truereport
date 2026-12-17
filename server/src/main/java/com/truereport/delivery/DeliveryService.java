package com.truereport.delivery;

import com.truereport.delivery.sms.E164;
import com.truereport.delivery.api.DeliveryAttemptDto;
import com.truereport.delivery.api.DeliveryDto;
import com.truereport.delivery.api.DeliveryReadinessDto;
import com.truereport.delivery.api.SendDeliveryRequest;
import com.truereport.billing.EntitlementService;
import com.truereport.billing.UsageService;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.jobs.PlatformJobStore.LinkRow;
import com.truereport.jobs.PlatformJobStore.ReportVersionRow;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.localization.LanguageRepository;
import com.truereport.localization.api.LanguageDtos.LanguageDto;
import com.truereport.reports.PlatformReportPdfRenderer;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.BrandProfile;
import com.truereport.tenancy.BrandResolver;
import com.truereport.webhook.WebhookEventType;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Report delivery for platform jobs. The legacy {@code inspection_jobs} stack is
 * no longer a delivery source: jobs, report versions and public links all come
 * from the clean {@code platform_*} tables, so every workshop job — not only the
 * legacy reference job — can be delivered.
 */
@Service
public class DeliveryService {

    private static final Set<String> CHANNELS = Set.of("WHATSAPP", "SMS", "EMAIL");
    private static final Set<String> FAILURE_STATUSES = Set.of("FAILED", "RETRY_PENDING", "DEAD_LETTER");

    private final DeliveryRequestRepository requests;
    private final DeliveryAttemptRepository attempts;
    private final DeliveryProviderRegistry providers;
    private final DeliveryRecipientPolicy recipientPolicy;
    private final PlatformJobStore jobs;
    private final LanguageRepository languages;
    private final PlatformJobTokenService tokens;
    private final PlatformReportPdfRenderer pdfRenderer;
    private final FieldAuditService auditService;
    private final MeterRegistry meterRegistry;
    private final int maxAttempts;
    private final int retryBaseSeconds;
    private final int rateLimitPerHour;
    private final long emailMaxAttachmentBytes;
    private final String publicBaseUrl;
    private final UsageService usage;
    private final EntitlementService entitlements;
    private final com.truereport.tenancy.WorkshopRepository workshops;
    private final BrandResolver brands;
    private final OutboxWriter outbox;

    public DeliveryService(DeliveryRequestRepository requests,
                           DeliveryAttemptRepository attempts,
                           DeliveryProviderRegistry providers,
                           DeliveryRecipientPolicy recipientPolicy,
                           PlatformJobStore jobs,
                           LanguageRepository languages,
                           PlatformJobTokenService tokens,
                           PlatformReportPdfRenderer pdfRenderer,
                           FieldAuditService auditService,
                           MeterRegistry meterRegistry,
                           @Value("${truereport.delivery.max-attempts:3}") int maxAttempts,
                           @Value("${truereport.delivery.retry-base-seconds:30}") int retryBaseSeconds,
                           @Value("${truereport.delivery.rate-limit-per-hour:10}") int rateLimitPerHour,
                           @Value("${truereport.delivery.email-max-attachment-bytes:10485760}")
                           long emailMaxAttachmentBytes,
                           @Value("${truereport.report.public-base-url:}")
                           String publicBaseUrl,
                           UsageService usage,
                           EntitlementService entitlements,
                           com.truereport.tenancy.WorkshopRepository workshops,
                           BrandResolver brands,
                           OutboxWriter outbox) {        this.requests = requests;
        this.attempts = attempts;
        this.providers = providers;
        this.recipientPolicy = recipientPolicy;
        this.jobs = jobs;
        this.languages = languages;
        this.tokens = tokens;
        this.pdfRenderer = pdfRenderer;
        this.auditService = auditService;
        this.meterRegistry = meterRegistry;
        this.maxAttempts = maxAttempts;
        this.retryBaseSeconds = retryBaseSeconds;
        this.rateLimitPerHour = rateLimitPerHour;
        this.emailMaxAttachmentBytes = emailMaxAttachmentBytes;
        this.publicBaseUrl = publicBaseUrl.endsWith("/")
                ? publicBaseUrl.substring(0, publicBaseUrl.length() - 1) : publicBaseUrl;
        this.usage = usage;
        this.entitlements = entitlements;
        this.workshops = workshops;
        this.brands = brands;
        this.outbox = outbox;
    }

    @Transactional
    public DeliveryDto request(CurrentUser caller, UUID jobId, SendDeliveryRequest body,
                               String idempotencyKey) {
        requireAdmin(caller);
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "IDEMPOTENCY_KEY_REQUIRED",
                    "error.idempotency.required", "Idempotency-Key is required");
        }
        String channel = body.channel().toUpperCase(Locale.ROOT);
        if (!CHANNELS.contains(channel)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "CHANNEL_INVALID",
                    "error.delivery.channel", "Unsupported delivery channel");
        }
        if (!providers.isConfigured(channel)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "CHANNEL_UNAVAILABLE",
                    "error.delivery.channelUnavailable",
                    "This delivery channel is not configured");
        }
        // M5-05 §G.6: SMS is plan-gated - a channel the organisation's plan
        // does not include behaves exactly like an unconfigured one.
        if (channel.equals("SMS") && EntitlementService.SMS_BLOCK_FEATURE.equals(
                entitlements.smsBlockReason(organisationOf(caller.workshopId())))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "CHANNEL_UNAVAILABLE",
                    "error.delivery.channelUnavailable",
                    "This delivery channel is not configured");
        }
        // M5-06: the WhatsApp channel is plan-gated the same way (the cap is
        // checked on the worker, like SMS).
        if (channel.equals("WHATSAPP") && EntitlementService.WHATSAPP_BLOCK_FEATURE.equals(
                entitlements.whatsappBlockReason(organisationOf(caller.workshopId())))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "CHANNEL_UNAVAILABLE",
                    "error.delivery.channelUnavailable",
                    "This delivery channel is not configured");
        }
        String language = normalizeLanguage(body.language());
        if (language.isEmpty() || !isLiveLanguage(language)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "LANGUAGE_INVALID",
                    "error.delivery.language", "Unsupported report language");
        }
        JobRow job = jobs.findJob(caller.workshopId().toString(), jobId.toString())
                .orElseThrow(ApiException::notFound);
        if (!"PUBLISHED".equals(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "REPORT_NOT_READY",
                    "error.report.notReady", "The report is not ready");
        }
        ReportVersionRow version = jobs.latestReportVersion(job.id())
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "REPORT_NOT_READY",
                        "error.report.notReady", "The report is not ready"));
        LinkRow link = jobs.activeLink(job.id())
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "REPORT_NOT_READY",
                        "error.report.notReady", "The public report link is not active"));
        if (!job.consentGranted()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "CONSENT_REQUIRED",
                    "error.delivery.consent", "Delivery consent is required");
        }
        String recipient = channel.equals("EMAIL") ? job.customerEmail() : job.customerPhone();
        if (recipient == null || recipient.isBlank()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RECIPIENT_MISSING",
                    "error.delivery.recipientMissing", "The recorded customer recipient is missing");
        }
        if (isPhoneChannel(channel) && E164.normalize(recipient).isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RECIPIENT_INVALID",
                    "error.delivery.recipientInvalid",
                    "The recorded customer phone is not a valid international number");
        }
        if (!recipientPolicy.allowed(channel, recipient)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "RECIPIENT_NOT_ALLOWED",
                    "error.delivery.recipientNotAllowed",
                    "Real recipients are disabled; only configured test recipients are allowed");
        }
        byte[] idempotencyHash = hash(idempotencyKey);
        byte[] requestHash = hash(job.id() + "|" + channel + "|" + language);
        DeliveryRequestEntity existing = requests.findByWorkshopIdAndIdempotencyKeyHash(
                caller.workshopId(), idempotencyHash).orElse(null);
        if (existing != null) {
            if (!MessageDigest.isEqual(existing.getRequestHash(), requestHash)) {
                throw ApiException.conflict("IDEMPOTENCY_KEY_REUSED", "Idempotency key was reused");
            }
            return dto(existing);
        }
        if (requests.countByWorkshopIdAndRecipientHashAndCreatedAtAfter(
                caller.workshopId(), recipientPolicy.hash(recipient),
                LocalDateTime.now(ZoneOffset.UTC).minusHours(1)) >= rateLimitPerHour) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "DELIVERY_RATE_LIMITED",
                    "error.delivery.rateLimited", "Delivery rate limit exceeded");
        }
        DeliveryRequestEntity request = new DeliveryRequestEntity(
                caller.workshopId(), job.id(), version.id(), channel,
                recipientPolicy.masked(channel, recipient), recipientPolicy.hash(recipient),
                language, requestHash, idempotencyHash, "PUBLIC_LINK",
                caller.userId(), maxAttempts);
        request.setPublicShareLinkId(link.id());
        requests.save(request);
        audit(caller, request, "DELIVERY_REQUESTED", null);
        return dto(request);
    }

    @Transactional(readOnly = true)
    public List<DeliveryDto> forAdmin(CurrentUser caller, UUID jobId) {
        requireAdmin(caller);
        jobs.findJob(caller.workshopId().toString(), jobId.toString())
                .orElseThrow(ApiException::notFound);
        return requests.findByWorkshopIdAndJobIdOrderByCreatedAtDesc(
                        caller.workshopId(), jobId.toString()).stream().map(this::dto).toList();
    }

    /**
     * FIX.4/IMP-47: channel + allowlist readiness for the workshop UI.
     * Counts only — allowlist values and recipient addresses are never
     * exposed. With a jobId, also reports whether that job's recorded
     * recipients are currently allowed (boolean verdicts only).
     */
    @Transactional(readOnly = true)
    public DeliveryReadinessDto readiness(CurrentUser caller, UUID jobId) {
        requireAdmin(caller);
        Boolean emailRecipientAllowed = null;
        Boolean phoneRecipientAllowed = null;
        if (jobId != null) {
            JobRow job = jobs.findJob(caller.workshopId().toString(), jobId.toString())
                    .orElseThrow(ApiException::notFound);
            if (job.customerEmail() != null && !job.customerEmail().isBlank()) {
                emailRecipientAllowed = recipientPolicy.allowed("EMAIL", job.customerEmail());
            }
            if (job.customerPhone() != null && !job.customerPhone().isBlank()) {
                phoneRecipientAllowed = recipientPolicy.allowed("SMS", job.customerPhone());
            }
        }
        DeliveryReadinessDto.LastOutcomeDto lastOutcome = requests
                .findFirstByWorkshopIdOrderByCreatedAtDesc(caller.workshopId())
                .map(request -> new DeliveryReadinessDto.LastOutcomeDto(
                        request.getStatus(), request.getChannel(),
                        request.getCreatedAt() == null ? null
                                : com.truereport.shared.time.InstantTimes.formatUtc(request.getCreatedAt())))
                .orElse(null);
        return new DeliveryReadinessDto(
                providers.isConfigured("EMAIL"),
                providers.isConfigured("SMS"),
                providers.isConfigured("WHATSAPP"),
                recipientPolicy.isAllowlistEnforced(),
                recipientPolicy.emailAllowlistSize(),
                recipientPolicy.phoneAllowlistSize(),
                lastOutcome,
                emailRecipientAllowed,
                phoneRecipientAllowed);
    }

    @Transactional(readOnly = true)
    public List<DeliveryDto> forTechnician(CurrentUser caller, UUID jobId) {
        if (!caller.isTechnician() || caller.workshopId() == null) {
            throw ApiException.notFound();
        }
        JobRow job = jobs.findJob(caller.workshopId().toString(), jobId.toString())
                .orElseThrow(ApiException::notFound);
        String callerId = caller.userId().toString();
        if (!callerId.equals(job.assignedTechnicianId()) && !callerId.equals(job.createdBy())) {
            throw new ApiException(HttpStatus.CONFLICT, "JOB_REASSIGNED",
                    "error.job.reassigned", "The job was reassigned");
        }
        return requests.findByWorkshopIdAndJobIdOrderByCreatedAtDesc(
                        caller.workshopId(), jobId.toString()).stream().map(this::dto).toList();
    }

    @Transactional(readOnly = true)
    public List<DeliveryDto> forPlatform(CurrentUser caller) {
        if (!caller.isPlatformAdmin()) {
            throw ApiException.notFound();
        }
        return requests.findAll().stream()
                .sorted((left, right) -> right.getCreatedAt().compareTo(left.getCreatedAt()))
                .limit(100).map(this::dto).toList();
    }

    @Transactional
    public DeliveryDto retry(CurrentUser caller, UUID jobId, UUID requestId,
                             String idempotencyKey) {
        requireAdmin(caller);
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "IDEMPOTENCY_KEY_REQUIRED",
                    "error.idempotency.required", "Idempotency-Key is required");
        }
        jobs.findJob(caller.workshopId().toString(), jobId.toString())
                .orElseThrow(ApiException::notFound);
        DeliveryRequestEntity request = requests.findById(requestId)
                .filter(value -> value.getWorkshopId().equals(caller.workshopId())
                        && value.getJobId().equals(jobId.toString()))
                .orElseThrow(ApiException::notFound);
        byte[] retryHash = hash(idempotencyKey);
        if (request.isRetryKey(retryHash)) {
            return dto(request);
        }
        if (!FAILURE_STATUSES.contains(request.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "DELIVERY_NOT_RETRYABLE",
                    "error.delivery.notRetryable", "Only failed or dead-letter deliveries can be retried");
        }
        request.retryNow(retryHash, maxAttempts);
        requests.save(request);
        audit(caller, request, "DELIVERY_RETRIED", null);
        return dto(request);
    }

    @Transactional
    public void deliver(UUID requestId) {
        DeliveryRequestEntity request = requests.findForUpdate(requestId).orElse(null);
        if (request == null || !(request.getStatus().equals("QUEUED")
                || request.getStatus().equals("RETRY_PENDING"))) {
            return;
        }
        if (request.getNextAttemptAt() != null
                && request.getNextAttemptAt().isAfter(LocalDateTime.now(ZoneOffset.UTC))) return;
        JobRow job =
                jobs.lockJob(request.getWorkshopId().toString(), request.getJobId()).orElse(null);
        ReportVersionRow version = jobs.findReportVersion(request.getReportVersionId())
                .orElse(null);
        LinkRow link =
                request.getPublicShareLinkId() == null
                        ? null
                        : jobs.lockLink(request.getPublicShareLinkId()).orElse(null);
        if (job == null
                || version == null
                || link == null
                || !"ACTIVE".equals(link.status())
                || !Set.of("PUBLISHED", "CLOSED").contains(job.status())
                || !"APPROVED".equals(job.reviewStatus())
                || !"PUBLISHED".equals(job.publicationStatus())
                || !job.consentGranted()
                || !job.id().equals(version.jobId())
                || !job.id().equals(link.jobId())
                || !version.id().equals(link.reportVersionId())
                || !tokens.hash(version.snapshotJson()).equals(version.snapshotHash())) {
            fail(request, null, "REPORT_NOT_FOUND", "Report source is missing");
            return;
        }
        String recipient = request.getChannel().equals("EMAIL")
                ? job.customerEmail() : job.customerPhone();
        if (recipient == null || recipient.isBlank()) {
            fail(request, null, "RECIPIENT_MISSING", "The recorded customer recipient is missing");
            return;
        }
        if (isPhoneChannel(request.getChannel())) {
            if (E164.normalize(recipient).isEmpty()) {
                failPermanently(request, "RECIPIENT_INVALID",
                        "The recorded customer phone is not a valid international number");
                return;
            }
            // §G.6 (M5-05 SMS, M5-06 WhatsApp): plan feature off or the monthly
            // delivery allowance used up marks the delivery FAILED with the
            // reason; email delivery still works.
            String blockReason = request.getChannel().equals("SMS")
                    ? entitlements.smsBlockReason(organisationOf(request.getWorkshopId()))
                    : entitlements.whatsappBlockReason(organisationOf(request.getWorkshopId()));
            if (blockReason != null) {
                failPermanently(request, blockReason, request.getChannel()
                        + " is not available on the current plan or its monthly cap is reached");
                return;
            }
        }
        if (!recipientPolicy.allowed(request.getChannel(), recipient)) {
            fail(request, null, "RECIPIENT_NOT_ALLOWED", "Recipient is no longer allowed");
            return;
        }
        DeliveryProvider provider;
        try {
            provider = providers.forChannel(request.getChannel());
        } catch (RuntimeException exception) {
            fail(request, null, "PROVIDER_NOT_CONFIGURED", "No provider is configured");
            return;
        }
        DeliveryAttempt attempt = attempts.save(new DeliveryAttempt(
                request.getId(), request.getAttempts() + 1, provider.name()));
        boolean sent = false;
        try {
            DeliveryProvider.DeliveryMessage message = buildMessage(request, job, version, link);
            DeliveryProvider.DeliveryResult result = provider.send(message);
            if (!result.accepted()) {
                fail(request, attempt, result.errorCode(), result.errorMessage());
                return;
            }
            attempt.sent(result.providerMessageId());
            request.markSent(link.id(), message.pdf() != null);
            if (result.delivered()) {
                attempt.delivered();
                request.markDelivered();
            }
            attempts.save(attempt);
            requests.save(request);
            sent = true;
            audit(null, request, result.delivered() ? "DELIVERY_DELIVERED" : "DELIVERY_SENT", null);
        } catch (RuntimeException exception) {
            fail(request, attempt, "PROVIDER_FAILURE", exception.getMessage());
        }
        if (sent) {
            recordDeliveryMeter(request.getWorkshopId());
            // M5-04 outbox writer (same tx as the sent attempt): DELIVERY_SENT
            // reuses the delivery request id as the aggregate.
            UUID deliveryOrg = organisationOf(request.getWorkshopId());
            if (deliveryOrg != null) {
                outbox.publish("DELIVERY", request.getId().toString(),
                        WebhookEventType.DELIVERY_SENT, deliveryOrg,
                        Map.of("deliveryRequestId", request.getId().toString(),
                                "jobId", request.getJobId().toString(),
                                "channel", request.getChannel(),
                                "reportVersionId", request.getReportVersionId().toString()));
            }
        }
    }

    /**
     * M3-02: deliveries are a soft meter (§G.11) - the send is never blocked,
     * the counter joins this transaction and an over-limit send is flagged
     * once per period by the entitlement check.
     */
    private void recordDeliveryMeter(UUID workshopId) {
        UUID organisationId = organisationOf(workshopId);
        if (organisationId == null) {
            return;
        }
        usage.incrementDeliveries(organisationId);
        entitlements.checkSoftMeter(organisationId, EntitlementService.Meter.DELIVERIES);
    }

    /** The organisation a branch belongs to (never client-supplied). */
    private UUID organisationOf(UUID workshopId) {
        return workshopId == null ? null
                : workshops.findById(workshopId)
                        .map(com.truereport.tenancy.Workshop::getOrganisationId).orElse(null);
    }

    private DeliveryProvider.DeliveryMessage buildMessage(DeliveryRequestEntity request,
                                                          JobRow job,
                                                          ReportVersionRow version,
                                                          LinkRow link) {
        String language = request.getLanguage();
        String reportNumber = job.reference();
        String recipient = request.getChannel().equals("EMAIL")
                ? job.customerEmail() : job.customerPhone();
        BrandProfile brand = brands.forWorkshop(request.getWorkshopId());
        if (request.getChannel().equals("EMAIL")) {
            // A render failure or an oversized file must never block delivery:
            // the email falls back to the public link.
            byte[] pdf = pdfRenderer.render(link).orElse(null);
            boolean attach = pdf != null && pdf.length > 0 && pdf.length <= emailMaxAttachmentBytes;
            DeliveryMessages.Message message = attach
                    ? DeliveryMessages.forEmail(language, reportNumber, brand.name())
                    : DeliveryMessages.forLink(language, reportNumber, publicUrl(link),
                            brand.name());
            return new DeliveryProvider.DeliveryMessage("EMAIL", recipient, language,
                    message.subject(), message.body(), reportNumber,
                    attach ? pdf : null, attach ? "inspection-report.pdf" : null);
        }
        if (request.getChannel().equals("SMS")) {
            DeliveryMessages.Message message = DeliveryMessages.forSms(
                    language, reportNumber, publicUrl(link), brand.name());
            return new DeliveryProvider.DeliveryMessage("SMS", recipient, language,
                    message.subject(), message.body(), reportNumber, null, null);
        }
        if (request.getChannel().equals("WHATSAPP")) {
            // M5-06: the body is the approved template's single body parameter.
            DeliveryMessages.Message message = DeliveryMessages.forWhatsApp(
                    language, reportNumber, publicUrl(link), brand.name());
            return new DeliveryProvider.DeliveryMessage("WHATSAPP", recipient, language,
                    message.subject(), message.body(), reportNumber, null, null);
        }
        DeliveryMessages.Message message = DeliveryMessages.forLink(
                language, reportNumber, publicUrl(link), brand.name());
        return new DeliveryProvider.DeliveryMessage(request.getChannel(), recipient, language,
                message.subject(), message.body(), reportNumber, null, null);
    }

    private String publicUrl(LinkRow link) {
        String token = tokens.decrypt(link.tokenEncrypted());
        if (token == null || token.isBlank()) {
            throw new IllegalStateException("PUBLIC_LINK_TOKEN_UNAVAILABLE");
        }
        return publicBaseUrl + "/r/" + token;
    }

    private void fail(DeliveryRequestEntity request, DeliveryAttempt attempt,
                      String code, String message) {
        if (attempt != null) {
            attempt.failed(code, message);
            if (request.getAttempts() + 1 >= request.getMaxAttempts()) {
                attempt.deadLetter();
            } else {
                attempt.retryPending();
            }
            attempts.save(attempt);
        }
        request.markRetry(code, message, request.getMaxAttempts(), retryBaseSeconds);
        requests.save(request);
        if (request.getStatus().equals("DEAD_LETTER")) {
            meterRegistry.counter("truereport.delivery.dead_letter").increment();
        }
        audit(null, request, request.getStatus().equals("DEAD_LETTER")
                ? "DELIVERY_DEAD_LETTER" : "DELIVERY_FAILED", code);
    }

    /**
     * A failure retrying cannot fix (plan gate, unusable recipient): the
     * request ends FAILED - the workshop can retry explicitly after fixing
     * the cause (the retry endpoint accepts FAILED rows).
     */
    private void failPermanently(DeliveryRequestEntity request, String code, String message) {
        request.markFailed(code, message);
        requests.save(request);
        audit(null, request, "DELIVERY_FAILED", code);
    }

    private DeliveryDto dto(DeliveryRequestEntity request) {
        String linkState = "PENDING";
        if (request.getPublicShareLinkId() != null) {
            linkState = jobs.findLink(request.getPublicShareLinkId())
                    .map(LinkRow::status).orElse("MISSING");
        }
        List<DeliveryAttemptDto> history = attempts
                .findByDeliveryRequestIdOrderByAttemptNoAsc(request.getId()).stream()
                .map(attempt -> new DeliveryAttemptDto(attempt.getId(), attempt.getAttemptNo(),
                        attempt.getProvider(), attempt.getStatus(), attempt.getProviderMessageId(),
                        attempt.getErrorCode(), attempt.getErrorMessage(),
                        attempt.getSentAt() == null ? "" : com.truereport.shared.time.InstantTimes.formatUtc(attempt.getSentAt()),
                        attempt.getDeliveredAt() == null ? "" : com.truereport.shared.time.InstantTimes.formatUtc(attempt.getDeliveredAt())))
                .toList();
        return new DeliveryDto(request.getId(), request.getChannel(), request.getRecipientMasked(),
                request.getLanguage(), request.getStatus(), request.getAttempts(),
                request.getMaxAttempts(), request.isPdfAttached(), linkState,
                request.getLastErrorCode(), request.getLastErrorMessage(),
                request.getNextAttemptAt() == null ? "" : com.truereport.shared.time.InstantTimes.formatUtc(request.getNextAttemptAt()),
                request.getCreatedAt() == null ? "" : com.truereport.shared.time.InstantTimes.formatUtc(request.getCreatedAt()),
                request.getUpdatedAt() == null ? "" : com.truereport.shared.time.InstantTimes.formatUtc(request.getUpdatedAt()), history);
    }

    private String normalizeLanguage(String value) {
        return value == null ? "" : value.trim().toLowerCase(Locale.ROOT);
    }

    /** Phone-addressed channels share the E.164 recipient rules (M5-05/M5-06). */
    private static boolean isPhoneChannel(String channel) {
        return channel.equals("SMS") || channel.equals("WHATSAPP");
    }

    /**
     * Delivery accepts every language the Platform Admin registry has published
     * as LIVE. A live code without a delivery bundle is valid: the resource
     * bundle falls back to English per key.
     */
    private boolean isLiveLanguage(String code) {
        LanguageDto language = languages.find(code).orElse(null);
        return language != null && language.active() && "LIVE".equals(language.status());
    }

    private void requireAdmin(CurrentUser caller) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null) {
            throw ApiException.notFound();
        }
    }

    private void audit(CurrentUser caller, DeliveryRequestEntity request, String action,
                       String reasonCode) {
        auditService.recordActor(
                caller == null ? request.getRequestedBy() : caller.userId(),
                caller == null ? "WORKSHOP_ADMIN" : caller.role(),
                action, "DELIVERY", request.getId(),
                Map.of("channel", request.getChannel(), "status", request.getStatus()),
                reasonCode,
                caller == null ? null : caller.organisationId(),
                request.getWorkshopId());
    }

    private byte[] hash(String value) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8));
        } catch (Exception exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }
}
