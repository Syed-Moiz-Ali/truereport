package com.truereport.delivery;

import jakarta.mail.Session;
import jakarta.mail.internet.MimeMessage;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.mail.MailSendException;
import org.springframework.mail.javamail.JavaMailSender;

import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Properties;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;

/**
 * FULLTEST F2.4 mutation kills (delivery entities/messages/registry/SMTP):
 * every assertion here pins an observable behaviour a survivor mutant
 * would break — delay arithmetic, truncation boundaries, token clearing,
 * localized message selection, provider resolution, SMTP assembly.
 */
class DeliveryEntityMutantsTest {

    private static DeliveryRequestEntity newRequest(int maxAttempts) {
        return new DeliveryRequestEntity(
                UUID.randomUUID(), "job-1", "ver-1", "EMAIL", "a***@example.test",
                new byte[32], "en", new byte[32], new byte[32], "PUBLIC_LINK",
                UUID.randomUUID(), maxAttempts);
    }

    @Test
    void attemptLifecycleAndFailureNormalization() {
        UUID requestId = UUID.randomUUID();
        DeliveryAttempt attempt = new DeliveryAttempt(requestId, 3, "fake");
        assertEquals(requestId, attempt.getDeliveryRequestId());
        assertEquals(3, attempt.getAttemptNo());
        assertEquals("fake", attempt.getProvider());
        assertEquals("QUEUED", attempt.getStatus());
        assertNull(attempt.getProviderMessageId());
        assertNull(attempt.getErrorCode());
        assertNull(attempt.getErrorMessage());
        assertNull(attempt.getSentAt());
        assertNull(attempt.getDeliveredAt());

        attempt.sent("fake-123");
        assertEquals("SENT", attempt.getStatus());
        assertEquals("fake-123", attempt.getProviderMessageId());
        assertNotNull(attempt.getSentAt());

        attempt.delivered();
        assertEquals("DELIVERED", attempt.getStatus());
        assertNotNull(attempt.getDeliveredAt());

        DeliveryAttempt failed = new DeliveryAttempt(requestId, 1, "fake");
        failed.failed(null, null);
        assertEquals("FAILED", failed.getStatus());
        assertEquals("PROVIDER_FAILED", failed.getErrorCode(), "null code defaults");
        assertNull(failed.getErrorMessage(), "null message stays null");

        failed.failed("X", "   ");
        assertEquals("X", failed.getErrorCode());
        assertNull(failed.getErrorMessage(), "blank message becomes null");

        failed.failed("X", "line1\r\nline2\tend ");
        assertEquals("line1 line2 end", failed.getErrorMessage());

        failed.failed("X", "y".repeat(600));
        assertEquals(500, failed.getErrorMessage().length(), "message truncated at 500");

        failed.retryPending();
        assertEquals("RETRY_PENDING", failed.getStatus());
        failed.deadLetter();
        assertEquals("DEAD_LETTER", failed.getStatus());
    }

    @Test
    void requestEntityRetryArithmeticAndBudget() {
        DeliveryRequestEntity request = newRequest(10);
        assertEquals("QUEUED", request.getStatus());
        assertEquals("en", request.getLanguage());
        assertNotNull(request.getRequestedBy());
        assertEquals(false, request.isPdfAttached());
        assertNotNull(request.getNextAttemptAt());
        assertTrue(request.getNextAttemptAt().isBefore(LocalDateTime.now(ZoneOffset.UTC).plusSeconds(1)));

        LocalDateTime before = LocalDateTime.now(ZoneOffset.UTC);
        request.markRetry("E1", "boom", 10, 10);
        LocalDateTime after = LocalDateTime.now(ZoneOffset.UTC);
        assertEquals(1, request.getAttempts());
        assertEquals("RETRY_PENDING", request.getStatus());
        assertTrue(!request.getNextAttemptAt().isBefore(before.plusSeconds(9))
                && !request.getNextAttemptAt().isAfter(after.plusSeconds(11)),
                "first retry waits base*1 seconds: " + request.getNextAttemptAt());

        request.markRetry("E2", "boom", 10, 10);
        assertEquals(2, request.getAttempts());
        LocalDateTime before3 = LocalDateTime.now(ZoneOffset.UTC);
        request.markRetry("E3", "boom", 10, 10);
        LocalDateTime after3 = LocalDateTime.now(ZoneOffset.UTC);
        assertTrue(!request.getNextAttemptAt().isBefore(before3.plusSeconds(39))
                        && !request.getNextAttemptAt().isAfter(after3.plusSeconds(41)),
                "third retry waits base*4 seconds (exponential): " + request.getNextAttemptAt());

        DeliveryRequestEntity capped = newRequest(2);
        capped.markRetry("E", "m", 2, 10);
        assertEquals("RETRY_PENDING", capped.getStatus());
        capped.markRetry("E", "m", 2, 10);
        assertEquals("DEAD_LETTER", capped.getStatus());
        assertNull(capped.getNextAttemptAt());
    }

    @Test
    void requestEntityRedactionAndRetryNow() {
        DeliveryRequestEntity request = newRequest(5);
        request.markRetry("C".repeat(100), "m".repeat(600), 5, 1);
        assertEquals(80, request.getLastErrorCode().length());
        assertEquals(500, request.getLastErrorMessage().length());

        request.markRetry("E", "a\r\nb\tc", 5, 1);
        assertEquals("a b c", request.getLastErrorMessage());

        DeliveryRequestEntity retried = newRequest(2);
        retried.markRetry("E", "m", 2, 1);
        byte[] key = new byte[]{1, 2, 3};
        assertFalse(retried.isRetryKey(key), "no key stored yet");
        retried.retryNow(key, 3);
        assertEquals("QUEUED", retried.getStatus());
        assertEquals(1 + 3, retried.getMaxAttempts(), "budget is attempts + granted budget");
        assertTrue(retried.getNextAttemptAt().isBefore(LocalDateTime.now(ZoneOffset.UTC)));
        assertTrue(retried.isRetryKey(new byte[]{1, 2, 3}));
        assertFalse(retried.isRetryKey(new byte[]{1, 2, 4}));
        assertFalse(retried.isRetryKey(null));

        assertEquals("FAILED", retriedRetryStateAfterFail());
    }

    private String retriedRetryStateAfterFail() {
        DeliveryRequestEntity r = newRequest(3);
        r.markFailed();
        return r.getStatus();
    }

    @Test
    void requestEntitySentAndDeliveredTransitions() {
        DeliveryRequestEntity request = newRequest(3);
        request.markSent("link-1", true);
        assertEquals("SENT", request.getStatus());
        assertEquals(true, request.isPdfAttached());
        assertEquals(1, request.getAttempts());
        assertEquals("link-1", request.getPublicShareLinkId());
        request.markDelivered();
        assertEquals("DELIVERED", request.getStatus());

        DeliveryRequestEntity noPdf = newRequest(3);
        noPdf.markSent("link-2", false);
        assertEquals(false, noPdf.isPdfAttached());
    }

    @Test
    void fakeProviderNameClearAndFailureArming() {
        FakeDeliveryProvider fake = new FakeDeliveryProvider();
        assertEquals("fake", fake.name());

        DeliveryProvider.DeliveryMessage message = new DeliveryProvider.DeliveryMessage(
                "EMAIL", "a@b.test", "en", "Subject", "Body", "RPT-1", null, null);
        assertTrue(fake.send(message).accepted());
        assertEquals(1, fake.messages().size());

        fake.failNext(1);
        assertFalse(fake.send(message).accepted());
        assertTrue(fake.send(message).accepted(), "armed failure consumed once");

        fake.clear();
        assertTrue(fake.messages().isEmpty(), "clear empties recorded messages");
        assertTrue(fake.send(message).accepted(), "clear resets armed failures");
    }

    @Test
    void registryResolvesChannelsByConfiguredProviderName() {
        DeliveryProvider fake = providerNamed("fake");
        DeliveryProviderRegistry registry = new DeliveryProviderRegistry(List.of(fake), "fake");
        assertTrue(registry.isConfigured("EMAIL"));
        assertTrue(registry.isConfigured(" email "));
        assertFalse(registry.isConfigured("SMS"));
        assertFalse(registry.isConfigured(null));
        assertFalse(registry.isConfigured(" "));
        assertEquals(List.of("EMAIL"), registry.availableChannels());
        assertEquals("fake", registry.forChannel("EMAIL").name());
        IllegalStateException missing = assertThrows(IllegalStateException.class,
                () -> registry.forChannel("SMS"));
        assertTrue(missing.getMessage().contains("SMS"), missing.getMessage());

        DeliveryProviderRegistry blankEmail = new DeliveryProviderRegistry(List.of(fake), " ");
        assertFalse(blankEmail.isConfigured("EMAIL"), "blank email provider name disables EMAIL");

        DeliveryProvider sms = providerNamed("sms");
        DeliveryProviderRegistry withSms = new DeliveryProviderRegistry(List.of(fake, sms), "fake");
        assertTrue(withSms.isConfigured("SMS"));
        assertTrue(withSms.isConfigured(" sms "), "channel names normalize case/space");
        assertEquals(List.of("EMAIL", "SMS"), withSms.availableChannels());
    }

    private static DeliveryProvider providerNamed(String name) {
        DeliveryProvider provider = Mockito.mock(DeliveryProvider.class);
        Mockito.when(provider.name()).thenReturn(name);
        return provider;
    }

    @Test
    void deliveryMessagesLocalizeAndFallBackToEnglish() {
        DeliveryMessages.Message link = DeliveryMessages.forLink("en", "RPT-9", "https://x/r/tok");
        assertEquals("TrueReport: vehicle inspection report ready", link.subject());
        assertTrue(link.body().contains("https://x/r/tok"), link.body());
        assertTrue(link.body().contains("RPT-9"), link.body());
        assertTrue(link.body().contains("from TrueReport"), link.body());

        DeliveryMessages.Message email = DeliveryMessages.forEmail("en", "RPT-9");
        assertTrue(email.body().contains("RPT-9"), email.body());

        DeliveryMessages.Message branded = DeliveryMessages.forLink("en", "RPT-9",
                "https://x/r/tok", "Acme Inspections");
        assertEquals("Acme Inspections: vehicle inspection report ready", branded.subject());
        assertTrue(branded.body().contains("from Acme Inspections"), branded.body());
        assertEquals("TrueReport: vehicle inspection report ready",
                DeliveryMessages.forLink("en", "RPT-9", "u", "  ").subject(),
                "blank brand falls back to the platform name");
        assertEquals("Acme Inspections: vehicle inspection report ready",
                DeliveryMessages.forEmail("en", "RPT-9", "Acme Inspections").subject());

        DeliveryMessages.Message unknown = DeliveryMessages.forLink("xx", "RPT-9", "https://x/r/tok");
        assertEquals(link.subject(), unknown.subject(), "unknown language falls back to English");
        assertEquals(link.body(), unknown.body());

        assertEquals(link.subject(), DeliveryMessages.forLink(null, "RPT-9", "u").subject());
        assertEquals(link.subject(), DeliveryMessages.forLink("  ", "RPT-9", "u").subject());
        assertEquals(link.subject(), DeliveryMessages.forLink("EN", "RPT-9", "u").subject());

        DeliveryMessages.Message spanish = DeliveryMessages.forLink("es", "RPT-9", "https://x/r/tok");
        assertTrue(spanish.body().contains("RPT-9"), spanish.body());
        assertTrue(spanish.body().contains("https://x/r/tok"), spanish.body());
    }

    @Test
    void smtpProviderAssemblesMessageAndReportsFailures() {
        JavaMailSender sender = Mockito.mock(JavaMailSender.class);
        Session session = Session.getInstance(new Properties());
        Mockito.when(sender.createMimeMessage()).thenAnswer(inv -> new MimeMessage(session));

        SmtpEmailProvider smtp = new SmtpEmailProvider(sender, "reports@truereport.local");
        assertEquals("smtp", smtp.name());

        byte[] pdf = "%PDF-fake".getBytes(StandardCharsets.UTF_8);
        DeliveryProvider.DeliveryMessage withPdf = new DeliveryProvider.DeliveryMessage(
                "EMAIL", "cust@example.test", "en", "Your report", "Body text", "RPT-1",
                pdf, "inspection-report.pdf");
        DeliveryProvider.DeliveryResult sent = smtp.send(withPdf);
        assertTrue(sent.accepted());

        org.mockito.ArgumentCaptor<MimeMessage> captor =
                org.mockito.ArgumentCaptor.forClass(MimeMessage.class);
        Mockito.verify(sender).send(captor.capture());
        MimeMessage mime = captor.getValue();
        try {
            assertEquals("Your report", mime.getSubject());
            assertEquals("cust@example.test", mime.getRecipients(jakarta.mail.Message.RecipientType.TO)[0].toString());
            assertTrue(mime.getFrom()[0].toString().contains("reports@truereport.local"));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }

        Mockito.doThrow(new MailSendException("boom")).when(sender).send(any(MimeMessage.class));
        DeliveryProvider.DeliveryResult failed = smtp.send(withPdf);
        assertFalse(failed.accepted());
        assertEquals("SMTP_FAILED", failed.errorCode());
    }
}
