package com.truereport.jobs;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import com.truereport.shared.i18n.ContentTranslationService;
import com.truereport.shared.i18n.ContentTranslationStore;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@TestPropertySource(
        properties = {
            "DB_USER=truereport",
            "DB_PASSWORD=${DB_PASSWORD}",
            "JWT_SECRET=${JWT_SECRET}",
            "APP_ENCRYPTION_KEY=${APP_ENCRYPTION_KEY}",
        "APP_ENCRYPTION_KEY_PREVIOUS=${APP_ENCRYPTION_KEY_PREVIOUS:}",
        "APP_PII_KEYS=${APP_PII_KEYS:}",
        "APP_PII_ACTIVE_KEY_ID=${APP_PII_ACTIVE_KEY_ID:v1}",
            "PUBLIC_BASE_URL=http://localhost:8090",
            "SPRING_PROFILES_ACTIVE=dev"
        })
class ReviewedTranslationCacheIntegrationTest {
    @Autowired ContentTranslationService service;
    @Autowired ContentTranslationStore store;
    @Autowired PlatformTransactionManager manager;

    @Test
    void rolledBackReviewNeverLeaksAndCommittedReviewInvalidatesOldCachedText() {
        String id = java.util.UUID.randomUUID().toString(), source = "Review cache fixture";
        var tx = new TransactionTemplate(manager);
        try {
            tx.executeWithoutResult(status -> {
                store.upsert(
                        "ITEM",
                        id,
                        "label",
                        "ar",
                        "النص الأول",
                        "AUTHORED",
                        "REVIEWED",
                        "en",
                        service.hash(source),
                        null,
                        null);
                service.invalidate("ITEM", id);
            });
            assertEquals("النص الأول", service.resolve("ITEM", id, "label", "ar", source));
            tx.executeWithoutResult(status -> {
                store.upsert(
                        "ITEM",
                        id,
                        "label",
                        "ar",
                        "نص غير محفوظ",
                        "AUTHORED",
                        "REVIEWED",
                        "en",
                        service.hash(source),
                        null,
                        null);
                service.invalidate("ITEM", id);
                assertEquals("نص غير محفوظ", service.resolve("ITEM", id, "label", "ar", source));
                status.setRollbackOnly();
            });
            assertEquals("النص الأول", service.resolve("ITEM", id, "label", "ar", source));
            tx.executeWithoutResult(status -> {
                store.upsert(
                        "ITEM",
                        id,
                        "label",
                        "ar",
                        "النص المحدث",
                        "AUTHORED",
                        "REVIEWED",
                        "en",
                        service.hash(source),
                        null,
                        null);
                service.invalidate("ITEM", id);
            });
            assertEquals("النص المحدث", service.resolve("ITEM", id, "label", "ar", source));
        } finally {
            tx.executeWithoutResult(status -> {
                store.delete("ITEM", id, "label", "ar");
                service.invalidate("ITEM", id);
            });
        }
    }
}
