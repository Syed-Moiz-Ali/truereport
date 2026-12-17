package com.truereport.delivery.sms;

import org.springframework.context.annotation.Condition;
import org.springframework.context.annotation.ConditionContext;
import org.springframework.core.type.AnnotatedTypeMetadata;

import java.util.Locale;

/**
 * M5-05: matches when an SMS transport is actually available - the HTTP
 * gateway is selected, or the logging no-op is selected outside production
 * (it is {@code @Profile("!prod")}). Keeping this in one condition means the
 * {@code sms} delivery provider is registered exactly when a transport bean
 * exists, so the registry never advertises a channel that cannot send.
 */
public class SmsProviderConfiguredCondition implements Condition {

    static final String PROPERTY = "truereport.sms.provider";

    @Override
    public boolean matches(ConditionContext context, AnnotatedTypeMetadata metadata) {
        String provider = context.getEnvironment().getProperty(PROPERTY, "").trim()
                .toLowerCase(Locale.ROOT);
        if (provider.equals("http")) {
            return true;
        }
        boolean prod = false;
        for (String profile : context.getEnvironment().getActiveProfiles()) {
            prod |= profile.equalsIgnoreCase("prod");
        }
        return provider.equals("logging") && !prod;
    }
}
