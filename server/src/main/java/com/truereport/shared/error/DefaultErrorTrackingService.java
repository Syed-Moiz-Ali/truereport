package com.truereport.shared.error;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.util.concurrent.ThreadLocalRandom;

/**
 * M6-08 default error sink: always writes one structured error line
 * (correlation id, caller id, bounded path, code) and forwards to the optional
 * Sentry-compatible sender, sampled and best-effort. Never logs an email,
 * token or password: only the fields {@link ErrorTrackingService.ErrorContext}
 * allows plus a sanitized exception message.
 */
public class DefaultErrorTrackingService implements ErrorTrackingService, AutoCloseable {

    private static final Logger log = LoggerFactory.getLogger(DefaultErrorTrackingService.class);

    private final SentryEnvelopeSender sender;
    private final double sampleRate;

    public DefaultErrorTrackingService(SentryEnvelopeSender sender) {
        this(sender, 1.0);
    }

    public DefaultErrorTrackingService(SentryEnvelopeSender sender, double sampleRate) {
        this.sender = sender;
        this.sampleRate = sampleRate < 0 ? 0 : Math.min(sampleRate, 1.0);
    }

    @Override
    public void capture(Throwable error, ErrorContext context) {
        log.error("error tracked code={} status={} path={} requestId={} userId={} type={}",
                context.code(), context.status(), context.path(), context.requestId(),
                context.userId(), error.getClass().getName(), PiiSanitizer.sanitize(error));
        if (sender == null || !sampled()) {
            return;
        }
        sender.send(error, context);
    }

    private boolean sampled() {
        return sampleRate >= 1.0
                || (sampleRate > 0 && ThreadLocalRandom.current().nextDouble() < sampleRate);
    }

    /** Package-private for tests: whether a remote sink is wired. */
    boolean remoteSinkEnabled() {
        return sender != null;
    }

    /** Spring infers this as the bean destroy method: stops the sender thread. */
    @Override
    public void close() {
        if (sender != null) {
            sender.close();
        }
    }
}
