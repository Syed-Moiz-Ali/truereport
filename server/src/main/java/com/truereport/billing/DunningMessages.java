package com.truereport.billing;

import java.text.MessageFormat;
import java.time.LocalDateTime;
import java.util.Locale;
import java.util.ResourceBundle;

/**
 * M3-05: user-facing dunning email text (spec M3-billing §H, card M3-05
 * "Email only (no push)"). All wording lives in the English bundle
 * ({@code i18n/dunning_en.properties}); only English ships for now and the
 * other locales are a translation follow-up, exactly like the reset/delivery
 * bundles. {@link MessageFormat} placeholders: {@code {0}} invoice number,
 * {@code {1}} amount due, {@code {2}} due date, {@code {3}} days overdue.
 */
public final class DunningMessages {

    private static final String BASE_NAME = "i18n.dunning";

    private DunningMessages() {
    }

    public static Message reminder(int offsetDays, String invoiceNumber, long totalMinor,
                                   LocalDateTime dueAt) {
        ResourceBundle bundle = ResourceBundle.getBundle(BASE_NAME, Locale.ENGLISH);
        String subject = new MessageFormat(bundle.getString("reminder.subject"),
                Locale.ENGLISH).format(new Object[]{invoiceNumber});
        String body = new MessageFormat(bundle.getString("reminder.body"), Locale.ENGLISH)
                .format(new Object[]{invoiceNumber, Money.format(totalMinor),
                        dueAt.toLocalDate().toString(), offsetDays});
        return new Message(subject, body);
    }

    public record Message(String subject, String body) {
    }
}
