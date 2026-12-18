package com.truereport.shared.error;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.RejectedExecutionException;

/**
 * M6-08: minimal Sentry-compatible envelope sender (no SDK). Speaks the
 * documented envelope protocol over plain HTTP, so it works with hosted Sentry
 * and with self-hosted GlitchTip alike (Q91 stays a deployment choice, not a
 * code dependency). Delivery is fire-and-forget on one daemon thread with a
 * bounded queue: a slow or dead error-tracking backend never blocks a request
 * and drops events instead of growing memory.
 */
public class SentryEnvelopeSender implements AutoCloseable {

    private static final Logger log = LoggerFactory.getLogger(SentryEnvelopeSender.class);
    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(5);
    private static final Duration REQUEST_TIMEOUT = Duration.ofSeconds(10);
    private static final int QUEUE_CAPACITY = 64;
    private static final String CLIENT = "truereport/1.0";

    private final Dsn dsn;
    private final ObjectMapper objectMapper;
    private final String environment;
    private final String release;
    private final Clock clock;
    private final HttpClient httpClient;
    private final ExecutorService executor;

    public SentryEnvelopeSender(String rawDsn, ObjectMapper objectMapper,
                                String environment, String release) {
        this(rawDsn, objectMapper, environment, release, Clock.systemUTC());
    }

    SentryEnvelopeSender(String rawDsn, ObjectMapper objectMapper, String environment,
                         String release, Clock clock) {
        this.dsn = parse(rawDsn);
        this.objectMapper = objectMapper;
        this.environment = environment;
        this.release = release;
        this.clock = clock;
        this.httpClient = HttpClient.newBuilder().connectTimeout(CONNECT_TIMEOUT).build();
        this.executor = new ThreadPoolExecutor(1, 1, 0L, TimeUnit.MILLISECONDS,
                new ArrayBlockingQueue<>(QUEUE_CAPACITY), runnable -> {
                    Thread thread = new Thread(runnable, "error-tracking-sender");
                    thread.setDaemon(true);
                    return thread;
                }, new ThreadPoolExecutor.DiscardPolicy());
    }

    /** Parsed DSN; the public key is not a secret but is never logged. */
    record Dsn(URI endpoint, String publicKey, String projectId) {
    }

    /**
     * {@code https://public_key@host[:port][/prefix]/project_id} → the envelope
     * endpoint {@code scheme://host[:port][/prefix]/api/project_id/envelope/}.
     *
     * @return {@code null} for a blank DSN (error tracking stays local-only)
     */
    static Dsn parse(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        URI uri;
        try {
            uri = URI.create(raw.trim());
        } catch (IllegalArgumentException exception) {
            throw new IllegalArgumentException("SENTRY_DSN is not a valid URI");
        }
        String scheme = uri.getScheme();
        if (scheme == null || !(scheme.equalsIgnoreCase("http") || scheme.equalsIgnoreCase("https"))
                || uri.getHost() == null || uri.getUserInfo() == null || uri.getUserInfo().isBlank()) {
            throw new IllegalArgumentException(
                    "SENTRY_DSN must look like https://public_key@host/project_id");
        }
        String path = uri.getPath() == null ? "" : uri.getPath().replaceAll("/+$", "");
        int slash = path.lastIndexOf('/');
        String projectId = slash < 0 ? "" : path.substring(slash + 1);
        if (projectId.isBlank()) {
            throw new IllegalArgumentException("SENTRY_DSN is missing the project id");
        }
        String prefix = slash <= 0 ? "" : path.substring(0, slash);
        String hostPort = uri.getPort() < 0 ? uri.getHost() : uri.getHost() + ":" + uri.getPort();
        URI endpoint = URI.create(scheme + "://" + hostPort + prefix + "/api/" + projectId + "/envelope/");
        return new Dsn(endpoint, uri.getUserInfo(), projectId);
    }

    /** Queues one event; drops it when the queue is full or the sender is closed. */
    public void send(Throwable error, ErrorTrackingService.ErrorContext context) {
        String envelope = buildEnvelope(error, context);
        try {
            executor.execute(() -> post(envelope));
        } catch (RejectedExecutionException ignored) {
            // Bounded queue: losing an error event beats blocking the request.
        }
    }

    String buildEnvelope(Throwable error, ErrorTrackingService.ErrorContext context) {
        String eventId = UUID.randomUUID().toString().replace("-", "");
        Instant now = Instant.now(clock);

        ObjectNode event = objectMapper.createObjectNode();
        event.put("event_id", eventId);
        event.put("timestamp", now.getEpochSecond());
        event.put("platform", "java");
        event.put("level", "error");
        event.put("logger", "com.truereport.shared.error");
        if (environment != null && !environment.isBlank()) {
            event.put("environment", environment);
        }
        if (release != null && !release.isBlank()) {
            event.put("release", release);
        }
        event.put("transaction", context.path());
        ObjectNode tags = event.putObject("tags");
        tags.put("code", context.code());
        tags.put("path", context.path());
        tags.put("status", Integer.toString(context.status()));
        if (context.userId() != null) {
            event.putObject("user").put("id", context.userId());
        }
        event.putObject("exception").putArray("values").addObject()
                .put("type", error.getClass().getName())
                .put("value", PiiSanitizer.sanitize(error.getMessage()));
        ObjectNode extra = event.putObject("extra");
        if (context.requestId() != null) {
            extra.put("requestId", context.requestId());
        }

        ObjectNode header = objectMapper.createObjectNode();
        header.put("event_id", eventId);
        header.put("sent_at", now.toString());
        ObjectNode item = objectMapper.createObjectNode();
        item.put("type", "event");
        item.put("content_type", "application/json");
        return header + "\n" + item + "\n" + event + "\n";
    }

    private void post(String envelope) {
        try {
            HttpRequest request = HttpRequest.newBuilder(dsn.endpoint())
                    .timeout(REQUEST_TIMEOUT)
                    .header("Content-Type", "application/x-sentry-envelope")
                    .header("X-Sentry-Auth", "Sentry sentry_version=7, sentry_key="
                            + dsn.publicKey() + ", sentry_client=" + CLIENT)
                    .POST(HttpRequest.BodyPublishers.ofString(envelope))
                    .build();
            HttpResponse<Void> response =
                    httpClient.send(request, HttpResponse.BodyHandlers.discarding());
            if (response.statusCode() >= 300) {
                log.warn("Error-tracking delivery was rejected with HTTP {}", response.statusCode());
            }
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
        } catch (Exception exception) {
            // Never log the DSN, the payload or the cause's message: retry is
            // not attempted and the local error log already has the event.
            log.warn("Error-tracking delivery failed: {}", exception.getClass().getSimpleName());
        }
    }

    @Override
    public void close() {
        executor.shutdownNow();
    }
}
