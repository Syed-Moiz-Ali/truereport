package com.truereport.push;

import org.springframework.context.annotation.Condition;
import org.springframework.context.annotation.ConditionContext;
import org.springframework.core.type.AnnotatedTypeMetadata;

import java.util.Locale;

/**
 * M5-07: matches when a push transport is actually available - the HTTP
 * gateway is selected, or the logging no-op is selected outside production
 * (it is {@code @Profile("!prod")}). Keeping this in one condition means the
 * push sender is registered exactly when a transport bean exists, so a
 * deployment never advertises push it cannot send.
 */
public class PushProviderConfiguredCondition implements Condition {

    static final String PROPERTY = "truereport.push.provider";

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
