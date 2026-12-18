package com.truereport.shared.error;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.web.RequestIdFilter;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

/**
 * M6-08: the default error sink logs one structured line with correlation id,
 * caller id, bounded path and code (PII masked, stack trace kept), forwards to
 * the remote sink only when sampled, and the DSN-less configuration stays
 * local-only.
 */
class DefaultErrorTrackingServiceTest {

    private static final ErrorTrackingService.ErrorContext CONTEXT =
            new ErrorTrackingService.ErrorContext("INTERNAL_ERROR", 500,
                    "/api/v1/workshop/jobs/{id}", "rid-1", "uid-1");

    @Test
    void logsOneStructuredLineWithCorrelationPathCodeAndMaskedPii() {
        Logger logger = (Logger) LoggerFactory.getLogger(DefaultErrorTrackingService.class);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        logger.addAppender(appender);
        MDC.put(RequestIdFilter.MDC_KEY, "rid-1");
        try {
            new DefaultErrorTrackingService(null).capture(
                    new IllegalStateException("failed for user@example.com token=abc123"), CONTEXT);
        } finally {
            logger.detachAppender(appender);
            MDC.clear();
        }

        assertEquals(1, appender.list.size());
        ILoggingEvent event = appender.list.get(0);
        assertEquals(Level.ERROR, event.getLevel());
        String message = event.getFormattedMessage();
        assertTrue(message.contains("code=INTERNAL_ERROR"), message);
        assertTrue(message.contains("status=500"), message);
        assertTrue(message.contains("path=/api/v1/workshop/jobs/{id}"), message);
        assertTrue(message.contains("requestId=rid-1"), message);
        assertTrue(message.contains("userId=uid-1"), message);
        assertTrue(message.contains("type=java.lang.IllegalStateException"), message);
        assertFalse(message.contains("user@example.com"), message);
        // The stack trace is kept, but its messages are masked copies.
        assertTrue(event.getThrowableProxy().getClassName().contains("RuntimeException"));
        assertFalse(event.getThrowableProxy().getMessage().contains("user@example.com"));
        assertFalse(event.getThrowableProxy().getMessage().contains("abc123"));
    }

    @Test
    void forwardsToRemoteSinkOnlyWhenSampled() {
        SentryEnvelopeSender sender = mock(SentryEnvelopeSender.class);
        Throwable error = new IllegalStateException("boom");

        new DefaultErrorTrackingService(sender, 0.0).capture(error, CONTEXT);
        verifyNoInteractions(sender);

        new DefaultErrorTrackingService(sender, 1.0).capture(error, CONTEXT);
        verify(sender).send(error, CONTEXT);
    }

    @Test
    void blankDsnKeepsTheLocalSinkOnly() {
        ErrorTrackingProperties properties = new ErrorTrackingProperties("", 1.0, "", "");
        ErrorTrackingService service = new ErrorTrackingConfig()
                .errorTrackingService(properties, new ObjectMapper());

        DefaultErrorTrackingService local = assertInstanceOf(DefaultErrorTrackingService.class, service);
        assertFalse(local.remoteSinkEnabled());
    }

    @Test
    void configuredDsnWiresTheRemoteSink() {
        ErrorTrackingProperties properties = new ErrorTrackingProperties(
                "http://key@127.0.0.1:9999/7", 0.5, "staging", "1.0");
        ErrorTrackingService service = new ErrorTrackingConfig()
                .errorTrackingService(properties, new ObjectMapper());

        DefaultErrorTrackingService wired = assertInstanceOf(DefaultErrorTrackingService.class, service);
        assertTrue(wired.remoteSinkEnabled());
    }

    @Test
    void invalidSampleRateIsRefused() {
        for (double rate : new double[]{-0.1, 1.1}) {
            boolean rejected = false;
            try {
                new ErrorTrackingProperties("", rate, "", "");
            } catch (IllegalArgumentException expected) {
                rejected = true;
            }
            assertTrue(rejected, "sample rate " + rate + " must be rejected");
        }
    }
}
