package com.truereport.shared.web;

import org.junit.jupiter.api.Test;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MutablePropertySources;
import org.springframework.core.env.PropertyResolver;
import org.springframework.core.env.PropertySource;
import org.springframework.core.env.PropertySourcesPropertyResolver;
import org.springframework.core.io.ClassPathResource;
import org.springframework.util.unit.DataSize;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * M1-08 (decision #10): pins the upload limits in the shipped configuration.
 * Prod multipart accepts 50MB files / 55MB requests, the binary evidence cap
 * defaults to 50MB, and non-prod profiles keep their own (unchanged) limits.
 */
class UploadLimitConfigTest {

    private static final long FIFTY_MB = 50L * 1024 * 1024;

    private PropertySource<?> load(String file) throws Exception {
        List<PropertySource<?>> sources = new YamlPropertySourceLoader()
                .load(file, new ClassPathResource(file));
        assertEquals(1, sources.size(), file);
        return sources.get(0);
    }

    private String resolve(PropertySource<?> source, String key) {
        MutablePropertySources sources = new MutablePropertySources();
        sources.addLast(source);
        PropertyResolver resolver = new PropertySourcesPropertyResolver(sources);
        return resolver.getProperty(key);
    }

    @Test
    void prodMultipartAccepts50mbFilesAnd55mbRequests() throws Exception {
        PropertySource<?> prod = load("application-prod.yml");
        assertEquals(FIFTY_MB,
                DataSize.parse(resolve(prod, "spring.servlet.multipart.max-file-size")).toBytes());
        assertEquals(55L * 1024 * 1024,
                DataSize.parse(resolve(prod, "spring.servlet.multipart.max-request-size")).toBytes());
    }

    @Test
    void binaryEvidenceCapDefaultsTo50mb() throws Exception {
        PropertySource<?> base = load("application.yml");
        assertEquals(FIFTY_MB,
                Long.parseLong(resolve(base, "truereport.evidence.max-bytes")));
    }

    @Test
    void nonProdProfilesKeepTheirOwnMultipartLimits() throws Exception {
        // Dev/test set no multipart limits of their own: the base and dev
        // profiles stay exactly as they were (Spring Boot defaults).
        assertNull(load("application.yml").getProperty("spring.servlet.multipart.max-file-size"));
        assertNull(load("application-dev.yml").getProperty("spring.servlet.multipart.max-file-size"));
    }
}
