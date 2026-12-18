package com.truereport.identity;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * M7-02: disposable / throwaway email domain blocklist (M7-go-to-market §E).
 *
 * <p>The list is data, not code: the bundled
 * {@code signup/disposable-domains.txt} is the default and the founder can
 * point at a maintained file with {@code SIGNUP_DISPOSABLE_DOMAINS_PATH}
 * (restart to reload). One domain per line, lowercase, {@code #} comments and
 * blank lines ignored. Matching is case-insensitive and covers subdomains: a
 * listed {@code mailinator.com} also blocks {@code inbox.mailinator.com}
 * because every parent suffix of the email domain is checked.
 *
 * <p>A configured-but-unreadable list fails startup loudly - silently
 * disabling the blocklist would be the dangerous default.
 */
@Component
public class DisposableEmailDomains {

    static final String DEFAULT_LOCATION = "signup/disposable-domains.txt";

    private final Set<String> domains;

    public DisposableEmailDomains(
            @Value("${truereport.signup.disposable-domains-path:}") String overridePath) {
        this.domains = Set.copyOf(load(overridePath));
    }

    /** True when the email's domain, or any parent domain, is on the list. */
    public boolean isDisposable(String email) {
        String normalized = User.normalizeEmail(email);
        if (normalized == null) {
            return false;
        }
        int at = normalized.lastIndexOf('@');
        if (at < 0 || at == normalized.length() - 1) {
            return false;
        }
        String candidate = normalized.substring(at + 1);
        while (true) {
            if (domains.contains(candidate)) {
                return true;
            }
            int dot = candidate.indexOf('.');
            if (dot < 0) {
                return false;
            }
            candidate = candidate.substring(dot + 1);
        }
    }

    private static Set<String> load(String overridePath) {
        List<String> lines;
        if (overridePath != null && !overridePath.isBlank()) {
            Path path = Path.of(overridePath.trim());
            try {
                lines = Files.readAllLines(path, StandardCharsets.UTF_8);
            } catch (IOException exception) {
                throw new IllegalStateException(
                        "Cannot read the configured disposable-domain list", exception);
            }
        } else {
            ClassPathResource resource = new ClassPathResource(DEFAULT_LOCATION);
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(resource.getInputStream(), StandardCharsets.UTF_8))) {
                lines = reader.lines().toList();
            } catch (IOException exception) {
                throw new IllegalStateException(
                        "Cannot read the bundled disposable-domain list", exception);
            }
        }
        Set<String> parsed = new HashSet<>();
        for (String line : lines) {
            String value = line.trim().toLowerCase(Locale.ROOT);
            if (!value.isEmpty() && !value.startsWith("#")) {
                parsed.add(value);
            }
        }
        return parsed;
    }
}
