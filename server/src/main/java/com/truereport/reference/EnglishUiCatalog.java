package com.truereport.reference;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.io.InputStream;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Read-only view of the shipped English interface catalogs.
 *
 * <p>L5-01 removed the UI-message manifest/bundle pipeline, the language
 * registry lifecycle and the translation-desk interface-text scope. The
 * English JSON catalogs stay in the server resources only as the reference
 * taxonomy's label source: option values store a {@code label_key} and the
 * reference console needs the English copy to validate and resolve it.
 * Nothing serves these files to clients any more.</p>
 */
@Component
public class EnglishUiCatalog {

    private static final List<String> NAMESPACES =
            List.of("common", "workshop_admin", "technician", "platform_admin");

    private final ObjectMapper objectMapper;
    private final Map<String, Map<String, String>> cache = new ConcurrentHashMap<>();

    public EnglishUiCatalog(ObjectMapper objectMapper) {
        this.objectMapper = objectMapper;
    }

    /** English copy for [key] from the first namespace that declares it, or null. */
    public String find(String key) {
        if (key == null || key.isBlank()) {
            return null;
        }
        for (String namespace : NAMESPACES) {
            String value = namespace(namespace).get(key);
            if (value != null && !value.isBlank()) {
                return value;
            }
        }
        return null;
    }

    /** Whether any English catalog declares [key]. */
    public boolean contains(String key) {
        if (key == null || key.isBlank()) {
            return false;
        }
        for (String namespace : NAMESPACES) {
            if (namespace(namespace).containsKey(key)) {
                return true;
            }
        }
        return false;
    }

    private Map<String, String> namespace(String namespace) {
        return cache.computeIfAbsent(namespace, this::read);
    }

    private Map<String, String> read(String namespace) {
        String path = "i18n/" + namespace + "/en.json";
        try (InputStream stream = new ClassPathResource(path).getInputStream()) {
            JsonNode root = objectMapper.readTree(stream);
            Map<String, String> values = new LinkedHashMap<>();
            root.fields().forEachRemaining(entry -> {
                if (entry.getValue().isTextual()) {
                    values.put(entry.getKey(), entry.getValue().asText());
                }
            });
            return Map.copyOf(values);
        } catch (IOException error) {
            throw new IllegalStateException(
                    "Cannot read English UI catalog '" + path + "': " + error.getMessage(), error);
        }
    }
}
