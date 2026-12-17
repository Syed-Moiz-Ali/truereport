package com.truereport.shared.mail;

import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.MailException;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Service;

/**
 * M3-05: minimal plain-text SMTP sender for platform notices (spec M3-billing
 * §E {@code shared/mail/MailService}). Wraps the existing Spring
 * {@link JavaMailSender} configuration (SMTP host/port/credentials are env
 * driven, {@code application.yml} {@code spring.mail}) and reports failure as
 * {@code false} so callers can retry on the next tick instead of losing the
 * notice.
 *
 * <p>Recipient, subject and body are never logged - only the exception type -
 * mirroring {@code PasswordResetService}. Report delivery keeps its own
 * provider stack ({@code delivery/SmtpEmailProvider}) because it attaches
 * PDFs and honours the delivery allow-list; this service is for short
 * platform-to-customer notices.
 */
@Service
public class MailService {

    private static final Logger LOG = LoggerFactory.getLogger(MailService.class);

    private final JavaMailSender sender;
    private final String fromAddress;

    public MailService(JavaMailSender sender,
                       @Value("${truereport.delivery.from-address:reports@truereport.local}")
                       String fromAddress) {
        this.sender = sender;
        this.fromAddress = fromAddress;
    }

    /** Sends one plain-text message; false on transport/template failure. */
    public boolean send(String to, String subject, String body) {
        if (to == null || to.isBlank()) {
            return false;
        }
        try {
            MimeMessage mime = sender.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(mime, false, "UTF-8");
            helper.setFrom(fromAddress);
            helper.setTo(to);
            helper.setSubject(subject);
            helper.setText(body, false);
            sender.send(mime);
            return true;
        } catch (MailException | MessagingException exception) {
            LOG.warn("Mail delivery failed: {}", exception.getClass().getSimpleName());
            return false;
        }
    }
}
