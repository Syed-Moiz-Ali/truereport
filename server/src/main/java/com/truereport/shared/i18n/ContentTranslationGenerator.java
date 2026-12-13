package com.truereport.shared.i18n;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.i18n.ContentTranslationService.Translation;
import com.truereport.shared.i18n.ContentTranslationStore.RegistryField;
import com.truereport.shared.i18n.ContentTranslationStore.TranslationRow;
import com.truereport.shared.i18n.TranslationGlossaryStore.Entry;
import com.truereport.shared.security.CurrentUser;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;

/**
 * FIX.4 / IMP-03 (residual): synchronous machine translation of exactly one
 * string, called from the readiness/blocker dialog.
 *
 * <p>The output is always stored as {@code MACHINE / PENDING_REVIEW}; it is
 * never auto-approved. Repeating the call for a row that is still current
 * returns the same stored row without calling the provider again. A
 * {@code REVIEWED} row is a 409 — regeneration must never clobber approved
 * text. Provider failures surface as a readable 503 (
 * {@code TRANSLATION_PROVIDER_UNAVAILABLE}); unusable provider output
 * (blank, unchanged, truncated, placeholder loss) as 503
 * {@code TRANSLATION_PROVIDER_OUTPUT_INVALID}. No bulk/default behaviour:
 * one call translates one (entity, field, lang) string only.</p>
 */
@Service
public class ContentTranslationGenerator {

    public static final String CODE_ALREADY_REVIEWED = "TRANSLATION_ALREADY_REVIEWED";
    public static final String CODE_PROVIDER_UNAVAILABLE = "TRANSLATION_PROVIDER_UNAVAILABLE";
    public static final String CODE_PROVIDER_OUTPUT_INVALID = "TRANSLATION_PROVIDER_OUTPUT_INVALID";

    private final ContentTranslationStore translations;
    private final ContentSourceCatalog sources;
    private final LanguageCatalog languages;
    private final ContentTranslationService resolver;
    private final ContentProtector protector;
    private final TranslationGlossaryStore glossary;
    private final ObjectProvider<TranslationProvider> provider;
    private final FieldAuditService audit;

    public ContentTranslationGenerator(ContentTranslationStore translations,
                                       ContentSourceCatalog sources,
                                       LanguageCatalog languages,
                                       ContentTranslationService resolver,
                                       ContentProtector protector,
                                       TranslationGlossaryStore glossary,
                                       ObjectProvider<TranslationProvider> provider,
                                       FieldAuditService audit) {
        this.translations = translations;
        this.sources = sources;
        this.languages = languages;
        this.resolver = resolver;
        this.protector = protector;
        this.glossary = glossary;
        this.provider = provider;
        this.audit = audit;
    }

    @Transactional
    public Translation generate(String entityType, String entityId, String field, String lang,
                                CurrentUser actor, HttpServletRequest request) {
        String type = ContentSourceCatalog.canonicalEntityType(entityType);
        String id = ContentSourceCatalog.canonicalEntityId(type, entityId)
                .orElseThrow(ApiException::notFound);
        String target = resolver.requireWritableTarget(lang);
        RegistryField registryField = translations.field(type, field)
                .orElseThrow(() -> ApiException.validation("FIELD_NOT_TRANSLATABLE",
                        "Field is not registered as translatable",
                        List.of(FieldIssue.of("field", "NOT_TRANSLATABLE",
                                "error.field.invalid"))));
        if (!sources.exists(type, id)) {
            throw ApiException.notFound();
        }
        String sourceLang = languages.defaultLanguage();
        String source = sources.source(type, id, registryField.field(), sourceLang);
        if (source == null || source.isBlank()) {
            throw ApiException.validation("SOURCE_REQUIRED",
                    "Source text is required before generation",
                    List.of(FieldIssue.of("source", "REQUIRED", "error.field.invalid")));
        }
        String sourceHash = resolver.hash(source);

        TranslationRow existing = translations.find(type, id, registryField.field(), target)
                .orElse(null);
        if (existing != null && "REVIEWED".equals(existing.status())) {
            throw new ApiException(HttpStatus.CONFLICT, CODE_ALREADY_REVIEWED,
                    "error.translation.alreadyReviewed",
                    "This translation is already approved");
        }
        if (existing != null
                && "PENDING_REVIEW".equals(existing.status())
                && "MACHINE".equals(existing.origin())
                && sourceHash.equals(existing.sourceHash())
                && existing.body() != null && !existing.body().isBlank()) {
            // Idempotent repeat: the same current machine row is returned
            // untouched; the provider is not called again.
            return toTranslation(type, existing);
        }

        TranslationProvider active = provider.getIfAvailable();
        if (active == null) {
            throw providerUnavailable("No translation provider is configured", null);
        }
        List<Entry> entries = glossary.find(sourceLang, target);
        List<ContentProtector.GlossaryTerm> locked = entries.stream()
                .filter(Entry::locked)
                .map(entry -> new ContentProtector.GlossaryTerm(entry.term(),
                        entry.translation(), entry.caseSensitive(), true))
                .toList();
        ContentProtector.Protection protection =
                protector.protect(source, registryField.protectPatterns(), locked);
        String providerText = ContentTranslationWorker.normalizeAmpersands(protection.text());

        String restored;
        try {
            Map<String, String> translated = active.translate(
                    List.of(providerText), sourceLang, target);
            String output = translated == null ? null : translated.get(providerText);
            if (output == null || output.isBlank()) {
                throw outputInvalid("Translation provider returned no output for the string");
            }
            String edited = glossary.applyPostEdit(output, entries);
            restored = protector.restore(edited, protection);
        } catch (TranslationProviderException exception) {
            throw providerUnavailable(exception.getMessage(), exception);
        } catch (ContentProtector.PlaceholderLostException exception) {
            throw outputInvalid(exception.getMessage());
        } catch (ApiException exception) {
            throw exception;
        } catch (RuntimeException exception) {
            throw providerUnavailable(exception.getMessage(), exception);
        }

        boolean lenient = sources.lenientMachineGuards(type);
        if (!lenient && ContentTranslationWorker.unchanged(source, restored)) {
            throw outputInvalid("Translation provider returned the source text unchanged");
        }
        if (ContentTranslationWorker.truncated(source, restored,
                lenient && ContentTranslationWorker.shortLabel(source))) {
            throw outputInvalid("Translation provider output looks truncated");
        }
        if (restored.length() > registryField.maxLength()) {
            throw outputInvalid("Translation provider output exceeds the maximum length of "
                    + registryField.maxLength());
        }

        translations.upsert(type, id, registryField.field(), target, restored,
                "MACHINE", "PENDING_REVIEW", sourceLang, sourceHash, active.id(), null);
        audit.record(actor, "TRANSLATION_GENERATED", type, id, null,
                Map.of("field", registryField.field(), "lang", target,
                        "status", "PENDING_REVIEW", "provider", active.id()),
                null, request);
        resolver.invalidate(type, id);
        TranslationRow row = translations.find(type, id, registryField.field(), target)
                .orElseThrow();
        return toTranslation(type, row);
    }

    private static Translation toTranslation(String type, TranslationRow row) {
        return new Translation(type, row.entityId(), row.field(), row.lang(), row.body(),
                row.origin(), row.status(), row.sourceLang(), row.sourceHash(), row.provider());
    }

    private static ApiException providerUnavailable(String message, Throwable cause) {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, CODE_PROVIDER_UNAVAILABLE,
                "error.translation.providerUnavailable",
                message == null || message.isBlank()
                        ? "Translation provider is unavailable"
                        : message,
                List.of(), cause);
    }

    private static ApiException outputInvalid(String message) {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, CODE_PROVIDER_OUTPUT_INVALID,
                "error.translation.providerOutputInvalid",
                message == null || message.isBlank()
                        ? "Translation provider returned unusable output"
                        : message);
    }
}
