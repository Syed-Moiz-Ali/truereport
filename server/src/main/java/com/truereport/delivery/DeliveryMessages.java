package com.truereport.delivery;

import com.truereport.tenancy.OrgBrandingService;

import java.text.MessageFormat;
import java.util.Locale;
import java.util.MissingResourceException;
import java.util.ResourceBundle;

/**
 * User-facing delivery (SMS/WhatsApp/email) text.
 *
 * <p>All wording lives in the English bundle ({@code i18n/delivery_en.properties})
 * with {@link MessageFormat} placeholders
 * ({@code {0}} = report number, {@code {1}} = public link). No literal user-facing
 * text may be added here; add a key to the bundle instead.
 */
public final class DeliveryMessages {

    private static final String BASE_NAME = "i18n.delivery";

    private DeliveryMessages() {
    }

    public static Message forLink(String language, String reportNumber, String url) {
        return forLink(language, reportNumber, url, OrgBrandingService.DEFAULT_BRAND_NAME);
    }

    /**
     * @param brandName organisation brand shown in the subject/body; the
     *                  sender address stays the platform relay (§E, Q85)
     */
    public static Message forLink(String language, String reportNumber, String url,
                                  String brandName) {
        String brand = brand(brandName);
        return new Message(
                format(value(language, "link.subject"), language, reportNumber, url, brand),
                format(value(language, "link.body"), language, reportNumber, url, brand));
    }

    /**
     * M5-05: the short SMS variant - no PDF, one line, the public link is the
     * only payload the customer needs on a phone.
     */
    public static Message forSms(String language, String reportNumber, String url,
                                 String brandName) {
        String brand = brand(brandName);
        return new Message(
                format(value(language, "sms.subject"), language, reportNumber, url, brand),
                format(value(language, "sms.body"), language, reportNumber, url, brand));
    }

    /**
     * M5-06: WhatsApp template parameter text. WhatsApp delivers approved
     * templates only, so this body becomes the single body parameter of the
     * configured template rather than free text.
     */
    public static Message forWhatsApp(String language, String reportNumber, String url,
                                      String brandName) {
        String brand = brand(brandName);
        return new Message(
                format(value(language, "whatsapp.subject"), language, reportNumber, url, brand),
                format(value(language, "whatsapp.body"), language, reportNumber, url, brand));
    }

    public static Message forEmail(String language, String reportNumber) {
        return forEmail(language, reportNumber, OrgBrandingService.DEFAULT_BRAND_NAME);
    }

    public static Message forEmail(String language, String reportNumber, String brandName) {
        String brand = brand(brandName);
        return new Message(
                format(value(language, "email.subject"), language, reportNumber, "", brand),
                format(value(language, "email.body"), language, reportNumber, "", brand));
    }

    private static String brand(String brandName) {
        return brandName == null || brandName.isBlank()
                ? OrgBrandingService.DEFAULT_BRAND_NAME : brandName.trim();
    }

    private static String format(String pattern, String language, Object... args) {
        return new MessageFormat(pattern, locale(language)).format(args);
    }

    private static String value(String language, String key) {
        ResourceBundle target = target(language);
        if (target.containsKey(key)) {
            return target.getString(key);
        }
        return english().getString(key);
    }

    private static ResourceBundle target(String language) {
        Locale locale = locale(language);
        if (Locale.ENGLISH.equals(locale)) {
            return english();
        }
        try {
            return ResourceBundle.getBundle(BASE_NAME, locale);
        } catch (MissingResourceException exception) {
            return english();
        }
    }

    private static ResourceBundle english() {
        return ResourceBundle.getBundle(BASE_NAME, Locale.ENGLISH);
    }

    private static Locale locale(String language) {
        if (language == null || language.isBlank()) {
            return Locale.ENGLISH;
        }
        return Locale.forLanguageTag(language.trim().toLowerCase(Locale.ROOT));
    }

    public record Message(String subject, String body) {
    }
}
